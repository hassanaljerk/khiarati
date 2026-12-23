import 'package:flutter/material.dart';

import 'motion_tokens.dart';

/// Shared route transition builder installed in [AppTheme]: gentle fade with a
/// small horizontal slide, and an instant swap when reduced motion is enabled.
class AppPageTransitions extends PageTransitionsBuilder {
  const AppPageTransitions();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (!motionEnabled(context)) return child;
    final Animation<double> curved = CurvedAnimation(
      parent: animation,
      curve: MotionCurves.entry,
      reverseCurve: MotionCurves.move,
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0.03, 0),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    );
  }
}
