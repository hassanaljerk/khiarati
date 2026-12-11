import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/app_constants.dart';
import '../../domain/entities/app_preferences.dart';
import '../../domain/entities/app_settings.dart';
import '../../domain/entities/study_mode.dart';

/// Persists the small preferences that are not part of the question database.
///
/// Readers are tolerant: a missing or corrupt value falls back to a safe
/// default rather than crashing the app.
class SettingsRepository {
  const SettingsRepository();

  Future<AppSettings> load() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final int threshold = prefs.getInt(AppConstants.prefMasteryThreshold) ??
        AppConstants.defaultMasteryThreshold;
    return AppSettings(
      language: AppLanguage.fromName(
        prefs.getString(AppConstants.prefLanguage),
      ),
      theme: ThemePreference.fromName(prefs.getString(AppConstants.prefTheme)),
      masteryThreshold:
          threshold < 1 ? AppConstants.defaultMasteryThreshold : threshold,
      defaultStudyMode: StudyMode.fromName(
        prefs.getString(AppConstants.prefDefaultMode),
      ),
      randomOrder: prefs.getBool(AppConstants.prefRandomOrder) ?? false,
      showOnboarding:
          !(prefs.getBool(AppConstants.prefOnboardingDone) ?? false),
    );
  }

  Future<void> save(AppSettings settings) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppConstants.prefLanguage, settings.language.name);
    await prefs.setString(AppConstants.prefTheme, settings.theme.name);
    await prefs.setInt(
      AppConstants.prefMasteryThreshold,
      settings.masteryThreshold,
    );
    await prefs.setString(
      AppConstants.prefDefaultMode,
      settings.defaultStudyMode.name,
    );
    await prefs.setBool(AppConstants.prefRandomOrder, settings.randomOrder);
    await prefs.setBool(
      AppConstants.prefOnboardingDone,
      !settings.showOnboarding,
    );
  }
}
