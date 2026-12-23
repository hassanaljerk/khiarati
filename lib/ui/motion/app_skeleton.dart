import 'package:flutter/animation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_animate/flutter_animate.dart';

import 'motion_tokens.dart';

/// A lightweight pulsing placeholder used while real data loads. It never
/// displays fake content and becomes completely static for reduced motion.
class AppSkeleton extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final Color base = Theme.of(context).colorScheme.onSurface.withValues(
          alpha: 0.10,
        );
    final Widget box = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: base,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
    if (!motionEnabled(context)) return box;
    return box.animate(onPlay: (AnimationController controller) {
      controller.repeat(reverse: true);
    }).fadeIn(
      begin: 0.45,
      end: 0.85,
      duration: MotionDurations.slow + MotionDurations.slow,
      curve: MotionCurves.move,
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
