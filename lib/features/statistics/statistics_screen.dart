import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/bidi_text.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/segmented_progress_bar.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/stat_tile.dart';
import '../../domain/entities/bank_overview.dart';
import '../../domain/entities/statistics.dart';
import '../../l10n/app_localizations.dart';
import '../import_questions/import_screen.dart';
import '../question_banks/banks_screen.dart';

/// The analytics dashboard. Every number is measured from stored rows.
class StatisticsScreen extends ConsumerWidget {
  const StatisticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AsyncValue<StatisticsSnapshot> snapshot = ref.watch(
      statisticsProvider,
    );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.statsTitle)),
      body: snapshot.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (Object error, StackTrace stack) => EmptyState(
          icon: Icons.error_outline,
          title: l10n.commonError,
          body: l10n.errorUnexpected,
          action: FilledButton(
            onPressed: () => ref.invalidate(statisticsProvider),
            child: Text(l10n.commonRetry),
          ),
        ),
        data: (StatisticsSnapshot data) {
          if (data.global.totalQuestions == 0) {
            return EmptyState(
              icon: Icons.insights_outlined,
              title: l10n.statsEmptyTitle,
              body: l10n.statsEmptyBody,
              action: FilledButton.icon(
                onPressed: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const ImportScreen(),
                    ),
                  );
                  ref.invalidate(banksControllerProvider);
                  ref.invalidate(statisticsProvider);
                },
                icon: const Icon(Icons.download_outlined),
                label: Text(l10n.homeImportQuestions),
              ),
            );
          }
          if (data.global.totalAttempts == 0) {
            return EmptyState(
              icon: Icons.insights_outlined,
              title: l10n.statsEmptyTitle,
              body: l10n.statsEmptyBody,
              action: FilledButton.icon(
                onPressed: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const BanksScreen(),
                    ),
                  );
                  ref.invalidate(banksControllerProvider);
                  ref.invalidate(statisticsProvider);
                },
                icon: const Icon(Icons.play_arrow_rounded),
                label: Text(l10n.homeQuickStudy),
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(statisticsProvider);
              try {
                await ref.read(statisticsProvider.future);
              } catch (_) {
                // Rendered by the error branch on rebuild.
              }
            },
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppTheme.pagePadding,
                12,
                AppTheme.pagePadding,
                32,
              ),
              children: <Widget>[
                _GlobalProgressCard(global: data.global),
                const SizedBox(height: AppTheme.sectionGap),
                _MetricGrid(global: data.global),
                const SizedBox(height: AppTheme.sectionGap),
                SectionHeader(title: l10n.statsRecentActivity),
                const SizedBox(height: 12),
                _ActivityChart(days: data.recentActivity),
                const SizedBox(height: AppTheme.sectionGap),
                SectionHeader(title: l10n.statsPerBank),
                const SizedBox(height: 12),
                if (data.banks.isEmpty)
                  Text(l10n.statsEmptyBankHint)
                else
                  for (final BankOverview bank in data.banks)
                    _BankProgressRow(bank: bank),
                const SizedBox(height: AppTheme.sectionGap),
                SectionHeader(title: l10n.statsMostWrong),
                const SizedBox(height: 12),
                if (data.weakQuestions.isEmpty)
                  _HintCard(text: l10n.statsNoWeak)
                else
                  for (final WeakQuestion weak in data.weakQuestions)
                    _WeakQuestionRow(weak: weak),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _GlobalProgressCard extends StatelessWidget {
  const _GlobalProgressCard({required this.global});

  final GlobalStatistics global;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      color: scheme.primaryContainer.withValues(alpha: 0.45),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: LearningProgressSummary(
          breakdown: global.progressBreakdown,
          title: l10n.homeOverallProgress,
          height: 10,
        ),
      ),
    );
  }
}

class _MetricGrid extends StatelessWidget {
  const _MetricGrid({required this.global});

