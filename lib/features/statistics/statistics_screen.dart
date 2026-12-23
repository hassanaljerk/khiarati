import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/bidi_text.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/progress_bar.dart';
import '../../core/widgets/segmented_progress_bar.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/stat_tile.dart';
import '../../domain/entities/bank_overview.dart';
import '../../domain/entities/statistics.dart';
import '../../domain/entities/study_mode.dart';
import '../../l10n/app_localizations.dart';
import '../quiz/quiz_screen.dart';
import '../subjects/subject_picker_screen.dart';
import '../../ui/motion/motion.dart';

/// Progress dashboard: readiness, mastery, 7-day activity, weak topics and the
/// detailed statistics. Every number is measured from stored rows.
class StatisticsScreen extends ConsumerStatefulWidget {
  const StatisticsScreen({super.key});

  @override
  ConsumerState<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends ConsumerState<StatisticsScreen> {
  int? _bankId;
  String _bankTitle = '';

  Future<void> _pickScope() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final SubjectChoice? choice = await showSubjectPicker(
      context,
      featureTitle: l10n.progressTitle,
    );
    if (choice == null || !mounted) return;
    setState(() {
      _bankId = choice.bankId;
      _bankTitle = choice.title;
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AsyncValue<StatisticsSnapshot> snapshot =
        ref.watch(statisticsForBankProvider(_bankId));

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 74,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Text(
              l10n.progressTitle,
              style: Theme.of(context)
                  .textTheme
                  .headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 2),
            Text(
              l10n.progressLast7,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ],
        ),
      ),
      body: snapshot.when(
        loading: () => const AppSkeletonList(),
        error: (Object error, StackTrace stack) => EmptyState(
          icon: LucideIcons.circleAlert,
          title: l10n.commonError,
          body: l10n.errorUnexpected,
          action: FilledButton(
            onPressed: () => ref.invalidate(statisticsProvider),
            child: Text(l10n.commonRetry),
          ),
        ),
        data: (StatisticsSnapshot data) {
          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(statisticsProvider);
              ref.invalidate(statisticsForBankProvider);
              ref.invalidate(dailyReviewProvider);
              try {
                await ref.read(statisticsProvider.future);
              } catch (_) {
                // Rendered by the error branch on rebuild.
              }
            },
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppTheme.pagePadding,
                8,
                AppTheme.pagePadding,
                36,
              ),
              children: <Widget>[
                _ScopeSelector(
                  label: _bankId == null ? l10n.subjectPickerAll : _bankTitle,
                  onTap: _pickScope,
                ),
                const SizedBox(height: 12),
                _ActivityChart(days: data.recentActivity),
                const SizedBox(height: 12),
                _PercentCard(
                  title: l10n.homeReadinessTitle,
                  subtitle: l10n.homeAllSubjects,
                  fraction: data.global.readiness.readiness,
                ),
                const SizedBox(height: 12),
                _PercentCard(
                  title: l10n.progressMasteryTitle,
                  subtitle: l10n.progressMasterySubtitle,
                  fraction:
                      data.global.progressBreakdown.completedMasteryFraction,
                ),
                if (data.global.totalQuestions == 0) ...<Widget>[
                  const SizedBox(height: 20),
                  EmptyState(
                    icon: LucideIcons.chartColumn,
                    title: l10n.statsEmptyTitle,
                    body: l10n.statsEmptyBody,
                    action: FilledButton(
                      onPressed: () => ref.invalidate(statisticsProvider),
                      child: Text(l10n.commonRetry),
                    ),
                  ),
                ] else ...<Widget>[
                  const SizedBox(height: AppTheme.sectionGap),
                  SectionHeader(title: l10n.homeWeakTopics),
                  const SizedBox(height: 10),
                  if (data.weakTopics.isEmpty)
                    _HintCard(text: l10n.progressWeakTopicsEmpty)
                  else
                    for (final WeakTopic topic in data.weakTopics)
                      _WeakTopicRow(bankId: topic.bankId, topic: topic),
                  const SizedBox(height: AppTheme.sectionGap),
                  SectionHeader(title: l10n.progressMoreStats),
                  const SizedBox(height: 10),
                  _GlobalProgressCard(global: data.global),
                  const SizedBox(height: 14),
                  _MetricGrid(global: data.global),
                  const SizedBox(height: AppTheme.sectionGap),
                  SectionHeader(title: l10n.statsPerBank),
                  const SizedBox(height: 10),
                  if (data.banks.isEmpty)
                    _HintCard(text: l10n.statsEmptyBankHint)
                  else
                    for (final BankOverview bank in data.banks)
                      _BankProgressRow(bank: bank),
                  const SizedBox(height: AppTheme.sectionGap),
                  SectionHeader(title: l10n.statsMostWrong),
                  const SizedBox(height: 10),
                  if (data.weakQuestions.isEmpty)
                    _HintCard(text: l10n.statsNoWeak)
                  else
                    for (final WeakQuestion weak in data.weakQuestions)
                      _WeakQuestionRow(weak: weak),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ScopeSelector extends StatelessWidget {
  const _ScopeSelector({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 12, 12),
          child: Row(
            children: <Widget>[
              Icon(LucideIcons.layers, size: 20, color: scheme.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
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
    );
  }
}

class _PercentCard extends StatelessWidget {
  const _PercentCard({
    required this.title,
    required this.subtitle,
    required this.fraction,
  });

  final String title;
  final String subtitle;
  final double fraction;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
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
                      style: TextStyle(
                        fontSize: 13,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                formatPercent(context, fraction),
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: scheme.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          AppProgressBar(value: fraction, height: 6),
        ],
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
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: LearningProgressSummary(
        breakdown: global.progressBreakdown,
        title: l10n.homeOverallProgress,
        height: 8,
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
              icon: LucideIcons.circleHelp,
              label: l10n.statsTotalQuestions,
              value: '${global.totalQuestions}',
            ),
            StatTile(
              icon: LucideIcons.circleCheck,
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
              icon: LucideIcons.clock,
              label: l10n.statsUnmastered,
              value: '${global.unmasteredQuestions}',
            ),
            StatTile(
              icon: LucideIcons.circleAlert,
              label: l10n.statsUnanswered,
              value: '${global.unansweredQuestions}',
            ),
          ],
        ),
        const SizedBox(height: 12),
        StatTileRow(
          children: <Widget>[
            StatTile(
              icon: LucideIcons.clipboardList,
              label: l10n.statsTotalAttempts,
              value: '${global.totalAttempts}',
            ),
            StatTile(
              icon: LucideIcons.check,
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
              icon: LucideIcons.x,
              label: l10n.statsIncorrect,
              value: '${global.incorrectAttempts}',
              accent: scheme.error,
            ),
            StatTile(
              icon: LucideIcons.target,
              label: l10n.statsAccuracy,
              value: formatPercent(context, global.accuracy),
              progress: global.accuracy,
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

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  l10n.statsToday,
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              ),
              Text(
                l10n.statsDayLine(today.correct, today.attempts),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 130,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                for (final DailyActivity day in days)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: FractionallySizedBox(
                          heightFactor: day.attempts == 0
                              ? 0.04
                              : (day.attempts / maxAttempts).clamp(0.06, 1),
                          child: Container(
                            decoration: BoxDecoration(
                              color: day.attempts == 0
                                  ? scheme.primary.withValues(alpha: 0.16)
                                  : scheme.primary,
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        ),
                      ),
                    ),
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
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _WeakTopicRow extends ConsumerWidget {
  const _WeakTopicRow({required this.bankId, required this.topic});

  final int bankId;
  final WeakTopic topic;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap:
              topic.questionIds.isEmpty ? null : () => _practice(context, ref),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            topic.topic,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${topic.bankTitle} · ${l10n.progressWeakTopicMeta(topic.incorrectAttempts)}',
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
                    const SizedBox(width: 10),
                    Text(
                      formatPercent(context, topic.accuracy),
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: scheme.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                AppProgressBar(value: topic.accuracy, height: 6),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _practice(BuildContext context, WidgetRef ref) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => QuizScreen(
          bankId: bankId,
          bankTitle: topic.topic,
          mode: StudyMode.wrongOnly,
          randomOrder: ref.read(settingsControllerProvider).randomOrder,
          restrictToQuestionIds: topic.questionIds,
        ),
      ),
    );
    ref.invalidate(statisticsProvider);
    ref.invalidate(statisticsForBankProvider);
    ref.invalidate(dailyReviewProvider);
    ref.invalidate(banksControllerProvider);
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
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(20),
        ),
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
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  formatPercent(context, bank.progress),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: scheme.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            LearningProgressSummary(
              breakdown: bank.progressBreakdown,
              height: 6,
              showLegend: false,
            ),
            const SizedBox(height: 4),
            Text(
              l10n.statsBankLine(bank.masteredQuestions, bank.totalQuestions),
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
          ],
        ),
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
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(20),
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
        color: scheme.surface,
        borderRadius: BorderRadius.circular(20),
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
