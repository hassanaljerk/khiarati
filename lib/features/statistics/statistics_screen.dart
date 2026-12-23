import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/theme/app_palette.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_page.dart';
import '../../core/widgets/app_section.dart';
import '../../core/widgets/bidi_text.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/progress_bar.dart';
import '../../core/widgets/progress_ring.dart';
import '../../core/widgets/segmented_progress_bar.dart';
import '../../core/widgets/stat_tile.dart';
import '../../domain/entities/bank_overview.dart';
import '../../domain/entities/statistics.dart';
import '../../domain/entities/study_mode.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';
import '../quiz/quiz_screen.dart';
import '../subjects/subject_picker_screen.dart';

/// Progress dashboard in the approved design: a large progress ring, the
/// 7-day activity card, and the full detailed statistics.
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
      featureTitle: l10n.statsTitle,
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
    final AppPalette palette = AppPalette.of(context);
    final AsyncValue<StatisticsSnapshot> snapshot =
        ref.watch(statisticsForBankProvider(_bankId));

    return snapshot.when(
      loading: () => Scaffold(
        backgroundColor: palette.ground,
        body: const SafeArea(bottom: false, child: AppSkeletonList()),
      ),
      error: (Object error, StackTrace stack) => AppPage(
        bottomSafe: false,
        children: <Widget>[
          AppHeader(title: l10n.statsTitle),
          EmptyState(
            icon: LucideIcons.circleAlert,
            title: l10n.commonError,
            body: l10n.errorUnexpected,
            action: AppButton(
              l10n.commonRetry,
              onPressed: () => ref.invalidate(statisticsProvider),
            ),
          ),
        ],
      ),
      data: (StatisticsSnapshot data) {
        return AppPage(
          bottomSafe: false,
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
          children: <Widget>[
            AppHeader(title: l10n.statsTitle),
            const SizedBox(height: 12),
            AppActionRow(
              icon: LucideIcons.layers,
              title: _bankId == null ? l10n.subjectPickerAll : _bankTitle,
              subtitle: l10n.progressTitle,
              onTap: _pickScope,
            ),
            const SizedBox(height: 8),
            Center(
              child: ProgressRing(
                value: data.global.overallProgressRate,
                color: palette.primary,
                size: 140,
                textColor: palette.primary,
                fontSize: 22,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              l10n.homeOverallProgress,
              textAlign: TextAlign.center,
              style: TextStyle(color: palette.sub, fontSize: 13),
            ),
            AppSectionTitle(l10n.statsRecentActivity),
            _ActivityChart(days: data.recentActivity),
            if (data.global.totalQuestions == 0) ...<Widget>[
              const SizedBox(height: 20),
              EmptyState(
                icon: LucideIcons.chartColumn,
                title: l10n.statsEmptyTitle,
                body: l10n.statsEmptyBody,
                action: AppButton(
                  l10n.commonRetry,
                  onPressed: () => ref.invalidate(statisticsProvider),
                ),
              ),
            ] else ...<Widget>[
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
              AppSectionTitle(l10n.homeWeakTopics),
              if (data.weakTopics.isEmpty)
                _HintCard(text: l10n.progressWeakTopicsEmpty)
              else
                for (final WeakTopic topic in data.weakTopics)
                  _WeakTopicRow(bankId: topic.bankId, topic: topic),
              AppSectionTitle(l10n.progressMoreStats),
              _GlobalProgressCard(global: data.global),
              const SizedBox(height: 12),
              _MetricGrid(global: data.global),
              AppSectionTitle(l10n.statsPerBank),
              if (data.banks.isEmpty)
                _HintCard(text: l10n.statsEmptyBankHint)
              else
                for (final BankOverview bank in data.banks)
                  _BankProgressRow(bank: bank),
              AppSectionTitle(l10n.statsMostWrong),
              if (data.weakQuestions.isEmpty)
                _HintCard(text: l10n.statsNoWeak)
              else
                for (final WeakQuestion weak in data.weakQuestions)
                  _WeakQuestionRow(weak: weak),
            ],
          ],
        );
      },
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
    final AppPalette palette = AppPalette.of(context);
    return AppCard(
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
                      style: TextStyle(
                        color: palette.text,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        height: 1.5,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: palette.sub,
                        fontSize: 13,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Text(
                formatPercent(context, fraction),
                style: TextStyle(
                  color: palette.primary,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          AppProgressBar(
            value: fraction,
            height: 6,
            color: palette.primary,
          ),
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
    return AppCard(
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
    final AppPalette palette = AppPalette.of(context);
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
              accent: palette.success,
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
              accent: palette.success,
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
              accent: palette.danger,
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
    final AppPalette palette = AppPalette.of(context);
    final String locale = Localizations.localeOf(context).toLanguageTag();

    if (days.isEmpty) {
      return _HintCard(text: l10n.statsEmptyBody);
    }

    int maxAttempts = 1;
    for (final DailyActivity day in days) {
      if (day.attempts > maxAttempts) maxAttempts = day.attempts;
    }
    final DailyActivity today = days.last;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  l10n.statsToday,
                  style: TextStyle(color: palette.sub, fontSize: 13),
                ),
              ),
              Text(
                l10n.statsDayLine(today.correct, today.attempts),
                style: TextStyle(
                  color: palette.text,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              for (final DailyActivity day in days)
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        '${day.attempts}',
                        style: TextStyle(color: palette.sub, fontSize: 13),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        height: 4 + (day.attempts / maxAttempts) * 66,
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        decoration: BoxDecoration(
                          color: day.attempts == 0
                              ? palette.soft
                              : palette.primary,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        DateFormat.E(locale).format(day.date),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: palette.sub, fontSize: 11),
                      ),
                    ],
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
    final AppPalette palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        onTap: topic.questionIds.isEmpty ? null : () => _practice(context, ref),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(
                  LucideIcons.triangleAlert,
                  size: 20,
                  color: palette.primary,
                ),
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
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          height: 1.5,
                        ),
                      ),
                      Text(
                        '${topic.bankTitle} · ${l10n.progressWeakTopicMeta(topic.incorrectAttempts)}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: palette.sub,
                          fontSize: 13,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  formatPercent(context, topic.accuracy),
                  style: TextStyle(
                    color: palette.primary,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            AppProgressBar(
              value: topic.accuracy,
              height: 6,
              color: palette.primary,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _practice(BuildContext context, WidgetRef ref) async {
    await Navigator.of(context).push<void>(
      AppPageRoute<void>(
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
    final AppPalette palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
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
                    style: TextStyle(
                      color: palette.text,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      height: 1.5,
                    ),
                  ),
                ),
                Text(
                  formatPercent(context, bank.progress),
                  style: TextStyle(
                    color: palette.primary,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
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
              style: TextStyle(color: palette.sub, fontSize: 12),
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
    final AppPalette palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            BidiText(
              weak.questionText,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: palette.text,
                fontWeight: FontWeight.w600,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    weak.bankTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: palette.sub, fontSize: 12),
                  ),
                ),
                Text(
                  l10n.statsWeakLine(
                    weak.incorrectAttempts,
                    weak.totalAttempts,
                  ),
                  style: TextStyle(
                    color: palette.danger,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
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

class _HintCard extends StatelessWidget {
  const _HintCard({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return AppCard(
      child: Text(
        text,
        style: TextStyle(color: palette.sub, fontSize: 13, height: 1.5),
      ),
    );
  }
}
