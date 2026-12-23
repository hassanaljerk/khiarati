import 'package:flutter/widgets.dart';

/// Shared motion durations for the whole application.
class MotionDurations {
  const MotionDurations._();

  /// Micro feedback such as press scale and answer selection.
  static const Duration fast = Duration(milliseconds: 120);

  /// Standard movement and state change.
  static const Duration medium = Duration(milliseconds: 220);

  /// Page transitions and larger entrances.
  static const Duration slow = Duration(milliseconds: 360);

  /// Stagger step per item (first six items only).
  static const Duration staggerStep = Duration(milliseconds: 40);
}

/// Shared motion curves: easeOutCubic for entry, easeInOutCubic for movement.
class MotionCurves {
  const MotionCurves._();

  static const Curve entry = Curves.easeOutCubic;
  static const Curve move = Curves.easeInOutCubic;
}

/// The single reduced-motion check used by every motion widget.
bool motionEnabled(BuildContext context) {
  return !MediaQuery.disableAnimationsOf(context);
}

/// Shared border radius for skeleton placeholders (matches the design system).
const double motionSkeletonRadius = 20;
