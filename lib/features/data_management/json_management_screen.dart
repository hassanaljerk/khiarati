import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/dialogs.dart';
import '../../data/services/bank_transfer_service.dart';
import '../../data/services/question_deletion_service.dart';
import '../../domain/entities/bank_overview.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';

/// Separate JSON workflows: delete questions by exact identifier list (soft
/// delete preserving history), export one subject as portable JSON, and
/// preview/merge a subject JSON export without overwriting existing data.
class JsonManagementScreen extends ConsumerStatefulWidget {
  const JsonManagementScreen({super.key});

  @override
  ConsumerState<JsonManagementScreen> createState() =>
      _JsonManagementScreenState();
}

class _JsonManagementScreenState extends ConsumerState<JsonManagementScreen> {
  final TextEditingController _deleteJson = TextEditingController();
  final TextEditingController _importJson = TextEditingController();
  int? _selectedBankId;
  DeletionPreview? _deletion;
  bool _deleting = false;
  BankImportPreview? _importPreview;
  bool _importing = false;

  @override
  void dispose() {
    _deleteJson.dispose();
    _importJson.dispose();
    super.dispose();
  }

  int? _effectiveBank(List<BankOverview> banks) {
    if (_selectedBankId != null &&
        banks.any((BankOverview b) => b.bankId == _selectedBankId)) {
      return _selectedBankId;
    }
    return banks.isEmpty ? null : banks.first.bankId;
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AsyncValue<List<BankOverview>> banksAsync =
        ref.watch(banksControllerProvider);
    final List<BankOverview> banks = banksAsync.value ?? const <BankOverview>[];
    final int? bankId = _effectiveBank(banks);
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.jsonToolsTitle)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppTheme.pagePadding,
          12,
          AppTheme.pagePadding,
          36,
        ),
        children: <Widget>[
          _SectionCard(
            title: l10n.jsonDeleteTitle,
            description: l10n.jsonDeleteDesc,
            children: <Widget>[
              _BankSelector(
                banks: banks,
                bankId: bankId,
                onChanged: (int? value) => setState(() {
                  _selectedBankId = value;
                  _deletion = null;
                }),
              ),
              const SizedBox(height: 10),
              TextField(
                key: const ValueKey<String>('json-delete-field'),
                controller: _deleteJson,
                minLines: 4,
                maxLines: 8,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                decoration: InputDecoration(
                  hintText: l10n.jsonDeleteHint,
                  filled: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _deleting ? null : () => _previewDelete(bankId),
                  icon: const Icon(LucideIcons.listX, size: 18),
                  label: Text(l10n.jsonDeleteValidate),
                ),
              ),
              if (_deletion != null) ..._deletionPreview(context, l10n, scheme),
            ],
          ),
          const SizedBox(height: 16),
          _SectionCard(
            title: l10n.jsonExportTitle,
            description: l10n.jsonExportDesc,
            children: <Widget>[
              _BankSelector(
                banks: banks,
                bankId: bankId,
                onChanged: (int? value) =>
                    setState(() => _selectedBankId = value),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: bankId == null
                      ? null
                      : () => _exportBank(context, bankId),
                  icon: const Icon(LucideIcons.download, size: 18),
                  label: Text(l10n.jsonExportAction),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _SectionCard(
            title: l10n.jsonImportTitle,
            description: l10n.jsonImportDesc,
            children: <Widget>[
              TextField(
                key: const ValueKey<String>('json-import-field'),
                controller: _importJson,
                minLines: 4,
                maxLines: 8,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                decoration: InputDecoration(
                  hintText: '{ "format": "KHIARATI_BANK_V1", ... }',
                  filled: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _importing ? null : _previewImport,
                  icon: const Icon(LucideIcons.fileSearch, size: 18),
                  label: Text(l10n.jsonImportValidate),
                ),
              ),
              if (_importPreview != null)
                ..._importPreviewWidget(context, l10n, scheme),
            ],
          ),
        ],
      ),
    );
  }

  List<Widget> _deletionPreview(
    BuildContext context,
    AppLocalizations l10n,
    ColorScheme scheme,
  ) {
    final DeletionPreview preview = _deletion!;
    return <Widget>[
      const SizedBox(height: 12),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest.withValues(alpha: 0.25),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              l10n.jsonDeletePreviewTitle,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            if (preview.errorCode != null)
              Text(
                preview.errorCode == 'bank'
                    ? l10n.jsonDeleteChooseBank
                    : (preview.errorCode == 'format'
                        ? l10n.jsonDeleteFormatError
                        : l10n.jsonInvalidFormat),
                style: TextStyle(color: scheme.error),
              )
            else ...<Widget>[
              if (preview.bankTitle.isNotEmpty)
                Text(
                  preview.bankTitle,
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              Text(l10n.jsonDeleteFound(preview.found.length)),
              if (preview.unknownIds.isNotEmpty)
                Text(l10n.jsonDeleteUnknown(preview.unknownIds.length)),
              if (preview.wrongSubjectIds.isNotEmpty)
                Text(
                  l10n.jsonDeleteWrong(preview.wrongSubjectIds.length),
                  style: TextStyle(color: scheme.error),
                ),
              if (preview.invalidEntries.isNotEmpty)
                Text(l10n.jsonDeleteInvalid(preview.invalidEntries.length)),
              if (preview.duplicateIds.isNotEmpty)
                Text(l10n.jsonDeleteInvalid(preview.duplicateIds.length)),
              for (final question in preview.found.take(20))
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    '• ${question.externalId}: ${question.text}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
              if (!preview.canDelete) ...<Widget>[
                const SizedBox(height: 8),
                Text(
                  l10n.jsonDeleteEmpty,
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              ] else ...<Widget>[
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _deleting
                        ? null
                        : () => _confirmDelete(context, preview),
                    style: FilledButton.styleFrom(
                      backgroundColor: scheme.error,
                      foregroundColor: scheme.onError,
                    ),
                    child: Text(l10n.jsonDeleteConfirm),
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    ];
  }

  List<Widget> _importPreviewWidget(
    BuildContext context,
    AppLocalizations l10n,
    ColorScheme scheme,
  ) {
    final BankImportPreview preview = _importPreview!;
    return <Widget>[
      const SizedBox(height: 12),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest.withValues(alpha: 0.25),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              l10n.jsonImportPreviewTitle,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            if (!preview.isValid)
              Text(
                l10n.jsonInvalidFormat,
                style: TextStyle(color: scheme.error),
              )
            else ...<Widget>[
              Text(
                preview.document!.title,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                l10n.jsonImportNewQuestions(preview.newQuestions),
              ),
              Text(
                l10n.jsonImportExisting(preview.existingQuestions),
              ),
              if (preview.conflictQuestions > 0)
                Text(
                  l10n.jsonImportConflicts(preview.conflictQuestions),
                  style: TextStyle(color: scheme.error),
                ),
              if (preview.invalidQuestions > 0)
                Text(
                  l10n.jsonImportInvalid(preview.invalidQuestions),
                ),
              if (!preview.canImport) ...<Widget>[
                const SizedBox(height: 8),
                Text(
                  l10n.jsonImportNothing,
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              ] else ...<Widget>[
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _importing ? null : () => _commitImport(preview),
                    child: Text(l10n.jsonImportCommit),
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    ];
  }

  Future<void> _previewDelete(int? bankId) async {
    FocusScope.of(context).unfocus();
    final DeletionPreview preview = await ref
        .read(questionDeletionServiceProvider)
        .preview(bankId: bankId, raw: _deleteJson.text);
    if (!mounted) return;
    setState(() => _deletion = preview);
  }

  Future<void> _confirmDelete(
    BuildContext context,
    DeletionPreview preview,
  ) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool ok = await showConfirmDialog(
      context,
      title: l10n.jsonDeleteConfirmTitle(preview.found.length),
      message: l10n.jsonDeleteConfirmBody,
      confirmLabel: l10n.commonDelete,
    );
    if (!ok || !mounted) return;
    setState(() => _deleting = true);
    try {
      final int deleted =
          await ref.read(questionDeletionServiceProvider).commit(preview);
      final int? bankId = preview.bankId;
      if (bankId != null) {
        ref.invalidate(studyPlanProvider(bankId));
        ref.invalidate(curriculumProvider(bankId));
        ref.invalidate(notesProvider(bankId));
        ref.invalidate(activeBookmarkedIdsProvider(bankId));
        ref.invalidate(termsProvider(bankId));
        ref.invalidate(customFlashcardsProvider(bankId));
      }
      ref.invalidate(banksControllerProvider);
      ref.invalidate(statisticsProvider);
      ref.invalidate(statisticsForBankProvider);
      ref.invalidate(allStudyPlanProvider);
      ref.invalidate(dailyReviewProvider);
      if (!context.mounted) return;
      setState(() {
        _deleting = false;
        _deletion = null;
      });
      showAppSnack(context, l10n.jsonDeleteDone(deleted));
    } catch (_) {
      if (!context.mounted) return;
      setState(() => _deleting = false);
      showAppSnack(context, l10n.errorUnexpected);
    }
  }

  Future<void> _exportBank(BuildContext context, int bankId) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    try {
      final String json =
          await ref.read(bankTransferServiceProvider).exportBank(bankId);
      await Clipboard.setData(ClipboardData(text: json));
      if (!context.mounted) return;
      showAppSnack(context, l10n.jsonExportCopied);
    } catch (_) {
      if (!context.mounted) return;
      showAppSnack(context, l10n.errorUnexpected);
    }
  }

  Future<void> _previewImport() async {
    FocusScope.of(context).unfocus();
    final BankImportPreview preview = await ref
        .read(bankTransferServiceProvider)
        .previewImport(_importJson.text);
    if (!mounted) return;
    setState(() => _importPreview = preview);
  }

  Future<void> _commitImport(BankImportPreview preview) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    setState(() => _importing = true);
    try {
      final BankImportReport report =
          await ref.read(bankTransferServiceProvider).commitImport(preview);
      ref.invalidate(studyPlanProvider(report.bankId));
      ref.invalidate(curriculumProvider(report.bankId));
      ref.invalidate(banksControllerProvider);
      ref.invalidate(statisticsProvider);
      ref.invalidate(statisticsForBankProvider);
      ref.invalidate(allStudyPlanProvider);
      ref.invalidate(bankTitlesProvider);
      ref.invalidate(allTermsProvider);
      ref.invalidate(allNotesProvider);
      ref.invalidate(dailyReviewProvider);
      if (!mounted) return;
      setState(() {
        _importing = false;
        _importPreview = null;
      });
      showAppSnack(
        context,
        l10n.jsonImportDone(
          report.addedQuestions +
              report.addedChapters +
              report.addedLectures +
              report.addedTerms,
          report.skippedQuestions,
          report.conflictQuestions,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _importing = false);
      showAppSnack(context, l10n.errorUnexpected);
    }
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.description,
    required this.children,
  });

  final String title;
  final String description;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            title,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            description,
            style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }
}

class _BankSelector extends StatelessWidget {
  const _BankSelector({
    required this.banks,
    required this.bankId,
    required this.onChanged,
  });

  final List<BankOverview> banks;
  final int? bankId;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    if (banks.isEmpty) {
      return Text(
        l10n.banksEmptyBody,
        style: TextStyle(color: scheme.onSurfaceVariant),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(16),
      ),
      child: DropdownButton<int>(
        isExpanded: true,
        value: bankId,
        underline: const SizedBox.shrink(),
        onChanged: onChanged,
        items: <DropdownMenuItem<int>>[
          for (final BankOverview bank in banks)
            DropdownMenuItem<int>(
              value: bank.bankId,
              child: Text(bank.title, overflow: TextOverflow.ellipsis),
            ),
        ],
      ),
    );
  }
}
