import 'dart:io';

import 'package:file_selector/file_selector.dart';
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
import '../../core/widgets/dialogs.dart';
import '../../data/services/backup_service.dart';
import '../../data/services/bank_transfer_service.dart';
import '../../data/services/question_deletion_service.dart';
import '../../domain/entities/bank_overview.dart';
import '../../domain/services/import_examples.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';
import '../import_questions/import_screen.dart';

/// The JSON hub from the approved design: content input, content output and
/// maintenance rows, all wired to the existing import, export, backup, restore
/// and soft-delete-by-codes services.
class JsonManagementScreen extends ConsumerStatefulWidget {
  const JsonManagementScreen({super.key});

  @override
  ConsumerState<JsonManagementScreen> createState() =>
      _JsonManagementScreenState();
}

class _JsonManagementScreenState extends ConsumerState<JsonManagementScreen> {
  int? _selectedBankId;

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
    final AppPalette palette = AppPalette.of(context);
    final AsyncValue<List<BankOverview>> banksAsync =
        ref.watch(banksControllerProvider);
    final List<BankOverview> banks = banksAsync.value ?? const <BankOverview>[];
    final int? bankId = _effectiveBank(banks);

    return AppPage(
      children: <Widget>[
        AppHeader(title: l10n.jsonToolsTitle),
        AppSectionTitle(l10n.jsonSectionInput),
        AppActionRow(
          icon: LucideIcons.braces,
          title: l10n.jsonHubPasteTitle,
          subtitle: l10n.jsonHubPasteSubtitle,
          onTap: _openPaste,
        ),
        AppActionRow(
          icon: LucideIcons.fileUp,
          title: l10n.jsonHubImportFileTitle,
          subtitle: l10n.jsonHubImportFileSubtitle,
          onTap: _importFromFile,
        ),
        AppActionRow(
          icon: LucideIcons.fileSearch,
          title: l10n.jsonImportTitle,
          subtitle: l10n.jsonImportDesc,
          onTap: _openSubjectImport,
        ),
        AppSectionTitle(l10n.jsonSectionOutput),
        AppActionRow(
          icon: LucideIcons.copy,
          title: l10n.jsonHubCopyTemplateTitle,
          subtitle: l10n.jsonHubCopyTemplateSubtitle,
          onTap: _copyTemplate,
        ),
        if (banks.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: AppCard(
              child: Text(
                l10n.banksEmptyBody,
                style: TextStyle(color: palette.sub, fontSize: 13),
              ),
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
              child: _BankSelector(
                banks: banks,
                bankId: bankId,
                onChanged: (int? value) =>
                    setState(() => _selectedBankId = value),
              ),
            ),
          ),
        AppActionRow(
          icon: LucideIcons.clipboardCopy,
          title: l10n.jsonHubBankContentTitle,
          subtitle: l10n.jsonHubBankContentSubtitle,
          onTap: bankId == null ? null : () => _exportBankCopy(bankId),
        ),
        AppActionRow(
          icon: LucideIcons.download,
          title: l10n.jsonHubExportFileTitle,
          subtitle: l10n.jsonHubExportFileSubtitle,
          onTap: bankId == null ? null : () => _exportBankFile(bankId),
        ),
        AppSectionTitle(l10n.jsonSectionMaintenance),
        AppActionRow(
          icon: LucideIcons.archive,
          title: l10n.settingsBackup,
          subtitle: l10n.settingsBackupDesc,
          onTap: _backup,
        ),
        AppActionRow(
          icon: LucideIcons.archiveRestore,
          title: l10n.settingsRestore,
          subtitle: l10n.settingsRestoreDesc,
          onTap: _restore,
        ),
        AppActionRow(
          icon: LucideIcons.trash2,
          title: l10n.jsonHubDeleteCodesTitle,
          subtitle: l10n.jsonHubDeleteCodesSubtitle,
          iconColor: palette.danger,
          titleColor: palette.danger,
          onTap: () => _openDeleteByCodes(banks, bankId),
        ),
      ],
    );
  }

  Future<void> _openPaste() async {
    await Navigator.of(context).push<void>(
      AppPageRoute<void>(builder: (_) => const ImportScreen()),
    );
    if (mounted) _refresh();
  }

  Future<void> _importFromFile() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    try {
      const XTypeGroup jsonGroup = XTypeGroup(
        label: 'JSON',
        extensions: <String>['json'],
        mimeTypes: <String>['application/json'],
      );
      final XFile? file = await openFile(
        acceptedTypeGroups: const <XTypeGroup>[jsonGroup],
      );
      if (file == null || !mounted) return;
      final String text = await file.readAsString();
      if (!mounted) return;
      await Navigator.of(context).push<void>(
        AppPageRoute<void>(
          builder: (_) => ImportScreen(initialJson: text),
        ),
      );
      if (mounted) _refresh();
    } catch (_) {
      if (!mounted) return;
      showAppSnack(context, l10n.jsonHubImportFileUnreadable);
    }
  }

  Future<void> _openSubjectImport() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (BuildContext sheetContext) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
        ),
        child: SizedBox(
          height: MediaQuery.sizeOf(sheetContext).height * 0.78,
          child: const _SubjectImportSheet(),
        ),
      ),
    );
  }

  Future<void> _openDeleteByCodes(
    List<BankOverview> banks,
    int? bankId,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (BuildContext sheetContext) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
        ),
        child: SizedBox(
          height: MediaQuery.sizeOf(sheetContext).height * 0.86,
          child: _DeleteByCodesSheet(
            banks: banks,
            initialBankId: bankId,
          ),
        ),
      ),
    );
  }

  Future<void> _copyTemplate() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    await Clipboard.setData(const ClipboardData(text: kq2EmptyTemplate));
    if (!mounted) return;
    showAppSnack(context, l10n.jsonHubTemplateCopied);
  }

  Future<void> _exportBankCopy(int bankId) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    try {
      final String json =
          await ref.read(bankTransferServiceProvider).exportBank(bankId);
      await Clipboard.setData(ClipboardData(text: json));
      if (!mounted) return;
      showAppSnack(context, l10n.jsonExportCopied);
    } catch (_) {
      if (!mounted) return;
      showAppSnack(context, l10n.errorUnexpected);
    }
  }

  Future<void> _exportBankFile(int bankId) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    try {
      final String json =
          await ref.read(bankTransferServiceProvider).exportBank(bankId);
      final FileSaveLocation? location = await getSaveLocation(
        suggestedName: 'khiarati-bank.json',
      );
      if (location == null || location.path.isEmpty) return;
      await File(location.path).writeAsString(json);
      if (!mounted) return;
      showAppSnack(context, l10n.jsonHubExportFileSaved);
    } catch (_) {
      if (!mounted) return;
      showAppSnack(context, l10n.errorUnexpected);
    }
  }

  Future<void> _backup() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    try {
      final String json = await ref.read(backupServiceProvider).export();
      await Clipboard.setData(ClipboardData(text: json));
      bool savedToFile = false;
      try {
        final FileSaveLocation? location = await getSaveLocation(
          suggestedName: 'khiarati-backup.json',
        );
        if (location != null && location.path.isNotEmpty) {
          await File(location.path).writeAsString(json);
          savedToFile = true;
        }
      } catch (_) {
        // Still on the clipboard.
      }
      if (!mounted) return;
      showAppSnack(
        context,
        savedToFile ? l10n.settingsBackupFileSaved : l10n.settingsBackupCopied,
      );
    } catch (_) {
      if (!mounted) return;
      showAppSnack(context, l10n.errorUnexpected);
    }
  }

  Future<void> _restore() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String? raw = await showDialog<String>(
      context: context,
      builder: (_) => const _RestoreJsonDialog(),
    );
    if (raw == null || raw.trim().isEmpty || !mounted) return;
    final BackupService backup = ref.read(backupServiceProvider);
    final BackupPreview preview;
    try {
      preview = await backup.preview(raw);
    } on BackupException catch (error) {
      if (!mounted) return;
      showAppSnack(context, l10n.settingsRestoreFailed(error.code));
      return;
    } catch (_) {
      if (!mounted) return;
      showAppSnack(context, l10n.settingsRestoreFailed('unknown'));
      return;
    }
    if (!mounted) return;
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => _RestorePreviewDialog(preview: preview),
    );
    if (confirmed != true || !mounted) return;
    try {
      final BackupRestoreReport report = await backup.restore(raw);
      if (report.settings != null) {
        await ref
            .read(settingsControllerProvider.notifier)
            .adoptSettings(report.settings!);
      }
      _refresh();
      ref.invalidate(allStudyPlanProvider);
      ref.invalidate(bankTitlesProvider);
      ref.invalidate(allNotesProvider);
      ref.invalidate(allTermsProvider);
      ref.invalidate(studyPlanProvider);
      ref.invalidate(curriculumProvider);
      ref.invalidate(notesProvider);
      ref.invalidate(termsProvider);
      ref.invalidate(bookmarkedIdsProvider);
      ref.invalidate(activeBookmarkedIdsProvider);
      ref.invalidate(customFlashcardsProvider);
      ref.invalidate(recentExamsProvider);
      if (!mounted) return;
      showAppSnack(
        context,
        l10n.settingsRestoreReport(
          report.added,
          report.existing,
          report.conflicts,
        ),
      );
    } on BackupException catch (error) {
      if (!mounted) return;
      showAppSnack(context, l10n.settingsRestoreFailed(error.code));
    } catch (_) {
      if (!mounted) return;
      showAppSnack(context, l10n.settingsRestoreFailed('unknown'));
    }
  }

  void _refresh() {
    ref.invalidate(banksControllerProvider);
    ref.invalidate(statisticsProvider);
    ref.invalidate(statisticsForBankProvider);
    ref.invalidate(allStudyPlanProvider);
    ref.invalidate(dailyReviewProvider);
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
    final AppPalette palette = AppPalette.of(context);
    return DropdownButton<int>(
      isExpanded: true,
      value: bankId,
      underline: const SizedBox.shrink(),
      dropdownColor: palette.surface,
      icon: Icon(LucideIcons.chevronDown, color: palette.sub, size: 20),
      onChanged: onChanged,
      items: <DropdownMenuItem<int>>[
        for (final BankOverview bank in banks)
          DropdownMenuItem<int>(
            value: bank.bankId,
            child: Text(
              bank.title,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: palette.text),
            ),
          ),
      ],
    );
  }
}

