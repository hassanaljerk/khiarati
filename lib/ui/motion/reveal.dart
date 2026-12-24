import 'package:flutter/widgets.dart';
import 'package:flutter_animate/flutter_animate.dart';

import 'motion_tokens.dart';
import 'press_scale.dart';

/// General-purpose entrance wrapper used across screens.
///
/// [order] delays the entrance by 40ms per step for the first six items only;
/// reduced motion renders the child immediately without animation.
class Reveal extends StatelessWidget {
  const Reveal({
    super.key,
    required this.child,
    this.order = 0,
    this.press = false,
    this.axis = Axis.vertical,
  });

  final Widget child;
  final int order;
  final bool press;
  final Axis axis;

  @override
  Widget build(BuildContext context) {
    final Widget wrapped = press ? PressScale(child: child) : child;
    if (!motionEnabled(context) || order < 0 || order >= 6) return wrapped;
    final Duration delay = MotionDurations.staggerStep * order;
    final Animate animate = wrapped.animate().fadeIn(
          duration: MotionDurations.slow,
          delay: delay,
          curve: MotionCurves.entry,
        );
    if (axis == Axis.horizontal) {
      return animate.slideX(
        begin: 0.04,
        end: 0,
        duration: MotionDurations.slow,
        delay: delay,
        curve: MotionCurves.entry,
      );
    }
    return animate.slideY(
      begin: 0.04,
      end: 0,
      duration: MotionDurations.slow,
      delay: delay,
      curve: MotionCurves.entry,
    );
  }
}
