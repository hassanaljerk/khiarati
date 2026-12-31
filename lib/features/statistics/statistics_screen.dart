import 'package:fl_chart/fl_chart.dart';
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
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/progress_bar.dart';
import '../../core/widgets/progress_ring.dart';
import '../../core/widgets/stat_tile.dart';
import '../../domain/entities/ai_question_type.dart';
import '../../domain/entities/exam_record.dart';
import '../../domain/entities/statistics.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';
import '../import_questions/import_screen.dart';
import '../materials/materials_screen.dart';
import '../subjects/subject_picker_screen.dart';
import '../subjects/subject_style.dart';

/// Strictly statistics and performance analytics. Weak topics and weak
/// questions live in materials and banks; no management or recommendation lists
/// appear here.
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
      featureTitle: l10n.statsScopeLabel,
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
    final List<ExamRecord> exams =
        ref.watch(recentExamsProvider(null)).value ?? const <ExamRecord>[];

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
        final List<ExamRecord> scopedExams = _bankId == null
            ? exams
            : exams
                .where((ExamRecord exam) => exam.bankId == _bankId)
                .toList(growable: false);
        if (data.global.totalQuestions == 0) {
          return AppPage(
            bottomSafe: false,
            children: <Widget>[
              AppHeader(title: l10n.statsTitle),
              EmptyState(
                icon: LucideIcons.chartColumn,
                title: l10n.statsEmptyTitle,
                body: l10n.statsEmptyBody,
                action: AppButton(
                  l10n.homeImportQuestions,
                  onPressed: () async {
                    await Navigator.of(context).push<void>(
                      AppPageRoute<void>(
                        builder: (_) => const ImportScreen(),
                      ),
                    );
                    if (context.mounted) ref.invalidateLibraryCaches();
                  },
                ),
              ),
            ],
          );
        }
        if (data.global.totalAttempts == 0) {
          return AppPage(
            bottomSafe: false,
            children: <Widget>[
              AppHeader(title: l10n.statsTitle),
              EmptyState(
                icon: LucideIcons.chartColumn,
                title: l10n.statsEmptyTitle,
                body: l10n.statsEmptyBody,
                action: AppButton(
                  l10n.homeQuickStudy,
                  onPressed: () async {
                    await Navigator.of(context).push<void>(
                      AppPageRoute<void>(
                        builder: (_) => const MaterialsScreen(),
                      ),
                    );
                    if (context.mounted) ref.invalidateLibraryCaches();
                  },
                ),
              ),
            ],
          );
        }
        return AppPage(
          bottomSafe: false,
          onRefresh: () async {
            ref.invalidate(statisticsProvider);
            ref.invalidate(statisticsForBankProvider);
            ref.invalidate(dailyReviewProvider);
            ref.invalidate(recentExamsProvider);
            try {
              await ref.read(statisticsProvider.future);
            } catch (_) {
              // Rendered by the error branch on rebuild.
            }
          },
          children: <Widget>[
            AppHeader(title: l10n.statsTitle),
            const SizedBox(height: 8),
            AppActionRow(
              icon: LucideIcons.layers,
              title: _bankId == null ? l10n.statsScopeAllMaterials : _bankTitle,
              subtitle: l10n.statsScopeLabel,
              onTap: _pickScope,
            ),
            if (data.global.totalQuestions == 0)
              const SizedBox.shrink()
            else ...<Widget>[
              AppSectionTitle(l10n.statsToday),
              StaggeredEntrance(
                index: 0,
                child: _TodayMetrics(
                  days: data.recentActivity,
                  completedExams: data.completedExams,
                ),
              ),
              AppSectionTitle(l10n.statsOverallSummary),
              StaggeredEntrance(
                index: 0,
                child: _OverallSummaryCard(global: data.global),
              ),
              const SizedBox(height: 12),
              _SummaryMetrics(global: data.global),
              AppSectionTitle(l10n.statsPerformanceBySubject),
              StaggeredEntrance(
                index: 1,
                child: _BreakdownSection(
                  rows: data.subjectBreakdown,
                  labelFor: (String label) => label,
                ),
              ),
              AppSectionTitle(l10n.statsPerformanceByType),
              StaggeredEntrance(
                index: 2,
                child: _BreakdownSection(
                  rows: data.questionTypeBreakdown,
                  labelFor: (String label) {
                    final AiQuestionType type = AiQuestionType.fromName(label);
                    return subjectKindLabelFor(
                      context,
                      l10n,
                      SubjectKind.fromAiType(type),
                    );
                  },
                ),
              ),
              AppSectionTitle(l10n.statsRecentActivity),
              StaggeredEntrance(
                index: 3,
                child: _ActivityChart(days: data.recentActivity),
              ),
              AppSectionTitle(l10n.statsTrends),
              StaggeredEntrance(
                index: 4,
                child: _TrendCard(days: data.recentActivity),
              ),
              AppSectionTitle(l10n.statsStudyHistory),
              StaggeredEntrance(
                index: 5,
                child: _StudyHistory(exams: scopedExams),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _TodayMetrics extends StatelessWidget {
  const _TodayMetrics({required this.days, required this.completedExams});

  final List<DailyActivity> days;
  final int completedExams;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    final DailyActivity? today = days.isEmpty ? null : days.last;
    final int attempts = today?.attempts ?? 0;
    final int correct = today?.correct ?? 0;
    final int incorrect = attempts - correct;
    return Column(
      children: <Widget>[
        StatTileRow(
          children: <Widget>[
            StatTile(
              icon: LucideIcons.calendarCheck,
              label: l10n.statsQuestionsAnsweredToday,
              value: '$attempts',
            ),
            StatTile(
              icon: LucideIcons.check,
              label: l10n.statsTodayCorrect,
              value: '$correct',
              accent: palette.success,
            ),
          ],
        ),
        const SizedBox(height: 10),
        StatTileRow(
          children: <Widget>[
            StatTile(
              icon: LucideIcons.x,
              label: l10n.statsTodayIncorrect,
              value: '$incorrect',
              accent: palette.danger,
            ),
            StatTile(
              icon: LucideIcons.timer,
              label: l10n.statsCompletedExams,
              value: '$completedExams',
            ),
          ],
        ),
        const SizedBox(height: 10),
        _HintCard(text: l10n.statsStudyTimeNotTracked),
      ],
    );
  }
}

class _OverallSummaryCard extends StatelessWidget {
  const _OverallSummaryCard({required this.global});

  final GlobalStatistics global;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Row(
        children: <Widget>[
          ProgressRing(
            value: global.overallProgressRate,
            color: palette.primary,
            size: 108,
            textColor: palette.primary,
            fontSize: 18,
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  l10n.homeOverallProgress,
                  style: TextStyle(
                    color: palette.text,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.statsQuestionsAnswered(
                    global.totalQuestions,
                    global.totalQuestions - global.unansweredQuestions,
                  ),
                  style: TextStyle(color: palette.sub, fontSize: 13),
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.statsAttemptsLine(
                    global.correctAttempts,
                    global.incorrectAttempts,
                  ),
                  style: TextStyle(color: palette.sub, fontSize: 13),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryMetrics extends StatelessWidget {
  const _SummaryMetrics({required this.global});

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
              label: l10n.statsCompletedQuestions,
              value: '${global.masteredQuestions}',
              accent: palette.success,
            ),
          ],
        ),
        const SizedBox(height: 10),
        StatTileRow(
          children: <Widget>[
            StatTile(
              icon: LucideIcons.check,
              label: l10n.statsCorrect,
              value: '${global.correctAttempts}',
              accent: palette.success,
            ),
            StatTile(
              icon: LucideIcons.x,
              label: l10n.statsIncorrect,
              value: '${global.incorrectAttempts}',
              accent: palette.danger,
            ),
          ],
        ),
        const SizedBox(height: 10),
        StatTileRow(
          children: <Widget>[
            StatTile(
              icon: LucideIcons.clipboardList,
              label: l10n.statsTotalAttempts,
              value: '${global.totalAttempts}',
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

class _BreakdownSection extends StatelessWidget {
  const _BreakdownSection({required this.rows, required this.labelFor});

  final List<PerformanceBreakdown> rows;
  final String Function(String label) labelFor;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    if (rows.isEmpty) {
      return AppCard(
        child: Text(
          l10n.statsNoPerformanceData,
          style: TextStyle(color: palette.sub, fontSize: 13),
        ),
      );
    }
    return Column(
      children: <Widget>[
        for (final PerformanceBreakdown row in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: AppCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          labelFor(row.label),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: palette.text,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        formatPercent(context, row.accuracy),
                        style: TextStyle(
                          color: masteryColor(row.progress),
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${l10n.statsQuestionsAnswered(row.attemptedQuestions, row.totalQuestions)} · '
                    '${l10n.statsAttemptsLine(row.correctAttempts, row.incorrectAttempts)}',
                    style: TextStyle(color: palette.sub, fontSize: 12),
                  ),
                  const SizedBox(height: 8),
                  AppProgressBar(
                    value: row.accuracy,
                    height: 6,
                    color: masteryColor(row.progress),
                  ),
                ],
              ),
            ),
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
    final List<BarChartGroupData> groups = <BarChartGroupData>[
      for (int i = 0; i < days.length; i++)
        BarChartGroupData(
          x: i,
          barRods: <BarChartRodData>[
            BarChartRodData(
              toY: days[i].attempts.toDouble(),
              width: 10,
              color: days[i].attempts == 0 ? palette.soft : palette.primary,
              borderRadius: BorderRadius.circular(6),
            ),
          ],
        ),
    ];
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
          SizedBox(
            height: 160,
            child: BarChart(
              BarChartData(
                maxY: maxAttempts.toDouble(),
                alignment: BarChartAlignment.spaceAround,
                barGroups: groups,
                gridData: const FlGridData(show: false),
                borderData: FlBorderData(show: false),
                titlesData: const FlTitlesData(show: false),
                barTouchData: BarTouchData(enabled: false),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              for (final DailyActivity day in days)
                Expanded(
                  child: Text(
                    DateFormat.E(locale).format(day.date),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: palette.sub, fontSize: 11),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TrendCard extends StatelessWidget {
  const _TrendCard({required this.days});

  final List<DailyActivity> days;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    int attempts = 0;
    int correct = 0;
    for (final DailyActivity day in days) {
      attempts += day.attempts;
      correct += day.correct;
    }
    if (attempts == 0) {
      return _HintCard(text: l10n.statsNoPerformanceData);
    }
    final int half = days.length ~/ 2;
    int earlyAttempts = 0;
    int earlyCorrect = 0;
    int lateAttempts = 0;
    int lateCorrect = 0;
    for (int i = 0; i < days.length; i++) {
      if (i < half) {
        earlyAttempts += days[i].attempts;
        earlyCorrect += days[i].correct;
      } else {
        lateAttempts += days[i].attempts;
        lateCorrect += days[i].correct;
      }
    }
    final double earlyAccuracy =
        earlyAttempts == 0 ? 0 : earlyCorrect / earlyAttempts;
    final double lateAccuracy =
        lateAttempts == 0 ? 0 : lateCorrect / lateAttempts;
    final String trendText;
    if (lateAttempts == 0) {
      trendText = l10n.statsTrendStable;
    } else if (lateAccuracy > earlyAccuracy + 0.05) {
      trendText = l10n.statsTrendImproving;
    } else if (lateAccuracy < earlyAccuracy - 0.05) {
      trendText = l10n.statsTrendNeedsWork;
    } else {
      trendText = l10n.statsTrendStable;
    }
    final double accuracy = correct / attempts;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(LucideIcons.gauge, color: palette.primary, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.statsRecentAttempts(
                    attempts,
                    formatPercent(context, accuracy),
                  ),
                  style: TextStyle(
                    color: palette.text,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            trendText,
            style: TextStyle(color: palette.sub, fontSize: 13),
          ),
          const SizedBox(height: 8),
          AppProgressBar(
            value: accuracy,
            height: 6,
            color: masteryColor(accuracy),
          ),
        ],
      ),
    );
  }
}

class _StudyHistory extends StatelessWidget {
  const _StudyHistory({required this.exams});

  final List<ExamRecord> exams;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    if (exams.isEmpty) {
      return _HintCard(text: l10n.statsNoHistory);
    }
    return Column(
      children: <Widget>[
        for (final ExamRecord exam in exams.take(10))
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: AppCard(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: <Widget>[
                  Icon(LucideIcons.timer, color: palette.primary, size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          exam.bankTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: palette.text,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          '${formatShortDate(context, exam.finishedAt)} · '
                          '${l10n.statsExamMeta(exam.totalQuestions, l10n.statsMinutes((exam.durationSeconds / 60).ceil()))}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: palette.sub, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    formatPercent(context, exam.accuracy),
                    style: TextStyle(
                      color: masteryColor(exam.accuracy),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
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
