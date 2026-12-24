import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bidi_text.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/explanation_card.dart';
import '../../core/widgets/section_header.dart';
import '../../domain/entities/bank_overview.dart';
import '../../domain/entities/study_group.dart';
import '../../domain/services/import_examples.dart';
import '../../domain/services/import_models.dart';
import '../../domain/services/import_parser.dart';
import '../../l10n/app_localizations.dart';
import '../prompts/prompt_screen.dart';
import '../question_banks/group_editor_screen.dart';

/// Parses on a background isolate when possible. The parser is pure and the
/// result is plain data, so a failure to send it across isolates falls back to
/// the same parser on the main isolate.
ImportPreview parseImportPayload(String raw) => const ImportParser().parse(raw);

enum _DuplicateBankChoice { useExisting, createAnyway }

/// The import experience: paste, validate, preview and commit.
class ImportScreen extends ConsumerStatefulWidget {
  const ImportScreen({super.key, this.existingBankId, this.existingBankTitle});

  final int? existingBankId;
  final String? existingBankTitle;

  @override
  ConsumerState<ImportScreen> createState() => _ImportScreenState();
}

class _ImportScreenState extends ConsumerState<ImportScreen> {
  final TextEditingController _json = TextEditingController();
  final TextEditingController _bankName = TextEditingController();
  ImportPreview? _preview;
  ImportReport? _report;
  ImportResolution? _resolution;
  ImportGroupTarget? _target;
  bool _intoGroup = false;
  bool _busy = false;
  String? _validationError;
  String? _bankNameError;
  int _resolveSeq = 0;

  @override
  void dispose() {
    _json.dispose();
    _bankName.dispose();
    super.dispose();
  }

  bool get _creatingNewBank => widget.existingBankId == null && !_intoGroup;

