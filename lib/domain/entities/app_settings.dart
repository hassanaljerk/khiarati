import 'app_preferences.dart';
import 'study_mode.dart';

/// User-visible, persisted preferences. Immutable; the settings controller
/// replaces the whole object on each change and writes it through to storage.
class AppSettings {
  const AppSettings({
    this.language = AppLanguage.system,
    this.theme = ThemePreference.system,
    this.masteryThreshold = 2,
    this.defaultStudyMode = StudyMode.smartRetry,
    this.randomOrder = false,
    this.showOnboarding = false,
  });

  final AppLanguage language;
  final ThemePreference theme;

  /// Number of consecutive correct answers required for mastery (1..5).
  final int masteryThreshold;

  /// Pre-selected study mode when opening a bank.
  final StudyMode defaultStudyMode;

  /// Whether "All Questions" / "Full Review" default to random order.
  final bool randomOrder;

  /// True until the welcome tour has been completed or skipped. Stored as the
  /// inverse of a "done" flag so a fresh install (missing preference) shows the
  /// introduction exactly once.
  final bool showOnboarding;

  AppSettings copyWith({
    AppLanguage? language,
    ThemePreference? theme,
    int? masteryThreshold,
    StudyMode? defaultStudyMode,
    bool? randomOrder,
    bool? showOnboarding,
  }) {
    return AppSettings(
      language: language ?? this.language,
      theme: theme ?? this.theme,
      masteryThreshold: masteryThreshold ?? this.masteryThreshold,
      defaultStudyMode: defaultStudyMode ?? this.defaultStudyMode,
      randomOrder: randomOrder ?? this.randomOrder,
      showOnboarding: showOnboarding ?? this.showOnboarding,
    );
  }
}
