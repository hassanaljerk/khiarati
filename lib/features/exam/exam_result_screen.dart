import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/bidi_text.dart';
import '../../core/widgets/explanation_card.dart';
import '../../core/widgets/progress_bar.dart';
import '../../core/widgets/segmented_progress_bar.dart';
import '../../domain/entities/progress_breakdown.dart';
import '../../domain/entities/question.dart';
import '../../domain/services/exam_scorer.dart';
import '../../l10n/app_localizations.dart';
import '../question_banks/browse_questions_screen.dart';
import '../../ui/motion/motion.dart';

/// Exam results: overall score, topic-by-topic accuracy (each with a bar) and
/// a one-tap review of every wrong answer.
class ExamResultScreen extends StatelessWidget {
  const ExamResultScreen({
    super.key,
    required this.bankId,
    required this.bankTitle,
    required this.result,
  });

  final int? bankId;
  final String bankTitle;
  final ExamResult result;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final List<Question> wrong = result.wrongQuestions;
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              l10n.examResultsTitle,
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            Text(
              l10n.examResultsSubtitle(
                result.correctCount,
                result.totalQuestions,
              ),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppTheme.pagePadding,
          12,
          AppTheme.pagePadding,
          24,
        ),
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              children: <Widget>[
                Text(
                  formatPercent(context, result.accuracy),
                  style: TextStyle(
                    fontSize: 56,
                    fontWeight: FontWeight.w700,
                    color: scheme.primary,
                  ),
                ),
                const SizedBox(height: 8),
                AppProgressBar(value: result.accuracy, height: 6),
                const SizedBox(height: 14),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 16,
                  runSpacing: 6,
                  children: <Widget>[
                    Text(
                      '${l10n.statsCorrect}: ${result.correctCount}',
                      style: const TextStyle(color: AppTheme.success),
                    ),
                    Text(
                      '${l10n.statsIncorrect}: ${result.wrongCount}',
                      style: TextStyle(color: scheme.error),
                    ),
                    if (result.unansweredCount > 0)
                      Text(
                        l10n.examUnanswered(result.unansweredCount),
                        style: TextStyle(color: scheme.onSurfaceVariant),
                      ),
                  ],
                ),
              ],
            ),
          ),
          if (result.byTopic.isNotEmpty) ...<Widget>[
            const SizedBox(height: 20),
            Text(
              l10n.examByTopic,
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            for (int i = 0; i < result.byTopic.length; i++)
              Reveal(
                order: i,
                child: _TopicRow(topic: result.byTopic[i]),
              ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppTheme.pagePadding,
            8,
            AppTheme.pagePadding,
            12,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (wrong.isNotEmpty) ...<Widget>[
                FilledButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => bankId == null
                          ? _ExamWrongReviewScreen(
                              bankTitle: bankTitle,
                              result: result,
                            )
                          : BrowseQuestionsScreen(
                              bankId: bankId!,
                              bankTitle: bankTitle,
                              restrictToQuestionIds: <int>[
                                for (final Question q in wrong)
                                  if (q.id != null) q.id!,
                              ],
                              title: l10n.examReviewWrong,
                            ),
                    ),
                  ),
                  child: Text(l10n.examReviewWrong),
                ),
                const SizedBox(height: 10),
              ],
              OutlinedButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: Text(l10n.examDone),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopicRow extends StatelessWidget {
  const _TopicRow({required this.topic});

  final ExamTopicResult topic;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final String status;
    if (topic.accuracy >= 0.8) {
      status = l10n.examStrong;
    } else if (topic.accuracy >= 0.6) {
      status = l10n.examGood;
    } else {
      status = l10n.examNeedsReview;
    }
    final ProgressBreakdown breakdown = ProgressBreakdown.fromCounts(
      total: topic.total,
      mastered: topic.correct,
      initialMastery: 0,
    );
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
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
                      topic.topic,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      status,
                      style: TextStyle(
                        fontSize: 13,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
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
          SegmentedProgressBar(breakdown: breakdown, height: 6),
          const SizedBox(height: 8),
          Text(
            l10n.examResultsSubtitle(topic.correct, topic.total),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
          ),
        ],
      ),
    );
  }
}

/// Read-only wrong-answer review for All Subjects exams (when there is no
/// single bank to open in Browse).
class _ExamWrongReviewScreen extends StatelessWidget {
  const _ExamWrongReviewScreen({
    required this.bankTitle,
    required this.result,
  });

  final String bankTitle;
  final ExamResult result;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final List<ExamQuestionResult> wrong = result.results
        .where((ExamQuestionResult r) => !r.correct)
        .toList(growable: false);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.examReviewWrong)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppTheme.pagePadding,
          12,
          AppTheme.pagePadding,
          28,
        ),
        children: <Widget>[
          for (final ExamQuestionResult item in wrong)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: scheme.surface,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  BidiText(
                    item.question.text,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 10),
                  for (int i = 0; i < item.question.options.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Icon(
                            i == item.question.correctAnswerIndex
                                ? Icons.check_circle
                                : (i == item.selectedIndex
                                    ? Icons.cancel
                                    : Icons.circle_outlined),
                            size: 18,
                            color: i == item.question.correctAnswerIndex
                                ? AppTheme.success
                                : (i == item.selectedIndex
                                    ? scheme.error
                                    : scheme.onSurfaceVariant),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: BidiText(
                              item.question.options[i].text,
                              style: TextStyle(
                                color: scheme.onSurface,
                                fontWeight:
                                    i == item.question.correctAnswerIndex
                                        ? FontWeight.w700
                                        : FontWeight.w400,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (item.question.explanation.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 8),
                    Reveal(
                      order: 1,
                      child: ExplanationCard(text: item.question.explanation),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}