  static BankOverview? _findDuplicateBank(
    List<BankOverview> banks,
    String name,
  ) {
    final String wanted = name.trim().toLowerCase();
    if (wanted.isEmpty) return null;
    for (final BankOverview bank in banks) {
      if (bank.title.trim().toLowerCase() == wanted) return bank;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AsyncValue<List<ImportGroupTarget>> targets = ref.watch(
      importGroupTargetsProvider(widget.existingBankId),
    );
    final List<BankOverview> existingBanks =
        ref.watch(banksControllerProvider).valueOrNull ??
            const <BankOverview>[];
    final BankOverview? duplicateBank = _creatingNewBank
        ? _findDuplicateBank(existingBanks, _bankName.text)
        : null;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.importTitle),
        actions: <Widget>[
          IconButton(
            tooltip: l10n.promptTitle,
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const PromptScreen(),
              ),
            ),
            icon: const Icon(Icons.auto_awesome_outlined),
          ),
          IconButton(
            tooltip: l10n.importClear,
            onPressed: _busy ? null : _clear,
            icon: const Icon(Icons.delete_sweep_outlined),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppTheme.pagePadding,
          12,
          AppTheme.pagePadding,
          40,
        ),
        children: <Widget>[
          Text(
            l10n.importIntro,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
          if (widget.existingBankTitle != null) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              widget.existingBankTitle!,
              style: Theme.of(context)
                  .textTheme
                  .titleSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
          ],
          const SizedBox(height: 16),
          Card(
            child: ListTile(
              leading: const Icon(Icons.auto_awesome_outlined),
              title: Text(l10n.promptTitle),
              subtitle: Text(l10n.promptOpenDesc),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const PromptScreen(),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          _DestinationCard(
            currentBankTitle: widget.existingBankTitle,
            intoGroup: _intoGroup,
            target: _target,
            targets: targets,
            busy: _busy,
            onModeChanged: _setIntoGroup,
            onChooseGroup: () =>
                _pickTarget(targets.valueOrNull ?? const <ImportGroupTarget>[]),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _json,
            minLines: 8,
            maxLines: 14,
            keyboardType: TextInputType.multiline,
            style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
            onChanged: (_) {
              if (_preview != null ||
                  _report != null ||
                  _validationError != null) {
                setState(() {
                  _preview = null;
                  _report = null;
                  _resolution = null;
                  _validationError = null;
                });
              }
            },
            decoration: InputDecoration(
              hintText: l10n.importHint,
              filled: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : _paste,
                  icon: const Icon(Icons.content_paste_outlined),
                  label: Text(l10n.importPaste),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : _clear,
                  icon: const Icon(Icons.clear),
                  label: Text(l10n.importClear),
                ),
              ),
            ],
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: _busy ? null : _insertExample,
              icon: const Icon(Icons.auto_fix_high_outlined),
              label: Text(l10n.importInsertExample),
            ),
          ),
          const SizedBox(height: 4),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _busy ? null : _validate,
              icon: const Icon(Icons.fact_check_outlined),
              label: Text(l10n.importValidate),
            ),
          ),
          if (_validationError != null) ...<Widget>[
            const SizedBox(height: 12),
            _ErrorBanner(message: _validationError!),
          ],
          if (_preview != null) ...<Widget>[
            const SizedBox(height: AppTheme.sectionGap),
            _PreviewCard(
              preview: _preview!,
              resolution: _resolution,
              editableBankName: _creatingNewBank,
              bankNameController: _bankName,
              bankNameError: _bankNameError,
              duplicateBank: duplicateBank,
              onBankNameChanged: _onBankNameChanged,
            ),
            const SizedBox(height: 12),
            _IssuesCard(preview: _preview!),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed:
                    (_busy || !(_preview?.canImport ?? false)) ? null : _commit,
                icon: _busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save_alt),
                label: Text(_busy ? l10n.importImporting : l10n.importImport),
              ),
            ),
          ],
          if (_report != null) ...<Widget>[
            const SizedBox(height: AppTheme.sectionGap),
            _ReportCard(
              report: _report!,
              onDone: () => Navigator.of(context).pop(),
              onOpenGroup:
                  _report!.intoGroup ? () => _openGroup(_report!) : null,
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _paste() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ClipboardData? data = await Clipboard.getData(Clipboard.kTextPlain);
    final String? text = data?.text;
    if (text == null || text.trim().isEmpty) {
      if (!mounted) return;
      showAppSnack(context, l10n.importPasteEmpty);
      return;
    }
    _json.text = text;
    setState(() {
      _preview = null;
      _report = null;
      _resolution = null;
      _validationError = null;
    });
    await _validate();
  }

  void _clear() {
    _json.clear();
    _bankName.clear();
    setState(() {
      _preview = null;
      _report = null;
      _resolution = null;
      _validationError = null;
      _bankNameError = null;
    });
  }

  void _insertExample() {
    _json.text = khiaratiImportExample;
    setState(() {
      _preview = null;
      _report = null;
      _resolution = null;
      _validationError = null;
      _bankNameError = null;
    });
  }

  Future<void> _validate() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    FocusScope.of(context).unfocus();
    if (_json.text.trim().isEmpty) {
      setState(() {
        _preview = null;
        _report = null;
        _resolution = null;
        _validationError = l10n.importPasteEmpty;
      });
      return;
    }
    setState(() {
      _busy = true;
      _report = null;
      _resolution = null;
      _validationError = null;
      _bankNameError = null;
    });
    final String raw = _json.text;
    ImportPreview preview;
    // Small payloads parse synchronously (fast and deterministic); large ones
    // are parsed on a background isolate so the interface stays responsive.
    if (raw.length <= 128 * 1024) {
      preview = ref.read(importParserProvider).parse(raw);
    } else {
      try {
        preview = await compute(parseImportPayload, raw);
      } catch (_) {
        // If the payload cannot be sent to an isolate, parse it here with the
        // same pure parser. Correctness is identical; only the thread differs.
        preview = ref.read(importParserProvider).parse(raw);
      }
    }
    if (!mounted) return;
    setState(() {
      _preview = preview;
      _busy = false;
      // Show the name suggested by the payload in an editable field; it is
      // only used when a brand-new bank is created.
      _bankName.text = preview.hasFatal ? '' : preview.title;
      _bankNameError = null;
    });
    await _resolve();
  }

  void _setIntoGroup(bool value) {
    if (_busy) return;
    setState(() {
      _intoGroup = value;
      if (!value && _bankName.text.trim().isEmpty) {
        _bankName.text = _preview?.title ?? '';
      }
    });
    _resolve();
  }

  void _onBankNameChanged(String value) {
    setState(() => _bankNameError = null);
    _resolve();
  }

  /// Projects the current preview against the destination so the preview shows
  /// real counts. Never writes anything.
  Future<void> _resolve() async {
    final int seq = ++_resolveSeq;
    final ImportPreview? preview = _preview;
    if (preview == null ||
        !preview.canImport ||
        (_intoGroup && _target == null)) {
      if (mounted) setState(() => _resolution = null);
      return;
    }
    try {
      final ImportResolution resolution =
          await ref.read(importServiceProvider).resolve(
                preview,
                existingBankId: widget.existingBankId,
                groupId: _intoGroup ? _target?.groupId : null,
                newBankTitle: _creatingNewBank ? _bankName.text.trim() : null,
              );
      if (!mounted || seq != _resolveSeq) return;
      setState(() => _resolution = resolution);
    } catch (_) {
      if (!mounted || seq != _resolveSeq) return;
      setState(() => _resolution = null);
    }
  }

  Future<void> _pickTarget(List<ImportGroupTarget> targets) async {
    if (targets.isEmpty) return;
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ImportGroupTarget? chosen =
        await showModalBottomSheet<ImportGroupTarget>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (BuildContext sheetContext) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(sheetContext).size.height * 0.6,
          child: ListView(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                child: Text(
                  l10n.importChooseGroup,
                  style: Theme.of(sheetContext)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              for (final ImportGroupTarget target in targets)
                ListTile(
                  leading: const Icon(Icons.groups_2_outlined),
                  title: Text(target.groupName),
                  subtitle: Text(target.bankTitle),
                  selected: target == _target,
                  trailing: target == _target ? const Icon(Icons.check) : null,
                  onTap: () => Navigator.of(sheetContext).pop(target),
                ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
    if (chosen == null) return;
    setState(() => _target = chosen);
    await _resolve();
  }

  Future<void> _commit() async {
    if (_busy) return;
    final ImportPreview? preview = _preview;
    if (preview == null || !preview.canImport) return;
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (_intoGroup && _target == null) {
      showAppSnack(context, l10n.importGroupRequired);
      return;
    }

    String? newBankTitle;
    int? targetBankId = widget.existingBankId;
    if (_creatingNewBank) {
      newBankTitle = _bankName.text.trim();
      if (newBankTitle.isEmpty) {
        setState(() => _bankNameError = l10n.importBankNameRequired);
        return;
      }
      // Guard against accidentally creating a second bank with the same name.
      final List<BankOverview> banks =
          ref.read(banksControllerProvider).valueOrNull ??
              const <BankOverview>[];
      final BankOverview? existing = _findDuplicateBank(banks, newBankTitle);
      if (existing != null) {
        final _DuplicateBankChoice? choice = await _askDuplicateBank(existing);
        if (choice == null) return;
        if (choice == _DuplicateBankChoice.useExisting) {
          targetBankId = existing.bankId;
        }
      }
    }
    await _performCommit(
      preview,
      existingBankId: targetBankId,
      newBankTitle: newBankTitle,
    );
  }

  Future<_DuplicateBankChoice?> _askDuplicateBank(BankOverview existing) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return showDialog<_DuplicateBankChoice>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: Text(l10n.importDuplicateBankTitle),
        content: Text(l10n.importDuplicateBankBody(existing.title)),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(
              _DuplicateBankChoice.createAnyway,
            ),
            child: Text(l10n.importDuplicateBankCreateAnyway),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(
              _DuplicateBankChoice.useExisting,
            ),
            child: Text(l10n.importDuplicateBankUseExisting),
          ),
        ],
      ),
    );
  }

  Future<void> _performCommit(
    ImportPreview preview, {
    int? existingBankId,
    String? newBankTitle,
  }) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      final ImportReport report = await ref.read(importServiceProvider).commit(
            preview,
            existingBankId: existingBankId,
            groupId: _intoGroup ? _target?.groupId : null,
            newBankTitle: newBankTitle,
          );
      ref.invalidateBankContentProviders(report.bankId);
      ref.invalidate(importGroupTargetsProvider(widget.existingBankId));
      if (report.groupId != null) {
        ref.invalidate(groupQuestionIdsProvider(report.groupId!));
      }
      if (!mounted) return;
      setState(() {
        _report = report;
        _preview = null;
        _resolution = null;
        _busy = false;
      });
      showAppSnack(context, l10n.importSuccessTitle);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _validationError = l10n.importFailedBody;
      });
    }
  }

  Future<void> _openGroup(ImportReport report) async {
    final int? groupId = report.groupId;
    if (groupId == null) return;
    final AppLocalizations l10n = AppLocalizations.of(context);
    final StudyGroup? group =
        await ref.read(studyGroupRepositoryProvider).byId(groupId);
    if (!mounted) return;
    if (group == null) {
      showAppSnack(context, l10n.errorUnexpected);
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GroupEditorScreen(
          bankId: report.bankId,
          bankTitle: report.bankTitle,
          group: group,
        ),
      ),
    );
    if (!mounted) return;
    ref.invalidate(groupSummariesProvider(report.bankId));
    ref.invalidate(studyPlanProvider(report.bankId));
    ref.invalidate(importGroupTargetsProvider);
  }
}

