import 'package:flutter/material.dart';

/// Colour tokens from the approved visual reference
/// `docs/design/khiarati_all.dart.txt`.
///
/// The values mirror the design's light and dark palettes so every redesigned
/// screen reads from the same source instead of hardcoding colours.
class AppPalette {
  const AppPalette._(this.isDark);

  factory AppPalette.of(BuildContext context) =>
      AppPalette._(Theme.of(context).brightness == Brightness.dark);

  final bool isDark;

  /// The accent used for subject/material cards.
  static const Color subjectColor = Color(0xFF3F51A3);

  static const List<Color> _materialColors = <Color>[
    subjectColor,
    Color(0xFF0F766E),
    Color(0xFFA4522D),
    Color(0xFF6D4AA8),
    Color(0xFF0E7490),
    Color(0xFF9A3412),
  ];

  /// Stable material accent colour derived from the material id (or its
  /// list position when no id is available).
  static Color materialColor(int seed) =>
      _materialColors[seed.abs() % _materialColors.length];

  Color get ground => Color(isDark ? 0xFF0C1C23 : 0xFFEEF3F4);
  Color get surface => Color(isDark ? 0xFF16303B : 0xFFFFFFFF);
  Color get soft => Color(isDark ? 0xFF1D3A46 : 0xFFE4EDEE);
  Color get qBox => Color(isDark ? 0xFF22424F : 0xFF102A35);
  Color get text => Color(isDark ? 0xFFE8F1F2 : 0xFF102A35);
  Color get sub => Color(isDark ? 0xFFA9C0C6 : 0xFF4C646E);
  Color get primary => Color(isDark ? 0xFF5ECABB : 0xFF0F766E);
  Color get onPrimary => Color(isDark ? 0xFF102A35 : 0xFFFFFFFF);
  Color get success => Color(isDark ? 0xFF4ADE80 : 0xFF15803D);
  Color get danger => Color(isDark ? 0xFFF87171 : 0xFFB91C1C);

  /// A soft tint of [color] over the surface, used for selected/faded states.
  Color tint(Color color) => Color.alphaBlend(
        color.withValues(alpha: isDark ? 0.18 : 0.12),
        surface,
      );
}
