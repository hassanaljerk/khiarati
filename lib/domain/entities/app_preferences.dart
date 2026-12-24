import 'package:flutter/material.dart';

/// Interface language preference. `system` follows the device locale.
enum AppLanguage {
  system,
  arabic,
  english;

  static AppLanguage fromName(String? value) {
    for (final AppLanguage language in AppLanguage.values) {
      if (language.name == value) return language;
    }
    return AppLanguage.system;
  }

  /// The concrete [Locale] this preference resolves to, or null to defer to
  /// the platform. Only English and Arabic are supported.
  Locale? get locale {
    switch (this) {
      case AppLanguage.system:
        return null;
      case AppLanguage.arabic:
        return const Locale('ar');
      case AppLanguage.english:
        return const Locale('en');
    }
  }

  /// The locale used by the app when running Arabic or English, regardless of
  /// the platform default. Used when `system` resolves to an unsupported one.
  static const Locale fallbackLocale = Locale('en');
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('ar'),
  ];
}

/// Theme preference. `system` follows the platform brightness.
enum ThemePreference {
  system,
  light,
  dark;

  static ThemePreference fromName(String? value) {
    for (final ThemePreference preference in ThemePreference.values) {
      if (preference.name == value) return preference;
    }
    return ThemePreference.system;
  }

  ThemeMode get themeMode {
    switch (this) {
      case ThemePreference.system:
        return ThemeMode.system;
      case ThemePreference.light:
        return ThemeMode.light;
      case ThemePreference.dark:
        return ThemeMode.dark;
    }
  }
}
