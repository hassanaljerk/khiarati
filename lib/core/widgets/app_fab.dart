import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../ui/motion/motion_tokens.dart';
import '../theme/app_palette.dart';

/// Compact floating action button consistent with Khiarati's custom design
/// system: a circular primary surface with press feedback and an accessible
/// label. Respects reduced-motion settings.
class AppFab extends StatefulWidget {
  const AppFab({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon = LucideIcons.plus,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData icon;

  @override
  State<AppFab> createState() => _AppFabState();
}

class _AppFabState extends State<AppFab> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final bool enabled = widget.onPressed != null;
    final bool animate = motionEnabled(context);
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      child: Tooltip(
        message: widget.label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onPressed,
          onTapDown: enabled ? (_) => setState(() => _down = true) : null,
          onTapUp: enabled ? (_) => setState(() => _down = false) : null,
          onTapCancel: enabled ? () => setState(() => _down = false) : null,
          child: AnimatedScale(
            scale: _down ? 0.94 : 1,
            duration: animate ? MotionDurations.fast : Duration.zero,
            curve: MotionCurves.entry,
            child: Container(
              width: 56,
              height: 56,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: enabled ? palette.primary : palette.soft,
                shape: BoxShape.circle,
              ),
              child: Icon(
                widget.icon,
                color: enabled ? palette.onPrimary : palette.sub,
                size: 26,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
