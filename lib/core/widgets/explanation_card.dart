import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import 'bidi_text.dart';

/// The reusable educational explanation container.
///
/// Used everywhere an explanation appears (answering a question, browsing
/// questions, the session review and the import preview): a titled, softly
/// tinted, rounded container with a lightbulb icon, comfortable padding and
/// content-aware RTL/LTR alignment.
class ExplanationCard extends StatelessWidget {
  const ExplanationCard({
    super.key,
    required this.text,
    this.margin = const EdgeInsets.symmetric(vertical: 8),
  });

  final String text;
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final Color surface = Color.alphaBlend(
      scheme.primary.withValues(
        alpha: scheme.brightness == Brightness.dark ? 0.16 : 0.07,
      ),
      scheme.surfaceContainerLow,
    );

    return Container(
      margin: margin,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: scheme.primary.withValues(alpha: 0.22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                Icons.lightbulb_outline_rounded,
                size: 20,
                color: scheme.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.quizExplanation,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: scheme.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          BidiText(
            text,
            style: theme.textTheme.bodyMedium?.copyWith(
              height: 1.55,
              color: scheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}
