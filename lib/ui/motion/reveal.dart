import 'package:flutter/widgets.dart';

import 'motion_tokens.dart';
import 'press_scale.dart';

/// General-purpose entrance wrapper used across screens.
///
/// [order] delays the entrance by 40ms per step for the first six items only;
/// the animation plays once when the widget is mounted (never replayed on
/// scroll). [press] adds subtle press-down scale feedback. Reduced motion
/// renders the child immediately without any animation or scale effect.
class Reveal extends StatefulWidget {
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
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  static const int _maxStaggerItems = 6;

  AnimationController? _controller;
  late final bool _animate;
  late final Duration _delay;
  late final Duration _total;

  @override
  void initState() {
    super.initState();
    _animate = widget.order >= 0 && widget.order < _maxStaggerItems;
    _delay = MotionDurations.staggerStep * widget.order.clamp(0, 5);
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
    final Widget wrapped =
        widget.press ? PressScale(child: widget.child) : widget.child;
    final AnimationController? controller = _controller;
    if (!_animate || controller == null || !motionEnabled(context)) {
      return wrapped;
    }
    final double delayMs = _delay.inMilliseconds.toDouble();
    final double activeMs =
        (_total.inMilliseconds - _delay.inMilliseconds).toDouble();
    return AnimatedBuilder(
      animation: controller,
      child: wrapped,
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
