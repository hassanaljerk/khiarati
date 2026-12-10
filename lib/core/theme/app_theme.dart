import 'package:flutter/material.dart';

/// Khiarati's visual identity.
///
/// The palette is seeded from the brand teal; amber is reserved for the
/// "chosen answer" accent (the same colour as the highlighted option dot in the
/// logo). Only version-stable [ThemeData] fields are set here so the build does
/// not depend on theme-class renames between Flutter releases.
class AppTheme {
  const AppTheme._();

  static const Color seed = Color(0xFF0F766E);
  static const Color accent = Color(0xFFF59E0B);
  static const Color success = Color(0xFF15803D);
  static const Color danger = Color(0xFFB91C1C);

  static const String fontFamily = 'Almarai';

  static ThemeData light() => _build(Brightness.light);

  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final ColorScheme scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: brightness,
    ).copyWith(
      tertiary: accent,
      onTertiary: Colors.white,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: scheme.surface,
      visualDensity: VisualDensity.adaptivePlatformDensity,
    );
  }

  /// Standard card shape shared by the hand-built surfaces.
  static RoundedRectangleBorder get cardShape =>
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(20));

  static const double pagePadding = 20;
  static const double sectionGap = 24;
}