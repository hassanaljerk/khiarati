import 'package:flutter/widgets.dart';

import 'motion_tokens.dart';

/// Fade + slight slide entrance for list/section items.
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
  late final bool _animate;
  late final Duration _delay;
  late final Duration _total;

  @override
  void initState() {
    super.initState();
    _animate = widget.index >= 0 && widget.index < _maxStaggerItems;
    _delay = MotionDurations.staggerStep * (widget.index.clamp(0, 5));
    _total = MotionDurations.slow + _delay;
    if (_animate) {
      _controller = AnimationController(vsync: this, duration: _total)
        ..forward();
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
    final double delayMs = _delay.inMilliseconds.toDouble();
    final double activeMs =
        (_total.inMilliseconds - _delay.inMilliseconds).toDouble();
    return AnimatedBuilder(
      animation: controller,
      child: widget.child,
      builder: (BuildContext context, Widget? child) {
        final double elapsed = controller.value * _total.inMilliseconds;
        final double progress =
            ((elapsed - delayMs) / activeMs).clamp(0.0, 1.0);
        final double eased = MotionCurves.entry.transform(progress);
        final Offset offset = widget.axis == Axis.horizontal
            ? Offset((1 - eased) * 10, 0)
            : Offset(0, (1 - eased) * 10);
        return Opacity(
          opacity: eased,
          child: Transform.translate(offset: offset, child: child),
        );
      },
    );
  }
}
