import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../l10n/app_localizations.dart';
import '../theme/app_palette.dart';
import 'app_card.dart';
import 'bidi_text.dart';

/// The reusable educational explanation container in the approved design.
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
    final AppPalette palette = AppPalette.of(context);
    return Padding(
      padding: margin,
      child: AppCard(
        color: palette.tint(palette.primary),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(
                  LucideIcons.lightbulb,
                  size: 20,
                  color: palette.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.quizExplanation,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: palette.primary,
                      fontSize: 14,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            BidiText(
              text,
              style: TextStyle(
                height: 1.55,
                color: palette.text,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
