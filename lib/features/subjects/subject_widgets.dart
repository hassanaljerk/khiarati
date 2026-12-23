import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/utils/formatters.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/progress_bar.dart';
import '../../domain/entities/bank_overview.dart';
import '../../l10n/app_localizations.dart';
import 'subject_style.dart';

/// Rich bank container: mastery-based colour, question count, last update,
/// mastery/accuracy state and a progress bar paired with the percentage.
class SubjectBankTile extends StatelessWidget {
  const SubjectBankTile({
    super.key,
    required this.bank,
    required this.onTap,
    this.onRename,
    this.onDelete,
  });

  final BankOverview bank;
  final VoidCallback onTap;
  final VoidCallback? onRename;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final SubjectKind kind = SubjectKind.fromBank(bank);
    final SubjectKindInfo info = subjectKindInfo(kind);
    final double? mastery = bank.attemptedQuestions == 0 ? null : bank.progress;
    final Color color =
        bank.isIncomplete ? const Color(0xFFB45309) : masteryColor(mastery);
    final String stateLine;
    double? barValue;
    String? percent;
    if (bank.isIncomplete) {
      stateLine = l10n.v2BankIncomplete(
        bank.totalQuestions,
        bank.targetCount,
      );
      barValue = bank.targetCount == 0
          ? 0
          : (bank.totalQuestions / bank.targetCount).clamp(0.0, 1.0).toDouble();
      percent = formatPercent(context, barValue);
    } else if (mastery == null) {
      stateLine = l10n.v2BankUntested(bank.totalQuestions);
    } else {
      stateLine = l10n.v2BankMastery((mastery * 100).round());
      barValue = mastery;
      percent = formatPercent(context, mastery);
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        color: color,
        borderRadius: 22,
        padding: const EdgeInsets.all(16),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(info.icon, color: Colors.white, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        bank.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${l10n.banksQuestionCount(bank.totalQuestions)} · '
                        '${formatRelativeTime(context, l10n, bank.updatedAt)}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                if (onRename != null || onDelete != null)
                  PopupMenuButton<String>(
                    tooltip: l10n.materialMenu,
                    padding: EdgeInsets.zero,
                    icon: const Icon(
                      LucideIcons.moreVertical,
                      color: Colors.white,
                      size: 20,
                    ),
                    onSelected: (String value) {
                      if (value == 'rename') onRename?.call();
                      if (value == 'delete') onDelete?.call();
                    },
                    itemBuilder: (BuildContext context) =>
                        <PopupMenuEntry<String>>[
                      if (onRename != null)
                        PopupMenuItem<String>(
                          value: 'rename',
                          child: Text(l10n.banksRename),
                        ),
                      if (onDelete != null)
                        PopupMenuItem<String>(
                          value: 'delete',
                          child: Text(
                            l10n.commonDelete,
                            style: const TextStyle(color: Color(0xFFB91C1C)),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    stateLine,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      height: 1.4,
                    ),
                  ),
                ),
                if (percent != null)
                  Text(
                    percent,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
              ],
            ),
            if (barValue != null) ...<Widget>[
              const SizedBox(height: 6),
              AppProgressBar(
                value: barValue,
                height: 6,
                color: Colors.white,
                backgroundColor: Colors.white24,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