class _DestinationCard extends StatelessWidget {
  const _DestinationCard({
    required this.currentBankTitle,
    required this.intoGroup,
    required this.target,
    required this.targets,
    required this.busy,
    required this.onModeChanged,
    required this.onChooseGroup,
  });

  /// The bank the import was opened from, or null when a new bank will be
  /// created from the payload title.
  final String? currentBankTitle;
  final bool intoGroup;
  final ImportGroupTarget? target;
  final AsyncValue<List<ImportGroupTarget>> targets;
  final bool busy;
  final ValueChanged<bool> onModeChanged;
  final VoidCallback onChooseGroup;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      color: scheme.surfaceContainerHighest.withValues(alpha: 0.35),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            SectionHeader(title: l10n.importDestinationTitle),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                ChoiceChip(
                  label: Text(
                    currentBankTitle == null
                        ? l10n.importDestinationNewBank
                        : l10n.importDestinationBank,
                  ),
                  selected: !intoGroup,
                  onSelected: busy ? null : (_) => onModeChanged(false),
                ),
                ChoiceChip(
                  label: Text(l10n.importDestinationGroup),
                  selected: intoGroup,
                  onSelected: busy ? null : (_) => onModeChanged(true),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (!intoGroup)
              Text(
                currentBankTitle == null
                    ? l10n.importDestinationNewBankHint
                    : l10n.importDestinationBankHint,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
              )
            else ...<Widget>[
              Text(
                l10n.importDestinationGroupHint,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
              ),
              const SizedBox(height: 10),
              targets.when(
                loading: () => const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Center(
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                ),
                error: (Object error, StackTrace stack) =>
                    Text(l10n.errorUnexpected),
                data: (List<ImportGroupTarget> groups) {
                  if (groups.isEmpty) {
                    return Text(
                      l10n.importNoGroups,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                    );
                  }
                  return OutlinedButton.icon(
                    onPressed: busy ? null : onChooseGroup,
                    icon: const Icon(Icons.groups_2_outlined),
                    label: Text(
                      target == null
                          ? l10n.importChooseGroup
                          : l10n.importGroupOption(
                              target!.bankTitle,
                              target!.groupName,
                            ),
                    ),
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.errorContainer.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: <Widget>[
          Icon(Icons.error_outline, color: scheme.error),
          const SizedBox(width: 10),
          Expanded(child: Text(message)),
        ],
      ),
    );
  }
}

class _PreviewCard extends StatelessWidget {
  const _PreviewCard({
    required this.preview,
    this.resolution,
    this.editableBankName = false,
    this.bankNameController,
    this.bankNameError,
    this.duplicateBank,
    this.onBankNameChanged,
  });

  final ImportPreview preview;

  /// Projection against the current destination; null until a valid payload is
  /// validated (or while a group still has to be chosen).
  final ImportResolution? resolution;

  /// True when the import creates a brand-new bank, so the suggested name is
  /// shown in an editable field before creation.
  final bool editableBankName;
  final TextEditingController? bankNameController;
  final String? bankNameError;
  final BankOverview? duplicateBank;
  final ValueChanged<String>? onBankNameChanged;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      color: scheme.surfaceContainerHighest.withValues(alpha: 0.35),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            SectionHeader(title: l10n.importOverviewTitle),
            const SizedBox(height: 12),
            if (preview.title.isNotEmpty)
              Text(
                preview.title,
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            if (preview.description.isNotEmpty) ...<Widget>[
              const SizedBox(height: 4),
              Text(
                preview.description,
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
            if (editableBankName) ...<Widget>[
              const SizedBox(height: 12),
              TextField(
                key: const ValueKey<String>('import-bank-name'),
                controller: bankNameController,
                onChanged: onBankNameChanged,
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(
                  labelText: l10n.importBankNameLabel,
                  errorText: bankNameError,
                  prefixIcon: const Icon(Icons.drive_file_rename_outline),
                  filled: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
              if (duplicateBank != null) ...<Widget>[
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Icon(Icons.warning_amber_rounded,
                        size: 18, color: scheme.error),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        l10n.importDuplicateBankWarning(duplicateBank!.title),
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: scheme.error),
                      ),
                    ),
                  ],
                ),
              ],
            ],
            const SizedBox(height: 12),
            if (resolution != null) ...<Widget>[
              _KeyValue(
                label: l10n.importBankTitle,
                value: resolution!.bankTitle,
              ),
              if (resolution!.intoGroup)
                _KeyValue(
                  label: l10n.importPreviewGroup,
                  value: resolution!.groupName ?? '',
                ),
              const SizedBox(height: 4),
            ],
            _KeyValue(label: l10n.importLanguage, value: preview.language),
            _KeyValue(
              label: l10n.importQuestionsDetected,
              value: '${preview.totalQuestions}',
            ),
            _KeyValue(
              label: l10n.importValidQuestions,
              value: '${preview.validCount}',
            ),
            if (resolution != null) ...<Widget>[
              _KeyValue(
                label: l10n.importPreviewNewQuestions,
                value: '${resolution!.newQuestions}',
              ),
              _KeyValue(
                label: l10n.importPreviewExistingQuestions,
                value: '${resolution!.existingQuestions}',
              ),
              if (resolution!.intoGroup) ...<Widget>[
                _KeyValue(
                  label: l10n.importPreviewToLink,
                  value: '${resolution!.toLink}',
                ),
                _KeyValue(
                  label: l10n.importPreviewExistingToLink,
                  value: '${resolution!.existingToLink}',
                ),
                _KeyValue(
                  label: l10n.importPreviewAlreadyInGroup,
                  value: '${resolution!.alreadyInGroup}',
                ),
              ],
            ] else if (preview.canImport) ...<Widget>[
              const SizedBox(height: 4),
              Text(
                l10n.importPreviewChooseGroup,
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
            _KeyValue(
              label: l10n.importInvalidQuestions,
              value: '${preview.invalidCount}',
            ),
            _KeyValue(
              label: l10n.importDuplicateQuestions,
              value: '${preview.duplicateCount}',
            ),
            if (preview.topics.isNotEmpty) ...<Widget>[
              const SizedBox(height: 12),
              Text(
                l10n.importTopics,
                style: theme.textTheme.labelLarge
                    ?.copyWith(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: preview.topics
                    .map(
                      (String topic) => Chip(
                        label: Text(topic),
                        visualDensity: VisualDensity.compact,
                      ),
                    )
                    .toList(),
              ),
            ],
            if (preview.validQuestions.isNotEmpty) ...<Widget>[
              const SizedBox(height: 16),
              Text(
                l10n.importQuestionsPreview,
                style: theme.textTheme.labelLarge
                    ?.copyWith(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 10),
              for (int i = 0; i < preview.validQuestions.length; i++)
                _PreviewQuestionCard(
                  number: i + 1,
                  question: preview.validQuestions[i],
                ),
            ],
            if (!preview.canImport) ...<Widget>[
              const SizedBox(height: 6),
              Text(
                l10n.importCannotImport,
                style: TextStyle(color: scheme.error),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A read-only preview of one valid question: text, every option with the
/// correct one marked, and its explanation in the shared explanation card.
class _PreviewQuestionCard extends StatelessWidget {
  const _PreviewQuestionCard({required this.number, required this.question});

  final int number;
  final ParsedQuestion question;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            l10n.browseQuestionNumber(number),
            style: theme.textTheme.labelSmall
                ?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 4),
          BidiText(
            question.text,
            style: const TextStyle(fontWeight: FontWeight.w700, height: 1.4),
          ),
          const SizedBox(height: 10),
          for (int i = 0; i < question.options.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(
                    i == question.correctAnswerIndex
                        ? Icons.check_circle
                        : Icons.radio_button_unchecked,
                    size: 18,
                    color: i == question.correctAnswerIndex
                        ? AppTheme.success
                        : scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: BidiText(
                      question.options[i],
                      style: TextStyle(
                        color: i == question.correctAnswerIndex
                            ? AppTheme.success
                            : scheme.onSurface,
                        fontWeight: i == question.correctAnswerIndex
                            ? FontWeight.w700
                            : FontWeight.w400,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (question.explanation.isNotEmpty)
            ExplanationCard(
              text: question.explanation,
              margin: const EdgeInsets.only(top: 6),
            ),
        ],
      ),
    );
  }
}

class _IssuesCard extends StatelessWidget {
  const _IssuesCard({required this.preview});

  final ImportPreview preview;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (preview.issues.isEmpty) return const SizedBox.shrink();
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      color: scheme.surfaceContainerHighest.withValues(alpha: 0.25),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            SectionHeader(title: l10n.importErrorTitle),
            const SizedBox(height: 4),
            Text(
              l10n.importSummary(
                preview.validCount,
                preview.invalidCount,
                preview.duplicateCount,
              ),
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            for (final ImportIssue issue in preview.issues)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Icon(
                      issue.isError
                          ? Icons.error_outline
                          : Icons.warning_amber_rounded,
                      size: 20,
                      color: issue.isError ? scheme.error : AppTheme.accent,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            issue.questionIndex != null
                                ? l10n.importIssueQuestion(issue.questionIndex!)
                                : l10n.importIssuePayload,
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(color: scheme.onSurfaceVariant),
                          ),
                          Text(_messageFor(l10n, issue)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _messageFor(AppLocalizations l10n, ImportIssue issue) {
    switch (issue.code) {
      case ImportIssueCode.emptyInput:
        return l10n.importIssueEmptyInput;
      case ImportIssueCode.syntax:
        return l10n.importIssueSyntax;
      case ImportIssueCode.notAnObject:
        return l10n.importIssueNotAnObject;
      case ImportIssueCode.formatId:
        return l10n.importIssueFormatId(issue.detail);
      case ImportIssueCode.unsupportedLanguage:
        return l10n.importIssueUnsupportedLanguage(issue.detail);
      case ImportIssueCode.invalidField:
        return l10n.importIssueInvalidField(issue.detail);
      case ImportIssueCode.missingTitle:
        return l10n.importIssueMissingTitle;
      case ImportIssueCode.noQuestions:
        return l10n.importIssueNoQuestions;
      case ImportIssueCode.questionNotObject:
        return l10n.importIssueQuestionNotObject;
      case ImportIssueCode.missingQuestionId:
        return l10n.importIssueMissingQuestionId;
      case ImportIssueCode.missingQuestionText:
        return l10n.importIssueMissingQuestionText;
      case ImportIssueCode.tooFewOptions:
        return l10n.importIssueTooFewOptions;
      case ImportIssueCode.emptyOption:
        return l10n.importIssueEmptyOption;
      case ImportIssueCode.duplicateOption:
        return l10n.importIssueDuplicateOption(issue.detail);
      case ImportIssueCode.badCorrectIndex:
        return l10n.importIssueBadCorrectIndex;
      case ImportIssueCode.badCorrectAnswer:
        return l10n.importIssueBadCorrectAnswer;
      case ImportIssueCode.missingExplanation:
        return l10n.importIssueMissingExplanation;
      case ImportIssueCode.badDifficulty:
        return l10n.importIssueBadDifficulty(issue.detail);
      case ImportIssueCode.duplicateId:
        return l10n.importIssueDuplicateId(issue.detail);
    }
  }
}

class _KeyValue extends StatelessWidget {
  const _KeyValue({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

class _ReportCard extends StatelessWidget {
  const _ReportCard({
    required this.report,
    required this.onDone,
    this.onOpenGroup,
  });

  final ImportReport report;
  final VoidCallback onDone;
  final VoidCallback? onOpenGroup;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      color: AppTheme.success.withValues(alpha: 0.12),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Icon(Icons.check_circle, color: AppTheme.success),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.importSuccessTitle,
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              report.intoGroup
                  ? l10n.importSuccessGroupBody(
                      report.bankTitle,
                      report.groupName ?? '',
                      report.inserted,
                      report.updated,
                      report.skipped,
                    )
                  : l10n.importSuccessBody(
                      report.bankTitle,
                      report.inserted,
                      report.updated,
                      report.skipped,
                    ),
            ),
            const SizedBox(height: 12),
            _KeyValue(
              label: l10n.importReportProcessed,
              value: '${report.totalProcessed}',
            ),
            _KeyValue(
              label: l10n.importReportNew,
              value: '${report.inserted}',
            ),
            _KeyValue(
              label: l10n.importReportUpdated,
              value: '${report.updated}',
            ),
            _KeyValue(
              label: l10n.importReportUnchanged,
              value: '${report.skipped}',
            ),
            if (report.intoGroup) ...<Widget>[
              _KeyValue(
                label: l10n.importReportLinked,
                value: '${report.linked}',
              ),
              _KeyValue(
                label: l10n.importReportExistingLinked,
                value: '${report.existingLinked}',
              ),
              _KeyValue(
                label: l10n.importReportAlreadyInGroup,
                value: '${report.alreadyInGroup}',
              ),
            ],
            _KeyValue(
              label: l10n.importReportInvalid,
              value: '${report.invalid}',
            ),
            if (report.failed > 0)
              _KeyValue(
                label: l10n.importReportFailed,
                value: '${report.failed}',
              ),
            const SizedBox(height: 16),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                OutlinedButton(
                  onPressed: onDone,
                  child: Text(l10n.commonClose),
                ),
                if (onOpenGroup != null)
                  FilledButton.icon(
                    onPressed: onOpenGroup,
                    icon: const Icon(Icons.open_in_new, size: 18),
                    label: Text(l10n.importOpenGroup),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
