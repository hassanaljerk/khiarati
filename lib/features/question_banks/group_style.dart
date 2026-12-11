import 'package:flutter/material.dart';

import '../../domain/entities/study_group.dart';

/// The palette a study group's colour can be chosen from, as ARGB integers so
/// the stored value and the picker need no `Color.value` round-trip.
const List<int> kGroupColorValues = <int>[
  0xFF0F766E, // teal (brand)
  0xFF2563EB, // blue
  0xFF7C3AED, // violet
  0xFFDB2777, // pink
  0xFF16A34A, // green
  0xFFEA580C, // orange
  0xFFCA8A04, // amber-dark
  0xFF64748B, // slate
];

/// Icon keys a study group may use. Stored as a string in the database.
const Map<String, IconData> kGroupIcons = <String, IconData>{
  'group': Icons.groups_rounded,
  'book': Icons.menu_book_rounded,
  'brain': Icons.psychology_rounded,
  'heart': Icons.favorite_rounded,
  'science': Icons.science_rounded,
  'star': Icons.star_rounded,
  'flag': Icons.flag_rounded,
  'bolt': Icons.bolt_rounded,
};

/// The colour for a group, falling back to the brand teal.
Color groupColor(StudyGroup group) =>
    Color(group.color ?? kGroupColorValues.first);

/// The icon for a group, falling back to a generic group glyph.
IconData groupIcon(StudyGroup group) {
  final String? key = group.icon;
  if (key != null && kGroupIcons.containsKey(key)) return kGroupIcons[key]!;
  return kGroupIcons['group']!;
}
