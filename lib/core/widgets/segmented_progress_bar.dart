import 'package:flutter/material.dart';

import '../../domain/entities/progress_breakdown.dart';
import '../../l10n/app_localizations.dart';
import '../utils/formatters.dart';

/// One continuous horizontal progress bar split into two adjacent coloured
/// segments:
///
/// * dark brand segment — completed mastery (`mastered / total`);
/// * light brand segment — initial mastery (`initial / total`);
/// * unfilled background — the remaining questions.
///
/// The segment widths are the real question distribution. The overall
/// percentage is a separate arithmetic average shown above the bar by
/// [LearningProgressSummary]; it never determines the filled width.
class SegmentedProgressBar extends StatelessWidget {
  const SegmentedProgressBar({
    super.key,
    required this.breakdown,
    this.height = 10,
    this.animate = true,
    this.completedColorOverride,
    this.initialColorOverride,
    this.trackColorOverride,
  });

  final ProgressBreakdown breakdown;
  final double height;
  final bool animate;
  final Color? completedColorOverride;
  final Color? initialColorOverride;
  final Color? trackColorOverride;

  static const Key trackKey = ValueKey<String>('segmented-progress-track');
  static const Key completedKey =
      ValueKey<String>('segmented-progress-completed');
  static const Key initialKey = ValueKey<String>('segmented-progress-initial');

  /// Darker shade of the existing brand colour (completed mastery).
  static Color completedColor(ColorScheme scheme) => scheme.primary;

  /// Lighter shade of the same brand colour (initial mastery).
  static Color initialColor(ColorScheme scheme) =>
      Color.lerp(scheme.primary, Colors.white, 0.45) ?? scheme.primary;

  /// Unfilled track for the remaining questions.
  static Color trackColor(ColorScheme scheme) =>
      scheme.primaryContainer.withValues(alpha: 0.35);

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Color completed = completedColorOverride ?? completedColor(scheme);
    final Color initial = initialColorOverride ?? initialColor(scheme);
    final Color track = trackColorOverride ?? trackColor(scheme);

    Widget bar(double factor) {
      return LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double width =
              constraints.maxWidth.isFinite ? constraints.maxWidth : 0;
          final double completedWidth =
              width * breakdown.completedMasteryFraction * factor;
          final double initialWidth =
              width * breakdown.initialMasteryFraction * factor;
          return SizedBox(
            key: trackKey,
            height: height,
            width: double.infinity,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(height),
              child: ColoredBox(
                color: track,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    SizedBox(
                      key: completedKey,
                      width: completedWidth,
                      height: height,
                      child: ColoredBox(color: completed),
                    ),
                    SizedBox(
                      key: initialKey,
                      width: initialWidth,
                      height: height,
                      child: ColoredBox(color: initial),
                    ),
                    const Expanded(child: SizedBox.expand()),
                  ],
                ),
              ),
            ),
          );
        },
      );
    }

    if (!animate) return bar(1);

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 480),
      curve: Curves.easeOutCubic,
      builder: (BuildContext context, double value, Widget? child) =>
          bar(value),
    );
  }
}

/// The complete learning-progress presentation: the overall percentage
/// (arithmetic average of the two individual percentages) prominently above
/// the segmented bar, and a compact legend with both individual percentages
/// below it.
class LearningProgressSummary extends StatelessWidget {
  const LearningProgressSummary({
    super.key,
    required this.breakdown,
    this.title,
    this.height = 10,
    this.showLegend = true,
  });

  final ProgressBreakdown breakdown;
  final String? title;
  final double height;
  final bool showLegend;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final TextStyle? overallStyle = (title == null
            ? theme.textTheme.titleLarge
            : theme.textTheme.headlineSmall)
        ?.copyWith(
      fontWeight: FontWeight.w800,
      color: scheme.primary,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            if (title != null)
              Expanded(
                child: Text(
                  title!,
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              )
            else
              const Spacer(),
            if (title != null) const SizedBox(width: 12),
            Text(
              formatPercent(context, breakdown.overallFraction),
              key: const ValueKey<String>('progress-overall-percent'),
              style: overallStyle,
            ),
          ],
        ),
        const SizedBox(height: 10),
        SegmentedProgressBar(breakdown: breakdown, height: height),
        if (showLegend) ...<Widget>[
          const SizedBox(height: 10),
          Wrap(
            spacing: 16,
            runSpacing: 6,
            children: <Widget>[
              _LegendItem(
                key: const ValueKey<String>('progress-completed-legend'),
                color: SegmentedProgressBar.completedColor(scheme),
                label: l10n.progressCompletedMastery,
                value: formatPercent(
                  context,
                  breakdown.completedMasteryFraction,
                ),
              ),
              _LegendItem(
                key: const ValueKey<String>('progress-initial-legend'),
                color: SegmentedProgressBar.initialColor(scheme),
                label: l10n.progressInitialMastery,
                value: formatPercent(context, breakdown.initialMasteryFraction),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({
    super.key,
    required this.color,
    required this.label,
    required this.value,
  });

  final Color color;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextStyle? style = Theme.of(context).textTheme.labelSmall?.copyWith(
          color: scheme.onSurfaceVariant,
          fontWeight: FontWeight.w600,
        );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text('$label $value', style: style),
      ],
    );
  }
}
