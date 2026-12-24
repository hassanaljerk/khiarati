import 'package:flutter/widgets.dart';
import 'package:flutter_animate/flutter_animate.dart';

import 'motion_tokens.dart';

/// Fade + slight slide entrance for list/section items using flutter_animate.
///
/// The stagger applies only to the first six items (index 0..5). Reduced
/// motion returns the child immediately with no animation.
class StaggeredEntrance extends StatelessWidget {
  const StaggeredEntrance({
    super.key,
    required this.child,
    this.index = 0,
    this.axis = Axis.vertical,
  });

  final Widget child;
  final int index;
  final Axis axis;

  @override
  Widget build(BuildContext context) {
    if (!motionEnabled(context) || index < 0 || index >= 6) return child;
    final Duration delay = MotionDurations.staggerStep * index;
    final Animate animate = child.animate().fadeIn(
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
