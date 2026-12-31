import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_page.dart';
import '../../core/widgets/app_section.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/mistake_progress_bar.dart';
import '../../domain/entities/bank_overview.dart';
import '../../domain/services/mistake_status.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';
import 'error_notebook_screen.dart';

/// Subject-first entry for the active Mistakes Notebook.
///
/// Only subjects with at least one bank containing an active unreviewed
/// mistake are listed. Resolving all mistakes in a bank (or all banks in a
/// subject) removes it automatically because the underlying data is watched.
class MistakesNotebookScreen extends ConsumerWidget {
  const MistakesNotebookScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    final AsyncValue<List<BankOverview>> banks =
        ref.watch(banksControllerProvider);

    return AppPage(
      onRefresh: () async {
        ref.invalidate(banksControllerProvider);
        try {
          await ref.read(banksControllerProvider.future);
        } catch (_) {
          // Rendered by the error branch.
        }
      },
      children: <Widget>[
        AppHeader(title: l10n.mistakesNotebookTitle),
        Text(
          l10n.mistakesNotebookIntro,
          style: TextStyle(color: palette.sub, fontSize: 13, height: 1.5),
        ),
        const SizedBox(height: 12),
        ...banks.when(
          loading: () => <Widget>[
            const AppSkeleton(height: 88),
            const SizedBox(height: 12),
            const AppSkeleton(height: 88),
          ],
          error: (Object error, StackTrace stack) => <Widget>[
            EmptyState(
              icon: LucideIcons.circleAlert,
              title: l10n.commonError,
              body: l10n.errorUnexpected,
              action: AppButton(
                l10n.commonRetry,
                onPressed: () => ref.invalidate(banksControllerProvider),
              ),
            ),
          ],
          data: (List<BankOverview> all) {
            final Map<int, List<BankOverview>> grouped =
                <int, List<BankOverview>>{};
            for (final BankOverview bank in all) {
              if (bank.unreviewedMistakes <= 0 || bank.totalQuestions <= 0) {
                continue;
              }
              grouped
                  .putIfAbsent(bank.materialId, () => <BankOverview>[])
                  .add(bank);
            }
            if (grouped.isEmpty) {
              return <Widget>[
                const SizedBox(height: 48),
                EmptyState(
                  icon: LucideIcons.checkCheck,
                  title: l10n.mistakesEmptyTitle,
                  body: l10n.mistakesEmptyBody,
                ),
              ];
            }
            return <Widget>[
              for (int i = 0; i < grouped.length; i++)
                Reveal(
                  order: i,
                  child: _MistakeSubjectCard(
                    key: ValueKey<String>(
                      'mistakes-subject-${grouped.keys.elementAt(i)}',
                    ),
                    materialTitle:
                        grouped.values.elementAt(i).first.materialTitle,
                    banks: grouped.values.elementAt(i),
                    onTap: () async {
                      final int materialId = grouped.keys.elementAt(i);
                      final String title =
                          grouped.values.elementAt(i).first.materialTitle;
                      await Navigator.of(context).push<void>(
                        AppPageRoute<void>(
                          builder: (_) => MistakeSubjectBanksScreen(
                            materialId: materialId,
                            materialTitle: title,
                          ),
                        ),
                      );
                      ref.invalidate(banksControllerProvider);
                    },
                  ),
                ),
            ];
          },
        ),
      ],
    );
  }
}

class _MistakeSubjectCard extends StatelessWidget {
  const _MistakeSubjectCard({
    super.key,
    required this.materialTitle,
    required this.banks,
    required this.onTap,
  });