class _SubjectImportSheet extends ConsumerStatefulWidget {
  const _SubjectImportSheet();

  @override
  ConsumerState<_SubjectImportSheet> createState() =>
      _SubjectImportSheetState();
}

class _SubjectImportSheetState extends ConsumerState<_SubjectImportSheet> {
  final TextEditingController _controller = TextEditingController();
  BankImportPreview? _preview;
  bool _importing = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    return Material(
      color: palette.surface,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      child: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 8, 8),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    l10n.jsonImportTitle,
                    style: TextStyle(
                      color: palette.text,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      height: 1.5,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(LucideIcons.x, color: palette.text),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              children: <Widget>[
                Text(
                  l10n.jsonImportDesc,
                  style: TextStyle(color: palette.sub, fontSize: 13),
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const ValueKey<String>('json-import-field'),
                  controller: _controller,
                  minLines: 5,
                  maxLines: 10,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                  decoration: InputDecoration(
                    hintText: '{ "format": "KHIARATI_BANK_V1", ... }',
                    hintStyle: TextStyle(color: palette.sub),
                    filled: true,
                    fillColor: palette.soft,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                AppButton(
                  l10n.jsonImportValidate,
                  color: palette.soft,
                  foregroundColor: palette.primary,
                  onPressed: _importing ? null : _previewImport,
                ),
                if (_preview != null) ...<Widget>[
                  const SizedBox(height: 12),
                  _ImportPreviewCard(
                    preview: _preview!,
                    importing: _importing,
                    onCommit: () => _commitImport(_preview!),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _previewImport() async {
    FocusScope.of(context).unfocus();
    final BankImportPreview preview = await ref
        .read(bankTransferServiceProvider)
        .previewImport(_controller.text);
    if (!mounted) return;
    setState(() => _preview = preview);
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
      Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() => _importing = false);
      showAppSnack(context, l10n.errorUnexpected);
    }
  }
}

class _ImportPreviewCard extends StatelessWidget {
  const _ImportPreviewCard({
    required this.preview,
    required this.importing,
    required this.onCommit,
  });

  final BankImportPreview preview;
  final bool importing;
  final VoidCallback onCommit;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    return AppCard(
      color: palette.soft,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            l10n.jsonImportPreviewTitle,
            style: TextStyle(
              color: palette.text,
              fontWeight: FontWeight.w700,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 8),
          if (!preview.isValid)
            Text(l10n.jsonInvalidFormat,
                style: TextStyle(color: palette.danger))
          else ...<Widget>[
            Text(
              preview.document!.title,
              style: TextStyle(
                color: palette.text,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              l10n.jsonImportNewQuestions(preview.newQuestions),
              style: TextStyle(color: palette.sub, fontSize: 13),
            ),
            Text(
              l10n.jsonImportExisting(preview.existingQuestions),
              style: TextStyle(color: palette.sub, fontSize: 13),
            ),
            if (preview.conflictQuestions > 0)
              Text(
                l10n.jsonImportConflicts(preview.conflictQuestions),
                style: TextStyle(color: palette.danger, fontSize: 13),
              ),
            if (preview.invalidQuestions > 0)
              Text(
                l10n.jsonImportInvalid(preview.invalidQuestions),
                style: TextStyle(color: palette.sub, fontSize: 13),
              ),
            if (!preview.canImport) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                l10n.jsonImportNothing,
                style: TextStyle(color: palette.sub, fontSize: 13),
              ),
            ] else ...<Widget>[
              const SizedBox(height: 10),
              AppButton(
                l10n.jsonImportCommit,
                onPressed: importing ? null : onCommit,
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _DeleteByCodesSheet extends ConsumerStatefulWidget {
  const _DeleteByCodesSheet({
    required this.banks,
    required this.initialBankId,
  });

  final List<BankOverview> banks;
  final int? initialBankId;

  @override
  ConsumerState<_DeleteByCodesSheet> createState() =>
      _DeleteByCodesSheetState();
}

class _DeleteByCodesSheetState extends ConsumerState<_DeleteByCodesSheet> {
  final TextEditingController _controller = TextEditingController();
  int? _selectedBankId;
  DeletionPreview? _deletion;
  bool _deleting = false;

  @override
  void initState() {
    super.initState();
    _selectedBankId = widget.initialBankId;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  int? _effectiveBank() {
    if (_selectedBankId != null &&
        widget.banks.any((BankOverview b) => b.bankId == _selectedBankId)) {
      return _selectedBankId;
    }
    return widget.banks.isEmpty ? null : widget.banks.first.bankId;
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    final int? bankId = _effectiveBank();
    return Material(
      color: palette.surface,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      child: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 8, 8),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    l10n.jsonDeleteTitle,
                    style: TextStyle(
                      color: palette.text,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      height: 1.5,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(LucideIcons.x, color: palette.text),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              children: <Widget>[
                Text(
                  l10n.jsonDeleteDesc,
                  style: TextStyle(color: palette.sub, fontSize: 13),
                ),
                const SizedBox(height: 12),
                if (widget.banks.isNotEmpty)
                  AppCard(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                    color: palette.soft,
                    child: _BankSelector(
                      banks: widget.banks,
                      bankId: bankId,
                      onChanged: (int? value) => setState(() {
                        _selectedBankId = value;
                        _deletion = null;
                      }),
                    ),
                  ),
                const SizedBox(height: 10),
                TextField(
                  key: const ValueKey<String>('json-delete-field'),
                  controller: _controller,
                  minLines: 4,
                  maxLines: 8,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                  decoration: InputDecoration(
                    hintText: l10n.jsonDeleteHint,
                    hintStyle: TextStyle(color: palette.sub),
                    filled: true,
                    fillColor: palette.soft,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                AppButton(
                  l10n.jsonDeleteValidate,
                  color: palette.soft,
                  foregroundColor: palette.primary,
                  onPressed: _deleting ? null : () => _previewDelete(bankId),
                ),
                if (_deletion != null) ...<Widget>[
                  const SizedBox(height: 12),
                  _DeletionPreviewCard(
                    preview: _deletion!,
                    deleting: _deleting,
                    onConfirm: () => _confirmDelete(_deletion!),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _previewDelete(int? bankId) async {
    FocusScope.of(context).unfocus();
    final DeletionPreview preview = await ref
        .read(questionDeletionServiceProvider)
        .preview(bankId: bankId, raw: _controller.text);
    if (!mounted) return;
    setState(() => _deletion = preview);
  }

  Future<void> _confirmDelete(DeletionPreview preview) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool ok = await _showDeleteConfirmDialog(context, preview);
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
      if (!mounted) return;
      showAppSnack(context, l10n.jsonDeleteDone(deleted));
      Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() => _deleting = false);
      showAppSnack(context, l10n.errorUnexpected);
    }
  }

  Future<bool> _showDeleteConfirmDialog(
    BuildContext context,
    DeletionPreview preview,
  ) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    final bool? result = await showGeneralDialog<bool>(
      context: context,
      barrierDismissible: true,
      barrierLabel: l10n.commonCancel,
      barrierColor: Colors.black54,
      pageBuilder: (BuildContext dialogContext, _, __) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Material(
            type: MaterialType.transparency,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: AppCard(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      l10n.jsonDeleteConfirmTitle(preview.found.length),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: palette.text,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      l10n.jsonDeleteConfirmBody,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: palette.sub,
                        fontSize: 13,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: AppButton(
                        l10n.commonCancel,
                        color: palette.soft,
                        foregroundColor: palette.text,
                        onPressed: () => Navigator.of(dialogContext).pop(false),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: AppButton(
                        l10n.commonDelete,
                        color: palette.soft,
                        foregroundColor: palette.danger,
                        onPressed: () => Navigator.of(dialogContext).pop(true),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return result ?? false;
  }
}

class _DeletionPreviewCard extends StatelessWidget {
  const _DeletionPreviewCard({
    required this.preview,
    required this.deleting,
    required this.onConfirm,
  });

  final DeletionPreview preview;
  final bool deleting;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    return AppCard(
      color: palette.soft,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            l10n.jsonDeletePreviewTitle,
            style: TextStyle(
              color: palette.text,
              fontWeight: FontWeight.w700,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 6),
          if (preview.errorCode != null)
            Text(
              preview.errorCode == 'bank'
                  ? l10n.jsonDeleteChooseBank
                  : (preview.errorCode == 'format'
                      ? l10n.jsonDeleteFormatError
                      : l10n.jsonInvalidFormat),
              style: TextStyle(color: palette.danger, fontSize: 13),
            )
          else ...<Widget>[
            if (preview.bankTitle.isNotEmpty)
              Text(
                preview.bankTitle,
                style: TextStyle(color: palette.sub, fontSize: 13),
              ),
            Text(
              l10n.jsonDeleteFound(preview.found.length),
              style: TextStyle(color: palette.text, fontSize: 13),
            ),
            if (preview.unknownIds.isNotEmpty)
              Text(
                l10n.jsonDeleteUnknown(preview.unknownIds.length),
                style: TextStyle(color: palette.sub, fontSize: 13),
              ),
            if (preview.wrongSubjectIds.isNotEmpty)
              Text(
                l10n.jsonDeleteWrong(preview.wrongSubjectIds.length),
                style: TextStyle(color: palette.danger, fontSize: 13),
              ),
            if (preview.invalidEntries.isNotEmpty)
              Text(
                l10n.jsonDeleteInvalid(preview.invalidEntries.length),
                style: TextStyle(color: palette.sub, fontSize: 13),
              ),
            if (preview.duplicateIds.isNotEmpty)
              Text(
                l10n.jsonDeleteInvalid(preview.duplicateIds.length),
                style: TextStyle(color: palette.sub, fontSize: 13),
              ),
            for (final question in preview.found.take(20))
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  '• ${question.externalId}: ${question.text}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: palette.text, fontSize: 13),
                ),
              ),
            if (!preview.canDelete) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                l10n.jsonDeleteEmpty,
                style: TextStyle(color: palette.sub, fontSize: 13),
              ),
            ] else ...<Widget>[
              const SizedBox(height: 10),
              AppButton(
                l10n.jsonDeleteConfirm,
                color: palette.danger,
                foregroundColor: Colors.white,
                onPressed: deleting ? null : onConfirm,
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _RestoreJsonDialog extends StatefulWidget {
  const _RestoreJsonDialog();

  @override
  State<_RestoreJsonDialog> createState() => _RestoreJsonDialogState();
}

class _RestoreJsonDialogState extends State<_RestoreJsonDialog> {
  final TextEditingController _controller = TextEditingController();

  Future<void> _pickFile() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    try {
      const XTypeGroup jsonGroup = XTypeGroup(
        label: 'JSON',
        extensions: <String>['json'],
        mimeTypes: <String>['application/json'],
      );
      final XFile? file = await openFile(
        acceptedTypeGroups: const <XTypeGroup>[jsonGroup],
      );
      if (file == null) return;
      final String text = await file.readAsString();
      if (!mounted) return;
      _controller.text = text;
    } catch (_) {
      if (!mounted) return;
      showAppSnack(context, l10n.settingsRestoreFileUnreadable);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.settingsRestoreTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            l10n.settingsRestoreWarn,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: _pickFile,
              icon: const Icon(LucideIcons.fileUp, size: 18),
              label: Text(l10n.settingsRestorePickFile),
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _controller,
            minLines: 5,
            maxLines: 8,
            style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            decoration: InputDecoration(
              hintText: l10n.settingsRestoreHint,
              border: const OutlineInputBorder(),
            ),
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_controller.text),
          child: Text(l10n.settingsRestoreApply),
        ),
      ],
    );
  }
}

class _RestorePreviewDialog extends StatelessWidget {
  const _RestorePreviewDialog({required this.preview});

  final BackupPreview preview;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    return AlertDialog(
      title: Text(l10n.settingsRestorePreviewTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'schemaVersion: ${preview.schemaVersion}',
              style: TextStyle(color: palette.sub, fontSize: 12),
            ),
            const SizedBox(height: 10),
            Text(l10n.settingsRestoreNewRows(preview.totalNew)),
            Text(l10n.settingsRestoreExisting(preview.totalExisting)),
            if (preview.totalConflicts > 0)
              Text(
                l10n.settingsRestoreConflicts(preview.totalConflicts),
                style: TextStyle(color: palette.danger),
              ),
            const SizedBox(height: 10),
            Text(
              l10n.settingsRestoreWarn,
              style: TextStyle(color: palette.danger, fontSize: 12),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.settingsRestoreMerge),
        ),
      ],
    );
  }
}
