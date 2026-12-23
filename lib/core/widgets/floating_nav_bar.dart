import 'package:flutter/material.dart';

import '../../ui/motion/motion_tokens.dart';
import '../theme/app_palette.dart';

/// The capsule-shaped bottom bar from the approved design: the selected tab
/// expands to show its icon and label, while the other tabs show only icons.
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
    final AppPalette palette = AppPalette.of(context);
    return SafeArea(
      minimum: const EdgeInsets.all(16),
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          children: <Widget>[
            for (int i = 0; i < items.length; i++)
              Expanded(
                flex: i == selectedIndex ? 2 : 1,
                child: _item(context, palette, i),
              ),
          ],
        ),
      ),
    );
  }

  Widget _item(BuildContext context, AppPalette palette, int i) {
    final bool active = i == selectedIndex;
    final Color background = active ? palette.primary : palette.surface;
    final Color foreground = active ? palette.onPrimary : palette.sub;
    return Semantics(
      button: true,
      selected: active,
      label: items[i].$2,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onSelected(i),
        child: AnimatedContainer(
          duration:
              motionEnabled(context) ? MotionDurations.medium : Duration.zero,
          height: 48,
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(items[i].$1, size: 20, color: foreground),
              if (active) ...<Widget>[
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    items[i].$2,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: foreground,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
