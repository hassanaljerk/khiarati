import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_page.dart';
import '../../core/widgets/app_section.dart';
import '../../core/widgets/bidi_text.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/explanation_card.dart';
import '../../domain/entities/ai_question_type.dart';
import '../../domain/entities/bank_overview.dart';
import '../../domain/entities/study_group.dart';
import '../../domain/services/import_examples.dart';
import '../../domain/services/import_models.dart';
import '../../domain/services/import_parser.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';
import '../prompts/prompt_screen.dart';
import '../question_banks/bank_routing.dart';
import '../question_banks/group_editor_screen.dart';

/// Parses on a background isolate when possible. The parser is pure and the
/// result is plain data, so a failure to send it across isolates falls back to
/// the same parser on the main isolate.
ImportPreview parseImportPayload(String raw) => const ImportParser().parse(raw);

enum _DuplicateBankChoice { useExisting, createAnyway }

/// The import experience in the approved design: paste, validate, preview and
/// commit, with the destination bank/group and duplicate-name guard.
class ImportScreen extends ConsumerStatefulWidget {
  const ImportScreen({
    super.key,
    this.existingBankId,
    this.existingBankTitle,
    this.initialJson,
  });

  final int? existingBankId;
  final String? existingBankTitle;
  final String? initialJson;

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
  bool _validating = false;
  bool _committing = false;
  bool get _busy => _validating || _committing;
  String? _validationError;
  String? _bankNameError;
  String? _validatedRaw;
  int _resolveSeq = 0;
  int _validateSeq = 0;
  int _inputRevision = 0;

  @override
  void initState() {
    super.initState();
    if (widget.initialJson != null && widget.initialJson!.isNotEmpty) {
      _json.text = widget.initialJson!;
    }
  }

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
    final AppPalette palette = AppPalette.of(context);
    final AsyncValue<List<ImportGroupTarget>> targets = ref.watch(
      importGroupTargetsProvider(widget.existingBankId),
    );
    final List<BankOverview> existingBanks =
        ref.watch(banksControllerProvider).value ?? const <BankOverview>[];
    final BankOverview? duplicateBank = _creatingNewBank
        ? _findDuplicateBank(existingBanks, _bankName.text)
        : null;
    final ImportPreview? preview = _preview;
    final bool canImport =
        (preview?.canImport ?? false) && _validatedRaw == _json.text;
    final Widget? bottom = preview != null && _report == null
        ? SizedBox(
            width: double.infinity,
            child: AppButton(
              _busy
                  ? l10n.importImporting
                  : (canImport ? l10n.importImport : l10n.importCannotImport),
              onPressed: (_busy || !canImport) ? null : _commit,
            ),
          )
        : null;

