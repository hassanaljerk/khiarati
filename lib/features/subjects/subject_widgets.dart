import 'package:flutter/material.dart';

import '../../core/widgets/app_tile.dart';
import '../../domain/entities/bank_overview.dart';
import '../../l10n/app_localizations.dart';
import 'subject_style.dart';

/// Shared v2 bank tile: coloured by mastery, shows incomplete progress or the
/// mastery/untested state from the real database counters.
class SubjectBankTile extends StatelessWidget {
  const SubjectBankTile({
    super.key,
    required this.bank,
    required this.onTap,
  });

  final BankOverview bank;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final SubjectKind kind = SubjectKind.fromBank(bank);
    final SubjectKindInfo info = subjectKindInfo(kind);
    final double? mastery = bank.attemptedQuestions == 0 ? null : bank.progress;
    final String line;
    if (bank.isIncomplete) {
      line = l10n.v2BankIncomplete(bank.totalQuestions, bank.targetCount);
    } else if (mastery == null) {
      line = l10n.v2BankUntested(bank.totalQuestions);
    } else {
      line = l10n.v2BankMastery((mastery * 100).round());
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppTile(
        icon: info.icon,
        title: bank.title,
        info: line,
        color: masteryColor(mastery),
        onTap: onTap,
      ),
    );
  }
}
