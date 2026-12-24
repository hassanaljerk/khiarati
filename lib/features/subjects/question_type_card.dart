import 'package:flutter/material.dart';

import '../../core/widgets/app_card.dart';
import '../../l10n/app_localizations.dart';

/// Prominent, visually distinct question-type tile for a material workspace.
class QuestionTypeCard extends StatelessWidget {
  const QuestionTypeCard({
    super.key,
    required this.materialId,
    required this.icon,
    required this.color,
    required this.heroTag,
    required this.label,
    required this.description,
    required this.bankCount,
    required this.questionCount,
    required this.onTap,
  });

  final int materialId;
  final IconData icon;
  final Color color;
  final String heroTag;
  final String label;
  final String description;
  final int bankCount;
  final int questionCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool empty = bankCount == 0;
    return AppCard(
      color: color,
      borderRadius: 22,
      padding: const EdgeInsets.all(15),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Hero(
                tag: heroTag,
                child: Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(icon, color: Colors.white, size: 22),
                ),
              ),
              const Spacer(),
              if (!empty)
                Text(
                  l10n.v2KindBankCount(bankCount),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w700,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            description,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 12,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            empty
                ? l10n.v2CreateFirstBank
                : l10n.v2TypeBankSummary(bankCount, questionCount),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}
