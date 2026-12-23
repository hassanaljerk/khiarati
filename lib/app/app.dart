import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme/app_theme.dart';
import '../l10n/app_localizations.dart';
import '../features/onboarding/key_setup_screen.dart';
import '../features/onboarding/onboarding_screen.dart';
import '../features/shell/shell_screen.dart';
import 'providers.dart';
import 'router.dart';

/// The root widget. Owns the theme, locale and localization delegates.
class KhiaratiApp extends ConsumerWidget {
  const KhiaratiApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsControllerProvider);
    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      routerConfig: appRouter,
      onGenerateTitle: (BuildContext context) =>
          AppLocalizations.of(context).appName,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: settings.theme.themeMode,
      locale: settings.language.locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const <LocalizationsDelegate<Object>>[
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      localeResolutionCallback: (Locale? locale, Iterable<Locale> supported) {
        if (locale != null &&
            supported.any(
              (Locale l) => l.languageCode == locale.languageCode,
            )) {
          return locale;
        }
        return const Locale('en');
      },
      builder: (BuildContext context, Widget? child) {
        if (ref.watch(keySetupRequiredProvider)) {
          return const KeySetupScreen();
        }
        if (settings.showOnboarding) {
          return OnboardingScreen(
            onDone: () => ref
                .read(settingsControllerProvider.notifier)
                .completeOnboarding(),
          );
        }
        return child ?? const ShellScreen();
      },
    );
  }
}
