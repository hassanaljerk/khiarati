import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// The capsule-shaped bottom bar that floats above the page.
class FloatingNavBar extends StatelessWidget {
  const FloatingNavBar({
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    super.key,
  });

  final List<(IconData, String)> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return SafeArea(
      minimum: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: ShapeDecoration(
          color: scheme.surface,
          shape: const StadiumBorder(),
          shadows: AppTheme.floatingShadow,
        ),
        child: Row(
          children: <Widget>[
            for (int i = 0; i < items.length; i++)
              Expanded(child: _item(scheme, i)),
          ],
        ),
      ),
    );
  }

  Widget _item(ColorScheme scheme, int i) {
    final bool active = i == selectedIndex;
    final Color color = active ? scheme.surface : scheme.onSurface;
    return Semantics(
      button: true,
      selected: active,
      child: Material(
        color: active ? scheme.onSurface : Colors.transparent,
        shape: const StadiumBorder(),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: () => onSelected(i),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(items[i].$1, size: 22, color: color),
                const SizedBox(height: 2),
                Text(
                  items[i].$2,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: color),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
