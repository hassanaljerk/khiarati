import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_palette.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_page.dart';
import '../../core/widgets/app_section.dart';
import '../../core/widgets/bidi_text.dart';
import '../../core/widgets/explanation_card.dart';
import '../../core/widgets/progress_ring.dart';
import '../../core/widgets/segmented_progress_bar.dart';
import '../../domain/entities/progress_breakdown.dart';
import '../../domain/entities/question.dart';
import '../../domain/services/exam_scorer.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';
import '../ai/ai_explain_button.dart';
import '../question_banks/browse_questions_screen.dart';

/// Exam results in the approved design: a progress ring, topic-by-topic
/// accuracy (each with a bar) and a one-tap review of every wrong answer.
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
    final AppPalette palette = AppPalette.of(context);
    final List<Question> wrong = result.wrongQuestions;
    return AppPage(
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (wrong.isNotEmpty) ...<Widget>[
            AppButton(
              l10n.examReviewWrong,
              color: palette.soft,
              foregroundColor: palette.primary,
              onPressed: () => Navigator.of(context).push<void>(
                AppPageRoute<void>(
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
            ),
            const SizedBox(height: 8),
          ],
          AppButton(
            l10n.examDone,
            onPressed: () => Navigator.of(context).pop(true),
          ),
        ],
      ),
      children: <Widget>[
        AppHeader(title: l10n.examResultsTitle),
        const SizedBox(height: 20),
        Center(
          child: ProgressRing(
            value: result.accuracy,
            color: palette.primary,
            size: 160,
            textColor: palette.primary,
            fontSize: 24,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          l10n.examResultsSubtitle(result.correctCount, result.totalQuestions),
          textAlign: TextAlign.center,
          style: TextStyle(color: palette.sub, fontSize: 15, height: 1.5),
        ),
        const SizedBox(height: 10),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 16,
          runSpacing: 6,
          children: <Widget>[
            Text(
              '${l10n.statsCorrect}: ${result.correctCount}',
              style: TextStyle(
                color: palette.success,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              '${l10n.statsIncorrect}: ${result.wrongCount}',
              style: TextStyle(
                color: palette.danger,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (result.unansweredCount > 0)
              Text(
                l10n.examUnanswered(result.unansweredCount),
                style: TextStyle(color: palette.sub),
              ),
          ],
        ),
        if (result.byTopic.isNotEmpty) ...<Widget>[
          AppSectionTitle(l10n.examByTopic),
          for (int i = 0; i < result.byTopic.length; i++)
            Reveal(
              order: i,
              child: _TopicRow(topic: result.byTopic[i]),
            ),
        ],
      ],
    );
  }
}

class _TopicRow extends StatelessWidget {
  const _TopicRow({required this.topic});

  final ExamTopicResult topic;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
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
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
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
                        style: TextStyle(
                          color: palette.text,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          height: 1.5,
                        ),
                      ),
                      Text(
                        status,
                        style: TextStyle(
                          fontSize: 13,
                          color: palette.sub,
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
                    color: palette.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SegmentedProgressBar(breakdown: breakdown, height: 6),
            const SizedBox(height: 8),
            Text(
              l10n.examResultsSubtitle(topic.correct, topic.total),
              style: TextStyle(fontSize: 12, color: palette.sub),
            ),
          ],
        ),
      ),
    );
  }
}

/// Read-only wrong-answer review for All Subjects exams.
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
    final AppPalette palette = AppPalette.of(context);
    final List<ExamQuestionResult> wrong = result.results
        .where((ExamQuestionResult r) => !r.correct)
        .toList(growable: false);
    return AppPage(
      children: <Widget>[
        AppHeader(title: l10n.examReviewWrong),
        const SizedBox(height: 12),
        for (final ExamQuestionResult item in wrong)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  BidiText(
                    item.question.text,
                    style: TextStyle(
                      color: palette.text,
                      fontWeight: FontWeight.w600,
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
                                ? LucideIcons.circleCheck
                                : (i == item.selectedIndex
                                    ? LucideIcons.circleX
                                    : LucideIcons.circle),
                            size: 18,
                            color: i == item.question.correctAnswerIndex
                                ? palette.success
                                : (i == item.selectedIndex
                                    ? palette.danger
                                    : palette.sub),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: BidiText(
                              item.question.options[i].text,
                              style: TextStyle(
                                color: palette.text,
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
                    ExplanationCard(text: item.question.explanation),
                  ],
                  AiExplainButton(question: item.question),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
