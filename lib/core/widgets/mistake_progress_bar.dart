import 'package:flutter/material.dart';

import '../theme/app_palette.dart';

/// Visual-only green/red bar for the Mistakes Notebook.
///
/// Green fills the resolved/completed share and red fills the remaining active
/// unreviewed share. No numerical study-progress percentage is drawn inside
/// the bar; the separate mistake percentage is rendered by the caller.
class MistakeProgressBar extends StatelessWidget {
  const MistakeProgressBar({
    super.key,
    required this.completedFraction,
    this.height = 8,
  });

  final double completedFraction;
  final double height;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final double fraction = completedFraction.clamp(0.0, 1.0).toDouble();
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final double width =
                constraints.maxWidth.isFinite ? constraints.maxWidth : 0;
            final double completedWidth = width * fraction;
            return Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (completedWidth > 0)
                  SizedBox(
                    width: completedWidth,
                    height: height,
                    child: ColoredBox(color: palette.success),
                  ),
                Expanded(
                  child: ColoredBox(
                    key: const ValueKey<String>('mistake-bar-remaining'),
                    color: palette.danger,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
