import 'package:flutter/animation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_animate/flutter_animate.dart';

import 'motion_tokens.dart';

/// Fade + slight upward entrance for list/section items.
///
/// The stagger applies only to the first six items (index 0..5) and starts
/// once when the widget is first mounted; scrolling later never replays it.
/// Reduced motion returns the child immediately with no animation.
class StaggeredEntrance extends StatefulWidget {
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
  State<StaggeredEntrance> createState() => _StaggeredEntranceState();
}

class _StaggeredEntranceState extends State<StaggeredEntrance>
    with SingleTickerProviderStateMixin {
  static const int _maxStaggerItems = 6;

  AnimationController? _controller;
  late bool _animate;

  @override
  void initState() {
    super.initState();
    _animate = widget.index >= 0 && widget.index < _maxStaggerItems;
    if (_animate) {
      final Duration delay = MotionDurations.staggerStep * widget.index;
      _controller = AnimationController(
        vsync: this,
        duration: MotionDurations.slow + delay,
      )..forward();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AnimationController? controller = _controller;
    if (!_animate || controller == null || !motionEnabled(context)) {
      return widget.child;
    }
    final Duration delay = MotionDurations.staggerStep * widget.index;
    final Animate animate = widget.child.animate(
      controller: controller,
      autoPlay: false,
    );
    if (widget.axis == Axis.horizontal) {
      return animate
          .fadeIn(
            duration: MotionDurations.slow,
            delay: delay,
            curve: MotionCurves.entry,
          )
          .slideX(
            begin: 0.04,
            end: 0,
            duration: MotionDurations.slow,
            delay: delay,
            curve: MotionCurves.entry,
          );
    }
    return animate
        .fadeIn(
          duration: MotionDurations.slow,
          delay: delay,
          curve: MotionCurves.entry,
        )
        .slideY(
          begin: 0.04,
          end: 0,
          duration: MotionDurations.slow,
          delay: delay,
          curve: MotionCurves.entry,
        );
  }
}
