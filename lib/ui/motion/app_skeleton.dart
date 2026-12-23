import 'package:flutter/material.dart';

import 'motion_tokens.dart';

/// A lightweight pulsing placeholder used while real data loads. It never
/// displays fake content and becomes completely static for reduced motion.
class AppSkeleton extends StatefulWidget {
  const AppSkeleton({
    super.key,
    this.width,
    this.height = 16,
    this.radius = motionSkeletonRadius,
  });

  final double? width;
  final double height;
  final double radius;

  @override
  State<AppSkeleton> createState() => _AppSkeletonState();
}

class _AppSkeletonState extends State<AppSkeleton>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bool enabled = motionEnabled(context);
    if (enabled && _controller == null) {
      _controller = AnimationController(
        vsync: this,
        duration: MotionDurations.slow + MotionDurations.slow,
      )..repeat(reverse: true);
    } else if (!enabled && _controller != null) {
      _controller!.dispose();
      _controller = null;
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Color base =
        Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.10);
    final Widget box = Container(
      width: widget.width,
      height: widget.height,
      decoration: BoxDecoration(
        color: base,
        borderRadius: BorderRadius.circular(widget.radius),
      ),
    );
    final AnimationController? controller = _controller;
    if (controller == null) return box;
    return AnimatedBuilder(
      animation: controller,
      child: box,
      builder: (BuildContext context, Widget? child) {
        final double t = MotionCurves.move.transform(controller.value);
        return Opacity(opacity: 0.45 + (t * 0.40), child: child);
      },
    );
  }
}

/// A small stack of skeleton rows for loading lists on Home/Materials.
class AppSkeletonList extends StatelessWidget {
  const AppSkeletonList({super.key, this.rows = 4});

  final int rows;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: <Widget>[
        for (int i = 0; i < rows; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: AppSkeleton(height: i == 0 ? 120 : 84, radius: 20),
          ),
      ],
    );
  }
}
