import 'package:flutter/material.dart';

import '../theme/app_palette.dart';

/// The dark square-cornered question/prompt box from the approved design.
class AppPromptBox extends StatelessWidget {
  const AppPromptBox({
    super.key,
    required this.text,
    this.minHeight = 160,
    this.margin = const EdgeInsets.symmetric(vertical: 16),
    this.textStyle,
  });

  final String text;
  final double minHeight;
  final EdgeInsetsGeometry margin;
  final TextStyle? textStyle;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return Container(
      constraints: BoxConstraints(minHeight: minHeight),
      alignment: Alignment.center,
      margin: margin,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: palette.qBox,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: textStyle ??
            const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w600,
              height: 1.5,
            ),
      ),
    );
  }
}