  final String materialTitle;
  final List<BankOverview> banks;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    final bool rtl = Directionality.of(context) == TextDirection.rtl;
    int unreviewed = 0;
    for (final BankOverview bank in banks) {
      unreviewed += bank.unreviewedMistakes;
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        onTap: onTap,
        child: Row(
          children: <Widget>[
            Container(
              width: 42,
              height: 42,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: palette.tint(palette.primary),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                LucideIcons.notebookPen,
                color: palette.primary,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    materialTitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.text,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    l10n.mistakesSubjectSummary(banks.length, unreviewed),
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
            Icon(
              rtl ? LucideIcons.chevronLeft : LucideIcons.chevronRight,
              color: palette.sub,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}

/// Banks of one subject that currently contain active unreviewed mistakes.
class MistakeSubjectBanksScreen extends ConsumerWidget {
  const MistakeSubjectBanksScreen({
    super.key,
    required this.materialId,
    required this.materialTitle,
  });

  final int materialId;
  final String materialTitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AsyncValue<List<BankOverview>> banks =
        ref.watch(banksControllerProvider);

    return AppPage(
      onRefresh: () async {
        ref.invalidate(banksControllerProvider);
        try {
          await ref.read(banksControllerProvider.future);
        } catch (_) {
          // Rendered by the error branch.
        }
      },
      children: <Widget>[
        AppHeader(title: materialTitle),
        AppSectionTitle(l10n.mistakesSubjectBanksTitle),
        ...banks.when(
          loading: () => <Widget>[const AppSkeleton(height: 120)],
          error: (Object error, StackTrace stack) => <Widget>[
            EmptyState(
              icon: LucideIcons.circleAlert,
              title: l10n.commonError,
              body: l10n.errorUnexpected,
              action: AppButton(
                l10n.commonRetry,
                onPressed: () => ref.invalidate(banksControllerProvider),
              ),
            ),
          ],
          data: (List<BankOverview> all) {
            final List<BankOverview> active = all
                .where(
                  (BankOverview bank) =>
                      bank.materialId == materialId &&
                      bank.unreviewedMistakes > 0 &&
                      bank.totalQuestions > 0,
                )
                .toList(growable: false);
            if (active.isEmpty) {
              return <Widget>[
                const SizedBox(height: 24),
                EmptyState(
                  icon: LucideIcons.checkCheck,
                  title: l10n.mistakesEmptyTitle,
                  body: l10n.mistakesBankEmpty,
                ),
              ];
            }
            return <Widget>[
              for (int i = 0; i < active.length; i++)
                Reveal(
                  order: i,
                  child: _MistakeBankCard(
                    key: ValueKey<String>('mistake-bank-${active[i].bankId}'),
                    bank: active[i],
                    onTap: () async {
                      await Navigator.of(context).push<void>(
                        AppPageRoute<void>(
                          builder: (_) => ErrorNotebookScreen(
                            bankId: active[i].bankId,
                            bankTitle: active[i].title,
                          ),
                        ),
                      );
                      ref.invalidate(banksControllerProvider);
                      ref.invalidate(statisticsProvider);
                      ref.invalidate(statisticsForBankProvider);
                      ref.invalidate(dailyReviewProvider);
                    },
                  ),
                ),
            ];
          },
        ),
      ],
    );
  }
}

class _MistakeBankCard extends StatelessWidget {
  const _MistakeBankCard({
    super.key,
    required this.bank,
    required this.onTap,
  });

  final BankOverview bank;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    final int percent = MistakeStatus.mistakePercent(
      unreviewed: bank.unreviewedMistakes,
      total: bank.totalQuestions,
    );
    final double completed = MistakeStatus.completedFraction(
      unreviewed: bank.unreviewedMistakes,
      total: bank.totalQuestions,
    );
    final bool rtl = Directionality.of(context) == TextDirection.rtl;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    bank.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.text,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      height: 1.4,
                    ),
                  ),
                ),
                Icon(
                  rtl ? LucideIcons.chevronLeft : LucideIcons.chevronRight,
                  color: palette.sub,
                  size: 20,
                ),
              ],
            ),
            const SizedBox(height: 12),
            MistakeProgressBar(
              key: ValueKey<String>('mistake-progress-bar-${bank.bankId}'),
              completedFraction: completed,
            ),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    l10n.mistakesMistakePercent(percent),
                    key: ValueKey<String>('mistake-percent-${bank.bankId}'),
                    style: TextStyle(
                      color: palette.danger,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    l10n.mistakesUnreviewedCount(bank.unreviewedMistakes),
                    key: ValueKey<String>('mistake-count-${bank.bankId}'),
                    textAlign: TextAlign.end,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.sub,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
