import 'package:flutter/material.dart';

import '../../ui/motion/app_page_transitions.dart';

/// Khiarati's visual identity, without Material 3.
///
/// Surfaces are flat and borderless. Only the bottom bar and answer options
/// float (see [floatingShadow]).
class AppTheme {
  const AppTheme._();

  static const Color seed = Color(0xFF0F766E);
  static const Color accent = Color(0xFFF59E0B);
  static const Color success = Color(0xFF15803D);
  static const Color danger = Color(0xFFB91C1C);
  static const Color ink = Color(0xFF102A35);

  static const String fontFamily = 'IBMPlexSansArabic';
  static const double _radius = 20;
  static const double pagePadding = 20;
  static const double sectionGap = 24;

  static const List<BoxShadow> floatingShadow = <BoxShadow>[
    BoxShadow(color: Color(0x24102A35), blurRadius: 24, offset: Offset(0, 10)),
  ];

  static RoundedRectangleBorder get cardShape =>
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(_radius));

  static ThemeData light() => _build(Brightness.light);

  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final bool isDark = brightness == Brightness.dark;
    final Color ground = Color(isDark ? 0xFF0C1C23 : 0xFFEEF3F4);
    final Color card = Color(isDark ? 0xFF16303B : 0xFFFFFFFF);
    final Color text = isDark ? const Color(0xFFE8F1F2) : ink;
    final Color sub = Color(isDark ? 0xFFA9C0C6 : 0xFF4C646E);
    final Color danger = Color(isDark ? 0xFFF87171 : 0xFFB91C1C);
    final ColorScheme scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: brightness,
    ).copyWith(
      primary: isDark ? const Color(0xFF5ECABB) : seed,
      onPrimary: isDark ? ink : Colors.white,
      tertiary: accent,
      surface: card,
      onSurface: text,
      onSurfaceVariant: sub,
      error: danger,
      onError: isDark ? ink : Colors.white,
    );
    const StadiumBorder pill = StadiumBorder();
    const ButtonStyle button = ButtonStyle(
      minimumSize: WidgetStatePropertyAll<Size>(Size(64, 52)),
      shape: WidgetStatePropertyAll<OutlinedBorder>(pill),
      textStyle: WidgetStatePropertyAll<TextStyle>(
        TextStyle(fontFamily: fontFamily, fontWeight: FontWeight.w700),
      ),
    );

    return ThemeData(
      useMaterial3: false,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: <TargetPlatform, PageTransitionsBuilder>{
          TargetPlatform.android: AppPageTransitions(),
          TargetPlatform.iOS: AppPageTransitions(),
        },
      ),
      brightness: brightness,
      colorScheme: scheme,
      primaryColor: scheme.primary,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: ground,
      cardColor: card,
      appBarTheme: AppBarTheme(
        elevation: 0,
        centerTitle: false,
        backgroundColor: ground,
        foregroundColor: text,
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 22,
          fontWeight: FontWeight.w700,
          color: text,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: card,
        margin: EdgeInsets.zero,
        shape: cardShape,
        clipBehavior: Clip.antiAlias,
      ),
      filledButtonTheme: const FilledButtonThemeData(style: button),
      outlinedButtonTheme: const OutlinedButtonThemeData(style: button),
      textButtonTheme: const TextButtonThemeData(style: button),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: card,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(_radius),
          borderSide: BorderSide.none,
        ),
      ),
      chipTheme: ChipThemeData.fromDefaults(
        secondaryColor: scheme.primary,
        brightness: brightness,
        labelStyle: TextStyle(fontFamily: fontFamily, color: text),
      ),
      dialogTheme: DialogThemeData(backgroundColor: card, shape: cardShape),
      bottomSheetTheme: const BottomSheetThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        clipBehavior: Clip.antiAlias,
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: pill,
      ),
    );
  }
}
