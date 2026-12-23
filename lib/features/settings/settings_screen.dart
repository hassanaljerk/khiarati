import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/app_page.dart';
import '../../core/widgets/app_section.dart';
import '../../core/widgets/dialogs.dart';
import '../../data/services/backup_service.dart';
import '../../domain/entities/app_preferences.dart';
import '../../domain/entities/app_settings.dart';
import '../../domain/entities/study_mode.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';
import '../data_management/json_management_screen.dart';
import '../onboarding/onboarding_screen.dart';
import '../quiz/study_mode_text.dart';
import 'ai_settings_section.dart';

/// AI provider/key, language, theme, learning rules, backup/restore and about
/// in the approved row-based settings design.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    final AppSettings settings = ref.watch(settingsControllerProvider);
    final SettingsController controller = ref.read(
      settingsControllerProvider.notifier,
    );
    final String developer = AppConstants.developerName(
      Localizations.localeOf(context).languageCode,
    );

    return AppPage(
      bottomSafe: false,
      children: <Widget>[
        AppHeader(title: l10n.settingsTitle),
        Text(
          l10n.appTagline,
          style: TextStyle(color: palette.sub, fontSize: 13, height: 1.5),
        ),
        AppSectionTitle(l10n.settingsAppearance),
        AppActionRow(
          icon: LucideIcons.moon,
          title: l10n.settingsTheme,
          subtitle: _themeLabel(l10n, settings.theme),
          onTap: () async {
            final ThemePreference? value = await _pickOption<ThemePreference>(
              context,
              l10n.settingsTheme,
              settings.theme,
              <(ThemePreference, String)>[
                (ThemePreference.system, l10n.settingsThemeSystem),
                (ThemePreference.light, l10n.settingsThemeLight),
                (ThemePreference.dark, l10n.settingsThemeDark),
              ],
            );
            if (value != null) await controller.setTheme(value);
          },
        ),
        AppActionRow(
          icon: LucideIcons.globe,
          title: l10n.settingsLanguage,
          subtitle: _languageLabel(l10n, settings.language),
          onTap: () async {
            final AppLanguage? value = await _pickOption<AppLanguage>(
              context,
              l10n.settingsLanguage,
              settings.language,
              <(AppLanguage, String)>[
                (AppLanguage.system, l10n.settingsLanguageSystem),
                (AppLanguage.arabic, l10n.settingsLanguageArabic),
                (AppLanguage.english, l10n.settingsLanguageEnglish),
              ],
            );
            if (value != null) await controller.setLanguage(value);
          },
        ),
        AppSectionTitle(l10n.settingsLearning),
        AppActionRow(
          icon: LucideIcons.flag,
          title: l10n.settingsMasteryThreshold,
          subtitle: l10n.settingsThresholdValue(settings.masteryThreshold),
          onTap: () async {
            final int? value = await _pickOption<int>(
              context,
              l10n.settingsMasteryThreshold,
              settings.masteryThreshold,
              <(int, String)>[
                for (final int option in AppConstants.masteryThresholdOptions)
                  (option, l10n.settingsThresholdValue(option)),
              ],
            );
            if (value != null) await controller.setMasteryThreshold(value);
          },
        ),
        AppActionRow(
          icon: LucideIcons.sparkles,
          title: l10n.settingsDefaultMode,
          subtitle: studyModeTitle(l10n, settings.defaultStudyMode),
          onTap: () async {
            final StudyMode? value = await _pickOption<StudyMode>(
              context,
              l10n.settingsDefaultMode,
              settings.defaultStudyMode,
              <(StudyMode, String)>[
                for (final StudyMode mode in StudyMode.values)
                  (mode, studyModeTitle(l10n, mode)),
              ],
            );
            if (value != null) await controller.setDefaultStudyMode(value);
          },
        ),
        AppActionRow(
          icon: LucideIcons.shuffle,
          title: l10n.settingsOrder,
          subtitle: settings.randomOrder
              ? l10n.settingsOrderRandom
              : l10n.settingsOrderSequential,
          onTap: () => controller.setRandomOrder(!settings.randomOrder),
        ),
        AppSectionTitle(l10n.aiSection),
        const AiSettingsSection(),
        AppSectionTitle(l10n.settingsTools),
        AppActionRow(
          icon: LucideIcons.sparkles,
          title: l10n.promptTitle,
          subtitle: l10n.promptOpenDesc,
          onTap: () => context.push<void>('/prompt'),
        ),
        AppSectionTitle(l10n.settingsData),
        AppActionRow(
          icon: LucideIcons.archive,
          title: l10n.settingsBackup,
          subtitle: l10n.settingsBackupDesc,
          onTap: () => _backup(context, ref),
        ),
        AppActionRow(
          icon: LucideIcons.hardDriveUpload,
          title: l10n.settingsRestore,
          subtitle: l10n.settingsRestoreDesc,
          onTap: () => _restore(context, ref),
        ),
        AppActionRow(
          icon: LucideIcons.fileJson,
          title: l10n.settingsJsonTools,
          subtitle: l10n.settingsJsonToolsDesc,
          onTap: () => Navigator.of(context).push<void>(
            AppPageRoute<void>(
              builder: (_) => const JsonManagementScreen(),
            ),
          ),
        ),
        AppSectionTitle(l10n.settingsDangerZone),
        AppActionRow(
          icon: LucideIcons.trash2,
          title: l10n.settingsReset,
          subtitle: l10n.settingsResetBody,
          iconColor: palette.danger,
          titleColor: palette.danger,
          onTap: () => _reset(context, ref),
        ),
        AppSectionTitle(l10n.settingsAbout),
        AppActionRow(
          icon: LucideIcons.user,
          title: l10n.settingsDeveloper,
          subtitle: developer,
        ),
        AppActionRow(
          icon: LucideIcons.play,
          title: l10n.settingsIntro,
          subtitle: l10n.settingsIntroDesc,
          onTap: () {
            Navigator.of(context).push<void>(
              AppPageRoute<void>(
                builder: (BuildContext routeContext) => OnboardingScreen(
                  replay: true,
                  onDone: () => Navigator.of(routeContext).pop(),
                ),
              ),
            );
          },
        ),
        AppActionRow(
          icon: LucideIcons.info,
          title: l10n.settingsVersion,
          subtitle: AppConstants.appVersion,
        ),
        AppActionRow(
          icon: LucideIcons.shieldCheck,
          title: l10n.settingsProtocol,
          subtitle:
              '${AppConstants.importProtocolIdKq2} · ${l10n.settingsProtocolDesc}',
        ),
        const SizedBox(height: 12),
        Text(
          '${l10n.appName} · ${AppConstants.appVersion}',
          textAlign: TextAlign.center,
          style: TextStyle(color: palette.sub, fontSize: 12),
        ),
      ],
    );
  }

  Future<T?> _pickOption<T>(
    BuildContext context,
    String title,
    T current,
    List<(T, String)> options,
  ) {
    final AppPalette palette = AppPalette.of(context);
    return showDialog<T>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: Text(title),
        contentPadding: const EdgeInsets.symmetric(vertical: 12),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              for (final (T value, String label) in options)
                InkWell(
                  onTap: () => Navigator.of(dialogContext).pop(value),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 12,
                    ),
                    child: Row(
                      children: <Widget>[
                        Icon(
                          value == current
                              ? LucideIcons.circleDot
                              : LucideIcons.circle,
                          size: 20,
                          color:
                              value == current ? palette.primary : palette.sub,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            label,
                            style: TextStyle(
                              color: palette.text,
                              fontSize: 15,
                              fontWeight: value == current
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(AppLocalizations.of(context).commonCancel),
          ),
        ],
      ),
    );
  }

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
        final FileSaveLocation? location = await getSaveLocation(
          suggestedName: 'khiarati-backup.json',
        );
        if (location != null && location.path.isNotEmpty) {
          await File(location.path).writeAsString(json);
          savedToFile = true;
        }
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
