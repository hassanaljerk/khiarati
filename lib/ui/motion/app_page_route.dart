import 'package:flutter/widgets.dart';

import 'motion_tokens.dart';

/// Shared page transition: gentle fade + slight forward slide using the
/// approved motion tokens. Reduced motion pops straight to the destination.
class AppPageRoute<T> extends PageRouteBuilder<T> {
  // Explicit super parameters keep the PageRouteBuilder defaults intact.
  // ignore: use_super_parameters
  AppPageRoute({
    required WidgetBuilder builder,
    RouteSettings? settings,
    bool fullscreenDialog = false,
  }) : super(
          settings: settings,
          fullscreenDialog: fullscreenDialog,
          transitionDuration: MotionDurations.slow,
          reverseTransitionDuration: MotionDurations.medium,
          pageBuilder: (
            BuildContext context,
            Animation<double> animation,
            Animation<double> secondaryAnimation,
          ) =>
              builder(context),
          transitionsBuilder: (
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
          },
        );
}