    return AppPage(
      bottom: bottom,
      children: <Widget>[
        AppHeader(
          title: l10n.importTitle,
          actions: <Widget>[
            IconButton(
              tooltip: l10n.importClear,
              onPressed: _busy ? null : _clear,
              icon: Icon(LucideIcons.trash2, color: palette.text),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          l10n.importIntro,
          style: TextStyle(color: palette.sub, fontSize: 14, height: 1.5),
        ),
        if (widget.existingBankTitle != null) ...<Widget>[
          const SizedBox(height: 8),
          Text(
            widget.existingBankTitle!,
            style: TextStyle(
              color: palette.text,
              fontWeight: FontWeight.w700,
              fontSize: 15,
            ),
          ),
        ],
        const SizedBox(height: 12),
        AppActionRow(
          icon: LucideIcons.sparkles,
          title: l10n.promptTitle,
          subtitle: l10n.promptOpenDesc,
          onTap: () => Navigator.of(context).push<void>(
            AppPageRoute<void>(builder: (_) => const PromptScreen()),
          ),
        ),
        _DestinationCard(
          currentBankTitle: widget.existingBankTitle,
          intoGroup: _intoGroup,
          target: _target,
          targets: targets,
          busy: _busy,
          onModeChanged: _setIntoGroup,
          onChooseGroup: () =>
              _pickTarget(targets.value ?? const <ImportGroupTarget>[]),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _json,
          readOnly: _committing,
          minLines: 8,
          maxLines: 14,
          keyboardType: TextInputType.multiline,
          style: TextStyle(
            fontFamily: 'monospace',
            fontSize: 13,
            color: palette.text,
          ),
          onChanged: (_) {
            _inputRevision++;
            _validateSeq++;
            _resolveSeq++;
            if (_preview != null ||
                _report != null ||
                _validationError != null ||
                _validating ||
                _validatedRaw != null ||
                _resolution != null) {
              setState(() {
                _validating = false;
                _validatedRaw = null;
                _preview = null;
                _report = null;
                _resolution = null;
                _validationError = null;
              });
            }
          },
          decoration: InputDecoration(
            hintText: l10n.importHint,
            hintStyle: TextStyle(color: palette.sub),
            filled: true,
            fillColor: palette.soft,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none,
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: palette.primary, width: 2),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: <Widget>[
            Expanded(
              child: AppButton(
                l10n.importPaste,
                color: palette.soft,
                foregroundColor: palette.primary,
                onPressed: _busy ? null : _paste,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: AppButton(
                l10n.importClear,
                color: palette.soft,
                foregroundColor: palette.text,
                onPressed: _busy ? null : _clear,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        AppButton(
          l10n.importInsertExample,
          color: palette.soft,
          foregroundColor: palette.primary,
          onPressed: _busy ? null : _insertExample,
        ),
        const SizedBox(height: 10),
        AppButton(
          l10n.importValidate,
          onPressed: _busy ? null : _validate,
        ),
        if (_validationError != null) ...<Widget>[
          const SizedBox(height: 12),
          _ErrorBanner(message: _validationError!),
        ],
        if (_preview != null) ...<Widget>[
          const SizedBox(height: 8),
          _PreviewCard(
            preview: _preview!,
            resolution: _resolution,
            editableBankName: _creatingNewBank,
            bankNameController: _bankName,
            bankNameError: _bankNameError,
            duplicateBank: duplicateBank,
            busy: _busy,
            onBankNameChanged: _onBankNameChanged,
          ),
          const SizedBox(height: 4),
          _IssuesCard(preview: _preview!),
        ],
        if (_report != null) ...<Widget>[
          const SizedBox(height: 16),
          _ReportCard(
            report: _report!,
            onDone: () => Navigator.of(context).pop(),
            onOpenGroup: _report!.intoGroup ? () => _openGroup(_report!) : null,
          ),
        ],
      ],
    );
  }

  Future<void> _paste() async {
    if (_busy) return;
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ClipboardData? data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    final String? text = data?.text;
    if (text == null || text.trim().isEmpty) {
      showAppSnack(context, l10n.importPasteEmpty);
      return;
    }
    _inputRevision++;
    _validateSeq++;
    _resolveSeq++;
    _json.text = text;
    setState(() {
      _validating = false;
      _validatedRaw = null;
      _preview = null;
      _report = null;
      _resolution = null;
      _validationError = null;
    });
    await _validate();
  }

  void _clear() {
    _inputRevision++;
    _validateSeq++;
    _resolveSeq++;
    _json.clear();
    _bankName.clear();
    setState(() {
      _validating = false;
      _validatedRaw = null;
      _preview = null;
      _report = null;
      _resolution = null;
      _validationError = null;
      _bankNameError = null;
    });
  }

  void _insertExample() {
    _inputRevision++;
    _validateSeq++;
    _resolveSeq++;
    _json.text = khiaratiImportExample;
    setState(() {
      _validating = false;
      _validatedRaw = null;
      _preview = null;
      _report = null;
      _resolution = null;
      _validationError = null;
      _bankNameError = null;
    });
  }

  Future<void> _validate() async {
    if (_validating || _committing) return;
    final AppLocalizations l10n = AppLocalizations.of(context);
    FocusScope.of(context).unfocus();
    final String raw = _json.text;
    if (raw.trim().isEmpty) {
      _inputRevision++;
      _validateSeq++;
      _resolveSeq++;
      setState(() {
        _validating = false;
        _validatedRaw = null;
        _preview = null;
        _report = null;
        _resolution = null;
        _validationError = l10n.importPasteEmpty;
      });
      return;
    }
    final int requestId = ++_validateSeq;
    final int inputRevision = _inputRevision;
    setState(() {
      _validating = true;
      _validatedRaw = null;
      _preview = null;
      _report = null;
      _resolution = null;
      _validationError = null;
      _bankNameError = null;
    });
    ImportPreview preview;
    if (raw.length <= 128 * 1024) {
      preview = ref.read(importParserProvider).parse(raw);
    } else {
      try {
        preview = await compute(parseImportPayload, raw);
      } catch (_) {
        if (!mounted) return;
        preview = ref.read(importParserProvider).parse(raw);
      }
    }
    if (!mounted) return;
    if (requestId != _validateSeq || inputRevision != _inputRevision) {
      return;
    }
    setState(() {
      _preview = preview;
      _validating = false;
      _validatedRaw = raw;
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
    if (_committing) return;
    setState(() => _bankNameError = null);
    _resolve();
  }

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
    final AppPalette palette = AppPalette.of(context);
    final ImportGroupTarget? chosen =
        await showModalBottomSheet<ImportGroupTarget>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (BuildContext sheetContext) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(sheetContext).size.height * 0.6,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                child: Text(
                  l10n.importChooseGroup,
                  style: TextStyle(
                    color: palette.text,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                  children: <Widget>[
                    for (final ImportGroupTarget target in targets)
                      AppActionRow(
                        icon: target == _target
                            ? LucideIcons.circleCheck
                            : LucideIcons.folder,
                        title: target.groupName,
                        subtitle: target.bankTitle,
                        onTap: () => Navigator.of(sheetContext).pop(target),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || chosen == null) return;
    setState(() => _target = chosen);
    await _resolve();
  }

  Future<void> _commit() async {
    if (_busy) return;
    final ImportPreview? preview = _preview;
    if (preview == null || !preview.canImport || _validatedRaw != _json.text) {
      return;
    }
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (_intoGroup && _target == null) {
      showAppSnack(context, l10n.importGroupRequired);
      return;
    }
    final String rawAtCommit = _json.text;

    String? newBankTitle;
    int? targetBankId = widget.existingBankId;
    if (_creatingNewBank) {
      final String trimmedTitle = _bankName.text.trim();
      if (trimmedTitle.isEmpty) {
        setState(() => _bankNameError = l10n.importBankNameRequired);
        return;
      }
      newBankTitle = trimmedTitle;
      final List<BankOverview> banks =
          ref.read(banksControllerProvider).value ?? const <BankOverview>[];
      final BankOverview? existing = _findDuplicateBank(banks, trimmedTitle);
      if (existing != null) {
        final _DuplicateBankChoice? choice = await _askDuplicateBank(existing);
        if (!mounted ||
            choice == null ||
            _json.text != rawAtCommit ||
            _validatedRaw != _json.text ||
            _preview != preview) {
          return;
        }
        if (choice == _DuplicateBankChoice.useExisting) {
          targetBankId = existing.bankId;
        }
      }
    }
    if (!mounted ||
        _json.text != rawAtCommit ||
        _validatedRaw != _json.text ||
        _preview != preview) {
      return;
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
    if (!mounted || _committing) return;
    final AppLocalizations l10n = AppLocalizations.of(context);
    setState(() => _committing = true);
    try {
      final ImportReport report = await ref.read(importServiceProvider).commit(
            preview,
            existingBankId: existingBankId,
            groupId: _intoGroup ? _target?.groupId : null,
            newBankTitle: newBankTitle,
          );
      if (!mounted) return;
      ref.invalidateLibraryCaches();
      setState(() {
        _preview = null;
        _resolution = null;
        _validatedRaw = null;
        _committing = false;
      });
      showAppSnack(context, l10n.importSuccessTitle);
      await _openAfterCommit(report);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _committing = false;
        _validationError = l10n.importFailedBody;
      });
    }
  }

  Future<void> _openGroup(ImportReport report) => _openAfterCommit(report);

  Future<void> _openAfterCommit(ImportReport report) async {
    if (!mounted) return;
    final int? groupId = report.groupId;
    if (groupId != null) {
      final StudyGroup? group =
          await ref.read(studyGroupRepositoryProvider).byId(groupId);
      if (!mounted) return;
      if (group != null) {
        await Navigator.of(context).pushReplacement<void, void>(
          AppPageRoute<void>(
            builder: (_) => GroupEditorScreen(
              bankId: report.bankId,
              bankTitle: report.bankTitle,
              group: group,
            ),
          ),
        );
        return;
      }
    }
    final bank = await ref.read(bankRepositoryProvider).getById(report.bankId);
    if (!mounted) return;
    await Navigator.of(context).pushReplacement<void, void>(
      AppPageRoute<void>(
        builder: (_) => bankDestinationForDetails(
          bankId: report.bankId,
          title: bank?.title ?? report.bankTitle,
          resourceKind: bank?.resourceKind ?? 'questions',
          questionType: bank?.questionType ?? AiQuestionType.multipleChoice,
        ),
      ),
    );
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
    final AppPalette palette = AppPalette.of(context);
    return AppCard(
      color: palette.soft,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            l10n.importDestinationTitle,
            style: TextStyle(
              color: palette.text,
              fontSize: 16,
              fontWeight: FontWeight.w600,
              height: 1.5,
            ),
          ),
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
              style: TextStyle(color: palette.sub, fontSize: 12, height: 1.5),
            )
          else ...<Widget>[
            Text(
              l10n.importDestinationGroupHint,
              style: TextStyle(color: palette.sub, fontSize: 12, height: 1.5),
            ),
            const SizedBox(height: 10),
            targets.when(
              loading: () => const SizedBox(height: 24),
              error: (Object error, StackTrace stack) =>
                  Text(l10n.errorUnexpected),
              data: (List<ImportGroupTarget> groups) {
                if (groups.isEmpty) {
                  return Text(
                    l10n.importNoGroups,
                    style: TextStyle(
                        color: palette.sub, fontSize: 12, height: 1.5),
                  );
                }
                return SizedBox(
                  width: double.infinity,
                  child: AppButton(
                    target == null
                        ? l10n.importChooseGroup
                        : l10n.importGroupOption(
                            target!.bankTitle,
                            target!.groupName,
                          ),
                    color: palette.surface,
                    foregroundColor: palette.primary,
                    onPressed: busy ? null : onChooseGroup,
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return AppCard(
      color: palette.tint(palette.danger),
      child: Row(
        children: <Widget>[
          Icon(LucideIcons.circleAlert, color: palette.danger),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: palette.text, height: 1.5),
            ),
          ),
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
    this.busy = false,
    this.onBankNameChanged,
  });

  final ImportPreview preview;
  final ImportResolution? resolution;
  final bool editableBankName;
  final TextEditingController? bankNameController;
  final String? bankNameError;
  final BankOverview? duplicateBank;
  final bool busy;
  final ValueChanged<String>? onBankNameChanged;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppSectionTitle(l10n.importOverviewTitle),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (preview.title.isNotEmpty)
                Text(
                  preview.title,
                  style: TextStyle(
                    color: palette.text,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    height: 1.5,
                  ),
                ),
              if (preview.description.isNotEmpty) ...<Widget>[
                const SizedBox(height: 4),
                Text(
                  preview.description,
                  style: TextStyle(color: palette.sub, fontSize: 13),
                ),
              ],
              if (editableBankName) ...<Widget>[
                const SizedBox(height: 12),
                TextField(
                  key: const ValueKey<String>('import-bank-name'),
                  controller: bankNameController,
                  readOnly: busy,
                  onChanged: onBankNameChanged,
                  textInputAction: TextInputAction.done,
                  style: TextStyle(color: palette.text, fontSize: 15),
                  decoration: InputDecoration(
                    labelText: l10n.importBankNameLabel,
                    errorText: bankNameError,
                    filled: true,
                    fillColor: palette.soft,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                if (duplicateBank != null) ...<Widget>[
                  const SizedBox(height: 8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Icon(
                        LucideIcons.triangleAlert,
                        size: 18,
                        color: palette.danger,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          l10n.importDuplicateBankWarning(
                            duplicateBank!.title,
                          ),
                          style: TextStyle(
                            color: palette.danger,
                            fontSize: 12,
                            height: 1.5,
                          ),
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
                  style: TextStyle(color: palette.sub, fontSize: 12),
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
                  style: TextStyle(
                    color: palette.sub,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    for (final String topic in preview.topics)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: palette.soft,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          topic,
                          style: TextStyle(color: palette.sub, fontSize: 12),
                        ),
                      ),
                  ],
                ),
              ],
              if (preview.validQuestions.isNotEmpty) ...<Widget>[
                const SizedBox(height: 16),
                Text(
                  l10n.importQuestionsPreview,
                  style: TextStyle(
                    color: palette.sub,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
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
                  style: TextStyle(color: palette.danger, fontSize: 13),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _PreviewQuestionCard extends StatelessWidget {
  const _PreviewQuestionCard({required this.number, required this.question});

  final int number;
  final ParsedQuestion question;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.soft,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            l10n.browseQuestionNumber(number),
            style: TextStyle(color: palette.sub, fontSize: 12),
          ),
          const SizedBox(height: 4),
          BidiText(
            question.text,
            style: TextStyle(
              color: palette.text,
              fontWeight: FontWeight.w700,
              height: 1.4,
            ),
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
                        ? LucideIcons.circleCheck
                        : LucideIcons.circle,
                    size: 18,
                    color: i == question.correctAnswerIndex
                        ? palette.success
                        : palette.sub,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: BidiText(
                      question.options[i],
                      style: TextStyle(
                        color: i == question.correctAnswerIndex
                            ? palette.success
                            : palette.text,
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
    final AppPalette palette = AppPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppSectionTitle(l10n.importErrorTitle),
        AppCard(
          color: palette.soft,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                l10n.importSummary(
                  preview.validCount,
                  preview.invalidCount,
                  preview.duplicateCount,
                ),
                style: TextStyle(color: palette.sub, fontSize: 12),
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
                            ? LucideIcons.circleAlert
                            : LucideIcons.triangleAlert,
                        size: 20,
                        color: issue.isError ? palette.danger : palette.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              issue.questionIndex != null
                                  ? l10n.importIssueQuestion(
                                      issue.questionIndex!,
                                    )
                                  : l10n.importIssuePayload,
                              style: TextStyle(
                                color: palette.sub,
                                fontSize: 12,
                              ),
                            ),
                            Text(
                              _messageFor(l10n, issue),
                              style: TextStyle(color: palette.text),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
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
      case ImportIssueCode.limitExceeded:
        return l10n.importIssueLimitExceeded(issue.detail);
    }
  }
}

class _KeyValue extends StatelessWidget {
  const _KeyValue({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: TextStyle(color: palette.sub, fontSize: 13),
            ),
          ),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                color: palette.text,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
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
    final AppPalette palette = AppPalette.of(context);
    return AppCard(
      color: palette.tint(palette.success),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(LucideIcons.circleCheck, color: palette.success),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.importSuccessTitle,
                  style: TextStyle(
                    color: palette.text,
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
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
            style: TextStyle(color: palette.text, height: 1.5),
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
          AppButton(
            l10n.commonClose,
            color: palette.soft,
            foregroundColor: palette.text,
            onPressed: onDone,
          ),
          if (onOpenGroup != null) ...<Widget>[
            const SizedBox(height: 8),
            AppButton(l10n.importOpenGroup, onPressed: onOpenGroup),
          ],
        ],
      ),
    );
  }
}
