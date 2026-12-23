import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../utils/formatters.dart';

/// Circular percentage indicator from the approved design: a rounded ring with
/// the percentage centered inside. Pairing the number with a ring keeps every
/// percentage accompanied by a visual progress indicator.
class ProgressRing extends StatelessWidget {
  const ProgressRing({
    super.key,
    required this.value,
    required this.color,
    this.size = 56,
    this.textColor,
    this.fontSize = 13,
  });

  final double value;
  final Color color;
  final double size;
  final Color? textColor;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final double clamped = value.clamp(0.0, 1.0);
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _RingPainter(value: clamped, color: color),
        child: Center(
          child: Text(
            formatPercent(context, clamped),
            style: TextStyle(
              color: textColor ?? color,
              fontSize: fontSize,
              fontWeight: FontWeight.w700,
              height: 1.2,
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({required this.value, required this.color});

  final double value;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..color = color.withValues(alpha: 0.25);
    final Rect rect = (Offset.zero & size).deflate(3);
    canvas.drawArc(rect, 0, math.pi * 2, false, paint);
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * value,
      false,
      paint..color = color,
    );
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) =>
      oldDelegate.value != value || oldDelegate.color != color;
}
