import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../domain/entities/statistics.dart';
import '../../features/subjects/subject_style.dart';
import '../../l10n/app_localizations.dart';
import '../theme/app_palette.dart';
import '../utils/formatters.dart';
import 'app_card.dart';
import 'progress_bar.dart';

/// Weak-topic indicator shown inside materials and banks (not Statistics) with
/// a gradual mastery-based colour and explicit percentage + progress bar.
class WeakTopicCard extends StatelessWidget {
  const WeakTopicCard({
    super.key,
    required this.topic,
    this.onPractice,
  });

  final WeakTopic topic;
  final VoidCallback? onPractice;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    final Color color = masteryColor(topic.accuracy);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        onTap: onPractice,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(LucideIcons.triangleAlert, size: 20, color: color),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        topic.topic,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: palette.text,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          height: 1.4,
                        ),
                      ),
                      Text(
                        '${topic.bankTitle} · ${l10n.progressWeakTopicMeta(topic.incorrectAttempts)}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: palette.sub,
                          fontSize: 12,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  formatPercent(context, topic.accuracy),
                  style: TextStyle(
                    color: color,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            AppProgressBar(value: topic.accuracy, height: 6, color: color),
            if (onPractice != null) ...<Widget>[
              const SizedBox(height: 4),
              Text(
                l10n.v2PracticeWeakTopic,
                style: TextStyle(
                  color: palette.primary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
