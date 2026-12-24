import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
import '../onboarding/onboarding_screen.dart';
import '../prompts/prompt_screen.dart';
import '../quiz/study_mode_text.dart';

/// Language, theme, learning rules, backup/restore and about.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppSettings settings = ref.watch(settingsControllerProvider);
    final SettingsController controller = ref.read(
      settingsControllerProvider.notifier,
    );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsTitle)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppTheme.pagePadding,
          12,
          AppTheme.pagePadding,
          40,
        ),
        children: <Widget>[
          SectionHeader(title: l10n.settingsAppearance),
          const SizedBox(height: 8),
          _SettingsCard(
            children: <Widget>[
              ListTile(
                leading: const Icon(Icons.translate),
                title: Text(l10n.settingsLanguage),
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
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.brightness_6_outlined),
                title: Text(l10n.settingsTheme),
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
            ],
          ),
          const SizedBox(height: AppTheme.sectionGap),
          SectionHeader(title: l10n.settingsLearning),
          const SizedBox(height: 8),
          _SettingsCard(
            children: <Widget>[
              ListTile(
                leading: const Icon(Icons.flag_outlined),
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
                leading: const Icon(Icons.auto_awesome_outlined),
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
                secondary: const Icon(Icons.shuffle),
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
                leading: const Icon(Icons.auto_awesome_outlined),
                title: Text(l10n.promptTitle),
                subtitle: Text(l10n.promptOpenDesc),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const PromptScreen(),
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
                leading: const Icon(Icons.backup_outlined),
                title: Text(l10n.settingsBackup),
                subtitle: Text(l10n.settingsBackupDesc),
                onTap: () => _backup(context, ref),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.restore_outlined),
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
                  Icons.delete_forever_outlined,
                  color: Theme.of(context).colorScheme.error,
                ),
                title: Text(
                  l10n.settingsReset,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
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
                leading: const Icon(Icons.person_outline),
                title: Text(l10n.settingsDeveloper),
                subtitle: Text(
                  AppConstants.developerName(
                    Localizations.localeOf(context).languageCode,
                  ),
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.slideshow_outlined),
                title: Text(l10n.settingsIntro),
                subtitle: Text(l10n.settingsIntroDesc),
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
                leading: const Icon(Icons.info_outline),
                title: Text(l10n.settingsVersion),
                trailing: const Text(AppConstants.appVersion),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.verified_outlined),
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
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _backup(BuildContext context, WidgetRef ref) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    try {
      final String json = await ref.read(backupServiceProvider).export();
      await Clipboard.setData(ClipboardData(text: json));
      if (!context.mounted) return;
      showAppSnack(context, l10n.settingsBackupCopied);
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
    try {
      final int threshold =
          ref.read(settingsControllerProvider).masteryThreshold;
      await ref
          .read(backupServiceProvider)
          .restore(raw, masteryThreshold: threshold);
      ref.invalidateAllDatabaseProviders();
      if (!context.mounted) return;
      showAppSnack(context, l10n.settingsRestoreSuccess);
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
      try {
        await ref
            .read(settingsControllerProvider.notifier)
            .resetLearningPreferences();
      } finally {
        ref.invalidateAllDatabaseProviders();
      }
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
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      color: Theme.of(context)
          .colorScheme
          .surfaceContainerHighest
          .withValues(alpha: 0.3),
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
          const SizedBox(height: 12),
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
