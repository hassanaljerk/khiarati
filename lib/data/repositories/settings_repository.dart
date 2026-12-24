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
    final int savedThreshold =
        _readInt(prefs, AppConstants.prefMasteryThreshold) ??
            AppConstants.defaultMasteryThreshold;
    final int threshold =
        AppConstants.masteryThresholdOptions.contains(savedThreshold)
            ? savedThreshold
            : AppConstants.defaultMasteryThreshold;
    return AppSettings(
      language: AppLanguage.fromName(
        _readString(prefs, AppConstants.prefLanguage),
      ),
      theme: ThemePreference.fromName(
        _readString(prefs, AppConstants.prefTheme),
      ),
      masteryThreshold: threshold,
      defaultStudyMode: StudyMode.fromName(
        _readString(prefs, AppConstants.prefDefaultMode),
      ),
      randomOrder: _readBool(prefs, AppConstants.prefRandomOrder) ?? false,
      showOnboarding:
          !(_readBool(prefs, AppConstants.prefOnboardingDone) ?? false),
    );
  }

  String? _readString(SharedPreferences prefs, String key) {
    try {
      return prefs.getString(key);
    } catch (_) {
      return null;
    }
  }

  int? _readInt(SharedPreferences prefs, String key) {
    try {
      return prefs.getInt(key);
    } catch (_) {
      return null;
    }
  }

  bool? _readBool(SharedPreferences prefs, String key) {
    try {
      return prefs.getBool(key);
    } catch (_) {
      return null;
    }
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
