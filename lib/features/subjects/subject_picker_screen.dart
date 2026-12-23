import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/empty_state.dart';
import '../../domain/entities/bank_overview.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';

/// The chosen scope for a study tool. [bankId] is null for All Subjects.
class SubjectChoice {
  const SubjectChoice({required this.bankId, required this.title});

  final int? bankId;
  final String title;

  bool get isAll => bankId == null;
}

/// Subject-selection screen used before entering a feature that needs subject
/// context. All Subjects is an additional choice inside this same screen, not a
/// separate navigation system or a database merge.
class SubjectPickerScreen extends ConsumerWidget {
  const SubjectPickerScreen({super.key, required this.featureTitle});

  final String featureTitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AsyncValue<List<BankOverview>> banks =
        ref.watch(banksControllerProvider);
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              l10n.subjectPickerTitle,
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            Text(
              featureTitle,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
          ],
        ),
      ),
      body: banks.when(
        loading: () => const AppSkeletonList(),
        error: (Object error, StackTrace stack) => EmptyState(
          icon: LucideIcons.circleAlert,
          title: l10n.commonError,
          body: l10n.errorUnexpected,
          action: FilledButton(
            onPressed: () => ref.invalidate(banksControllerProvider),
            child: Text(l10n.commonRetry),
          ),
        ),
        data: (List<BankOverview> all) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(
              AppTheme.pagePadding,
              12,
              AppTheme.pagePadding,
              32,
            ),
            children: <Widget>[
              _ChoiceCard(
                icon: LucideIcons.layers,
                title: l10n.subjectPickerAll,
                subtitle: l10n.subjectPickerAllDesc,
                onTap: () => Navigator.of(context).pop(
                  SubjectChoice(bankId: null, title: l10n.subjectPickerAll),
                ),
              ),
              for (final BankOverview bank in all)
                _ChoiceCard(
                  icon: LucideIcons.library,
                  title: bank.title,
                  subtitle:
                      '${l10n.subjectChaptersLectures(bank.chapterCount, bank.lectureCount)} · ${l10n.banksQuestionCount(bank.totalQuestions)}',
                  onTap: () => Navigator.of(context).pop(
                    SubjectChoice(bankId: bank.bankId, title: bank.title),
                  ),
                ),
              if (all.isEmpty) ...<Widget>[
                const SizedBox(height: 20),
                Text(
                  l10n.banksEmptyBody,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _ChoiceCard extends StatelessWidget {
  const _ChoiceCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 14, 14),
            child: Row(
              children: <Widget>[
                Icon(icon, size: 22, color: scheme.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Directionality.of(context) == TextDirection.rtl
                      ? LucideIcons.chevronLeft
                      : LucideIcons.chevronRight,
                  size: 20,
                  color: scheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Opens the subject picker and returns the chosen scope, or null if cancelled.
Future<SubjectChoice?> showSubjectPicker(
  BuildContext context, {
  required String featureTitle,
}) {
  return Navigator.of(context).push<SubjectChoice>(
    MaterialPageRoute<SubjectChoice>(
      builder: (_) => SubjectPickerScreen(featureTitle: featureTitle),
    ),
  );
}
