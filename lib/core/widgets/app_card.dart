import 'package:flutter/material.dart';

import '../../ui/motion/motion_tokens.dart';
import '../theme/app_palette.dart';

/// A flat, borderless, rounded surface with a subtle press scale, matching
/// the approved card in `docs/design/khiarati_all.dart.txt`.
class AppCard extends StatefulWidget {
  const AppCard({
    super.key,
    required this.child,
    this.onTap,
    this.color,
    this.padding = const EdgeInsets.all(16),
    this.borderRadius = 20,
  });

  final Widget child;
  final VoidCallback? onTap;
  final Color? color;
  final EdgeInsetsGeometry padding;
  final double borderRadius;

  @override
  State<AppCard> createState() => _AppCardState();
}

class _AppCardState extends State<AppCard> {
  bool _down = false;

  void _setDown(bool value) {
    if (_down == value) return;
    setState(() => _down = value);
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final bool enabled = widget.onTap != null;
    final bool animate = motionEnabled(context);
    return Semantics(
      button: enabled,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onTapDown: enabled ? (_) => _setDown(true) : null,
        onTapUp: enabled ? (_) => _setDown(false) : null,
        onTapCancel: enabled ? () => _setDown(false) : null,
        child: AnimatedScale(
          scale: _down ? 0.97 : 1,
          duration: animate ? MotionDurations.fast : Duration.zero,
          curve: MotionCurves.entry,
          child: AnimatedContainer(
            duration: animate ? MotionDurations.medium : Duration.zero,
            padding: widget.padding,
            decoration: BoxDecoration(
              color: widget.color ?? palette.surface,
              borderRadius: BorderRadius.circular(widget.borderRadius),
            ),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}
