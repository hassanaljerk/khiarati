import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:lottie/lottie.dart';
import 'package:rive/rive.dart';

import '../theme/app_palette.dart';

enum AppMotionKind { rocket, success }

/// Small bundled Rive/Lottie motion accents used on completion and result
/// screens. Assets are bundled locally so the app stays fully offline.
class AppMotionArt extends StatelessWidget {
  const AppMotionArt({
    super.key,
    this.kind = AppMotionKind.success,
    this.size = 96,
  });

  final AppMotionKind kind;
  final double size;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final Widget fallback = Icon(
      kind == AppMotionKind.rocket
          ? Icons.rocket_launch_rounded
          : Icons.check_circle_rounded,
      size: size * 0.62,
      color: palette.primary,
    );
    final bool isTest =
        !kIsWeb && Platform.environment['FLUTTER_TEST'] == 'true';
    if (kind == AppMotionKind.rocket) {
      if (isTest) {
        return SizedBox(
          width: size,
          height: size,
          child: Center(child: fallback),
        );
      }
      return SizedBox(
        width: size,
        height: size,
        child: RiveAnimation.asset(
          'assets/animations/rocket.riv',
          fit: BoxFit.contain,
          placeHolder: Center(child: fallback),
        ),
      );
    }
    final Widget lottie = Lottie.asset(
      'assets/animations/success.json',
      width: size,
      height: size,
      fit: BoxFit.contain,
      repeat: false,
      errorBuilder: (BuildContext context, Object error, StackTrace? stack) =>
          Center(child: fallback),
    );
    if (isTest) return lottie;
    return lottie.animate().fadeIn(duration: 400.ms).scale(
          begin: const Offset(0.9, 0.9),
          end: const Offset(1, 1),
          duration: 400.ms,
        );
  }
}
