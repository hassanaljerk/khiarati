import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/section_header.dart';
import '../../data/services/backup_service.dart';
import '../../domain/entities/app_preferences.dart';
import '../../domain/entities/app_settings.dart';
import '../../domain/entities/study_mode.dart';
import '../../l10n/app_localizations.dart';
import '../data_management/json_management_screen.dart';
import '../onboarding/onboarding_screen.dart';
import '../quiz/study_mode_text.dart';
import 'ai_settings_section.dart';

/// AI provider/key, language, theme, learning rules, backup/restore and about.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppSettings settings = ref.watch(settingsControllerProvider);
    final SettingsController controller = ref.read(
      settingsControllerProvider.notifier,
    );
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 74,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Text(
              l10n.settingsTitle,
              style: Theme.of(context)
                  .textTheme
                  .headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 2),
            Text(
              l10n.appTagline,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppTheme.pagePadding,
          8,
          AppTheme.pagePadding,
          40,
        ),
        children: <Widget>[
          SectionHeader(title: l10n.aiSection),
          const SizedBox(height: 8),
          const AiSettingsSection(),
          const SizedBox(height: AppTheme.sectionGap),
          SectionHeader(title: l10n.settingsAppearance),
          const SizedBox(height: 8),
          _SettingsCard(
            children: <Widget>[
              ListTile(
                leading: const Icon(LucideIcons.palette, size: 22),
                title: Text(l10n.settingsTheme),
                subtitle: Text(_themeLabel(l10n, settings.theme)),
                trailing: DropdownButton<ThemePreference>(
                  value: settings.theme,
                  underline: const SizedBox.shrink(),
                  onChanged: (ThemePreference? value) {
                    if (value != null) controller.setTheme(value);
                  },
                  items: <DropdownMenuItem<ThemePreference>>[
                    DropdownMenuItem<ThemePreference>(
                      value: ThemePreference.system,
                      child: Text(l10n.settingsThemeSystem),
                    ),
                    DropdownMenuItem<ThemePreference>(
                      value: ThemePreference.light,
                      child: Text(l10n.settingsThemeLight),
                    ),
                    DropdownMenuItem<ThemePreference>(
                      value: ThemePreference.dark,
                      child: Text(l10n.settingsThemeDark),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(LucideIcons.languages, size: 22),
                title: Text(l10n.settingsLanguage),
                subtitle: Text(_languageLabel(l10n, settings.language)),
                trailing: DropdownButton<AppLanguage>(
                  value: settings.language,
                  underline: const SizedBox.shrink(),
                  onChanged: (AppLanguage? value) {
                    if (value != null) controller.setLanguage(value);
                  },
                  items: <DropdownMenuItem<AppLanguage>>[
                    DropdownMenuItem<AppLanguage>(
                      value: AppLanguage.system,
                      child: Text(l10n.settingsLanguageSystem),
                    ),
                    DropdownMenuItem<AppLanguage>(
                      value: AppLanguage.arabic,
                      child: Text(l10n.settingsLanguageArabic),
                    ),
                    DropdownMenuItem<AppLanguage>(
                      value: AppLanguage.english,
                      child: Text(l10n.settingsLanguageEnglish),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppTheme.sectionGap),
          SectionHeader(title: l10n.settingsLearning),
          const SizedBox(height: 8),
          _SettingsCard(
            children: <Widget>[
              ListTile(
                leading: const Icon(LucideIcons.flag, size: 22),
                title: Text(l10n.settingsMasteryThreshold),
                subtitle: Text(l10n.settingsMasteryThresholdDesc),
                trailing: DropdownButton<int>(
                  value: AppConstants.masteryThresholdOptions.contains(
                    settings.masteryThreshold,
                  )
                      ? settings.masteryThreshold
                      : AppConstants.defaultMasteryThreshold,
                  underline: const SizedBox.shrink(),
                  onChanged: (int? value) {
                    if (value != null) controller.setMasteryThreshold(value);
                  },
                  items: AppConstants.masteryThresholdOptions
                      .map(
                        (int value) => DropdownMenuItem<int>(
                          value: value,
                          child: Text(l10n.settingsThresholdValue(value)),
                        ),
                      )
                      .toList(),
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(LucideIcons.sparkles, size: 22),
                title: Text(l10n.settingsDefaultMode),
                trailing: DropdownButton<StudyMode>(
                  value: settings.defaultStudyMode,
                  underline: const SizedBox.shrink(),
                  onChanged: (StudyMode? value) {
                    if (value != null) controller.setDefaultStudyMode(value);
                  },
                  items: StudyMode.values
                      .map(
                        (StudyMode mode) => DropdownMenuItem<StudyMode>(
                          value: mode,
                          child: Text(studyModeTitle(l10n, mode)),
                        ),
                      )
                      .toList(),
                ),
              ),
              const Divider(height: 1),
              SwitchListTile(
                secondary: const Icon(LucideIcons.shuffle, size: 22),
                title: Text(l10n.settingsOrder),
                subtitle: Text(
                  settings.randomOrder
                      ? l10n.settingsOrderRandom
                      : l10n.settingsOrderSequential,
                ),
                value: settings.randomOrder,
                onChanged: controller.setRandomOrder,
              ),
            ],
          ),
          const SizedBox(height: AppTheme.sectionGap),
          SectionHeader(title: l10n.settingsTools),
          const SizedBox(height: 8),
          _SettingsCard(
            children: <Widget>[
              ListTile(
                leading: const Icon(LucideIcons.sparkles, size: 22),
                title: Text(l10n.promptTitle),
                subtitle: Text(l10n.promptOpenDesc),
                trailing: Icon(
                  _chevron(context),
                  size: 20,
                  color: scheme.onSurfaceVariant,
                ),
                onTap: () => context.push<void>('/prompt'),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(LucideIcons.fileJson, size: 22),
                title: Text(l10n.settingsJsonTools),
                subtitle: Text(l10n.settingsJsonToolsDesc),
                trailing: Icon(
                  _chevron(context),
                  size: 20,
                  color: scheme.onSurfaceVariant,
                ),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const JsonManagementScreen(),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppTheme.sectionGap),
          SectionHeader(title: l10n.settingsData),
          const SizedBox(height: 8),
          _SettingsCard(
            children: <Widget>[
              ListTile(
                leading: const Icon(LucideIcons.archive, size: 22),
                title: Text(l10n.settingsBackup),
                subtitle: Text(l10n.settingsBackupDesc),
                onTap: () => _backup(context, ref),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(LucideIcons.hardDriveUpload, size: 22),
                title: Text(l10n.settingsRestore),
                subtitle: Text(l10n.settingsRestoreDesc),
                onTap: () => _restore(context, ref),
              ),
            ],
          ),
          const SizedBox(height: AppTheme.sectionGap),
          SectionHeader(title: l10n.settingsDangerZone),
          const SizedBox(height: 8),
          _SettingsCard(
            children: <Widget>[
              ListTile(
                leading: Icon(
                  LucideIcons.trash2,
                  size: 22,
                  color: scheme.error,
                ),
                title: Text(
                  l10n.settingsReset,
                  style: TextStyle(color: scheme.error),
                ),
                subtitle: Text(l10n.settingsResetBody),
                onTap: () => _reset(context, ref),
              ),
            ],
          ),
          const SizedBox(height: AppTheme.sectionGap),
          SectionHeader(title: l10n.settingsAbout),
          const SizedBox(height: 8),
          _SettingsCard(
            children: <Widget>[
              ListTile(
                leading: const Icon(LucideIcons.user, size: 22),
                title: Text(l10n.settingsDeveloper),
                subtitle: Text(
                  AppConstants.developerName(
                    Localizations.localeOf(context).languageCode,
                  ),
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(LucideIcons.play, size: 22),
                title: Text(l10n.settingsIntro),
                subtitle: Text(l10n.settingsIntroDesc),
                trailing: Icon(
                  _chevron(context),
                  size: 20,
                  color: scheme.onSurfaceVariant,
                ),
                onTap: () {
                  final NavigatorState navigator = Navigator.of(context);
                  navigator.push(
                    MaterialPageRoute<void>(
                      builder: (BuildContext routeContext) => OnboardingScreen(
                        replay: true,
                        onDone: () => Navigator.of(routeContext).pop(),
                      ),
                    ),
                  );
                },
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(LucideIcons.info, size: 22),
                title: Text(l10n.settingsVersion),
                trailing: const Text(AppConstants.appVersion),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(LucideIcons.shieldCheck, size: 22),
                title: Text(l10n.settingsProtocol),
                subtitle: Text(l10n.settingsProtocolDesc),
                trailing: const Text(AppConstants.importProtocolIdKq2),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Center(
            child: Text(
              '${l10n.appName} · ${AppConstants.appVersion}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
          ),
        ],
      ),
    );
  }

  IconData _chevron(BuildContext context) =>
      Directionality.of(context) == TextDirection.rtl
          ? LucideIcons.chevronLeft
          : LucideIcons.chevronRight;

  String _themeLabel(AppLocalizations l10n, ThemePreference theme) {
    switch (theme) {
      case ThemePreference.system:
        return l10n.settingsThemeSystem;
      case ThemePreference.light:
        return l10n.settingsThemeLight;
      case ThemePreference.dark:
        return l10n.settingsThemeDark;
    }
  }

  String _languageLabel(AppLocalizations l10n, AppLanguage language) {
    switch (language) {
      case AppLanguage.system:
        return l10n.settingsLanguageSystem;
      case AppLanguage.arabic:
        return l10n.settingsLanguageArabic;
      case AppLanguage.english:
        return l10n.settingsLanguageEnglish;
    }
  }

  Future<void> _backup(BuildContext context, WidgetRef ref) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    try {
      final String json = await ref.read(backupServiceProvider).export();
      await Clipboard.setData(ClipboardData(text: json));
      bool savedToFile = false;
      try {
        final String? path = await FilePicker.platform.saveFile(
          dialogTitle: 'khiarati-backup.json',
          fileName: 'khiarati-backup.json',
          type: FileType.custom,
          allowedExtensions: <String>['json'],
          bytes: Uint8List.fromList(utf8.encode(json)),
        );
        savedToFile = path != null && path.isNotEmpty;
      } catch (_) {
        // Saving a file is optional on platforms without a document picker;
        // the backup is still on the clipboard.
      }
      if (!context.mounted) return;
      showAppSnack(
        context,
        savedToFile ? l10n.settingsBackupFileSaved : l10n.settingsBackupCopied,
      );
    } catch (_) {
      if (!context.mounted) return;
      showAppSnack(context, l10n.errorUnexpected);
    }
  }

  Future<void> _restore(BuildContext context, WidgetRef ref) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String? raw = await showDialog<String>(
      context: context,
      builder: (_) => const _RestoreDialog(),
    );
    if (raw == null || raw.trim().isEmpty) return;
    final BackupService backup = ref.read(backupServiceProvider);
    final BackupPreview preview;
    try {
      preview = await backup.preview(raw);
    } on BackupException catch (error) {
      if (!context.mounted) return;
      showAppSnack(context, l10n.settingsRestoreFailed(error.code));
      return;
    } catch (_) {
      if (!context.mounted) return;
      showAppSnack(context, l10n.settingsRestoreFailed('unknown'));
      return;
    }
    if (!context.mounted) return;
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => _RestorePreviewDialog(preview: preview),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      final BackupRestoreReport report = await backup.restore(raw);
      if (report.settings != null) {
        await ref
            .read(settingsControllerProvider.notifier)
            .adoptSettings(report.settings!);
      }
      ref.invalidate(banksControllerProvider);
      ref.invalidate(statisticsProvider);
      ref.invalidate(statisticsForBankProvider);
      ref.invalidate(dailyReviewProvider);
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
      if (!context.mounted) return;
      showAppSnack(
        context,
        l10n.settingsRestoreReport(
          report.added,
          report.existing,
          report.conflicts,
        ),
      );
    } on BackupException catch (error) {
      if (!context.mounted) return;
      showAppSnack(context, l10n.settingsRestoreFailed(error.code));
    } catch (_) {
      if (!context.mounted) return;
      showAppSnack(context, l10n.settingsRestoreFailed('unknown'));
    }
  }

  Future<void> _reset(BuildContext context, WidgetRef ref) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool confirmed = await showConfirmDialog(
      context,
      title: l10n.settingsResetTitle,
      message: l10n.settingsResetBody,
      confirmLabel: l10n.settingsResetConfirm,
    );
    if (!confirmed) return;
    try {
      await ref.read(backupServiceProvider).wipe();
      await ref
          .read(settingsControllerProvider.notifier)
          .resetLearningPreferences();
      ref.invalidate(banksControllerProvider);
      ref.invalidate(statisticsProvider);
      ref.invalidate(statisticsForBankProvider);
      ref.invalidate(dailyReviewProvider);
      if (!context.mounted) return;
      showAppSnack(context, l10n.settingsResetDone);
    } catch (_) {
      if (!context.mounted) return;
      showAppSnack(context, l10n.errorUnexpected);
    }
  }
}

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );
  }
}

class _RestoreDialog extends StatefulWidget {
  const _RestoreDialog();

  @override
  State<_RestoreDialog> createState() => _RestoreDialogState();
}

class _RestoreDialogState extends State<_RestoreDialog> {
  final TextEditingController _controller = TextEditingController();

  Future<void> _pickFile() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    try {
      final FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: <String>['json'],
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;
      final PlatformFile file = result.files.single;
      Uint8List? bytes = file.bytes;
      if (bytes == null && file.path != null) {
        bytes = await File(file.path!).readAsBytes();
      }
      if (!mounted) return;
      if (bytes == null) {
        showAppSnack(context, l10n.settingsRestoreFileUnreadable);
        return;
      }
      _controller.text = utf8.decode(bytes);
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
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: Text(l10n.settingsRestorePreviewTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'schemaVersion: ${preview.schemaVersion}',
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
            ),
            const SizedBox(height: 10),
            Text(l10n.settingsRestoreNewRows(preview.totalNew)),
            Text(l10n.settingsRestoreExisting(preview.totalExisting)),
            if (preview.totalConflicts > 0)
              Text(
                l10n.settingsRestoreConflicts(preview.totalConflicts),
                style: TextStyle(color: scheme.error),
              ),
            const SizedBox(height: 10),
            Text(
              l10n.settingsRestoreWarn,
              style: TextStyle(color: scheme.error, fontSize: 12),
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