  final GlobalStatistics global;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Column(
      children: <Widget>[
        StatTileRow(
          children: <Widget>[
            StatTile(
              icon: Icons.help_outline_rounded,
              label: l10n.statsTotalQuestions,
              value: '${global.totalQuestions}',
            ),
            StatTile(
              icon: Icons.verified_outlined,
              label: l10n.statsMastered,
              value: '${global.masteredQuestions}',
              accent: AppTheme.success,
            ),
          ],
        ),
        const SizedBox(height: 12),
        StatTileRow(
          children: <Widget>[
            StatTile(
              icon: Icons.pending_outlined,
              label: l10n.statsUnmastered,
              value: '${global.unmasteredQuestions}',
            ),
            StatTile(
              icon: Icons.new_releases_outlined,
              label: l10n.statsUnanswered,
              value: '${global.unansweredQuestions}',
            ),
          ],
        ),
        const SizedBox(height: 12),
        StatTileRow(
          children: <Widget>[
            StatTile(
              icon: Icons.touch_app_outlined,
              label: l10n.statsTotalAttempts,
              value: '${global.totalAttempts}',
            ),
            StatTile(
              icon: Icons.check_circle_outline,
              label: l10n.statsCorrect,
              value: '${global.correctAttempts}',
              accent: AppTheme.success,
            ),
          ],
        ),
        const SizedBox(height: 12),
        StatTileRow(
          children: <Widget>[
            StatTile(
              icon: Icons.cancel_outlined,
              label: l10n.statsIncorrect,
              value: '${global.incorrectAttempts}',
              accent: scheme.error,
            ),
            StatTile(
              icon: Icons.percent_rounded,
              label: l10n.statsAccuracy,
              value: formatPercent(context, global.accuracy),
            ),
          ],
        ),
      ],
    );
  }
}

class _ActivityChart extends StatelessWidget {
  const _ActivityChart({required this.days});

  final List<DailyActivity> days;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final String locale = Localizations.localeOf(context).toLanguageTag();

    if (days.isEmpty) {
      return _HintCard(text: l10n.statsEmptyBody);
    }

    int maxAttempts = 1;
    for (final DailyActivity day in days) {
      if (day.attempts > maxAttempts) maxAttempts = day.attempts;
    }
    final DailyActivity today = days.last;

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      color: scheme.surfaceContainerHighest.withValues(alpha: 0.3),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    l10n.statsToday,
                    style: Theme.of(context)
                        .textTheme
                        .labelLarge
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ),
                Text(
                  l10n.statsDayLine(today.correct, today.attempts),
                  style: Theme.of(context)
                      .textTheme
                      .labelMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 120,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  for (final DailyActivity day in days)
                    Expanded(
                      child: _DayBar(day: day, maxAttempts: maxAttempts),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                for (final DailyActivity day in days)
                  Expanded(
                    child: Text(
                      DateFormat.E(locale).format(day.date),
                      textAlign: TextAlign.center,
                      style: Theme.of(context)
                          .textTheme
                          .labelSmall
                          ?.copyWith(color: scheme.onSurfaceVariant),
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

class _DayBar extends StatelessWidget {
  const _DayBar({required this.day, required this.maxAttempts});

  final DailyActivity day;
  final int maxAttempts;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final double unit = 100 / maxAttempts;
    final double correctHeight = day.correct * unit;
    final double incorrectHeight = day.incorrect * unit;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: <Widget>[
          if (day.attempts == 0)
            Container(
              height: 4,
              decoration: BoxDecoration(
                color: scheme.onSurfaceVariant.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(4),
              ),
            )
          else
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Column(
                children: <Widget>[
                  if (incorrectHeight > 0)
                    Container(
                      height: incorrectHeight,
                      decoration: BoxDecoration(
                        color: AppTheme.danger.withValues(alpha: 0.75),
                      ),
                    ),
                  if (correctHeight > 0)
                    Container(
                      height: correctHeight,
                      decoration: BoxDecoration(
                        color: AppTheme.success.withValues(alpha: 0.8),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _BankProgressRow extends StatelessWidget {
  const _BankProgressRow({required this.bank});

  final BankOverview bank;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  bank.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              Text(
                l10n.statsBankLine(bank.masteredQuestions, bank.totalQuestions),
                style: Theme.of(context)
                    .textTheme
                    .labelSmall
                    ?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
          const SizedBox(height: 8),
          LearningProgressSummary(
            breakdown: bank.progressBreakdown,
            height: 7,
          ),
        ],
      ),
    );
  }
}

class _WeakQuestionRow extends StatelessWidget {
  const _WeakQuestionRow({required this.weak});

  final WeakQuestion weak;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          BidiText(
            weak.questionText,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  weak.bankTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context)
                      .textTheme
                      .labelSmall
                      ?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ),
              Text(
                l10n.statsWeakLine(weak.incorrectAttempts, weak.totalAttempts),
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: AppTheme.danger,
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HintCard extends StatelessWidget {
  const _HintCard({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        text,
        style: Theme.of(context)
            .textTheme
            .bodyMedium
            ?.copyWith(color: scheme.onSurfaceVariant),
      ),
    );
  }
}
