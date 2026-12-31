import 'ai_question_type.dart';
import 'progress_breakdown.dart';

/// A question bank together with the counters the bank list and home screen
/// need, computed in one SQL pass rather than N+1 queries.
class BankOverview {
  const BankOverview({
    required this.bankId,
    required this.materialId,
    required this.materialTitle,
    required this.questionType,
    this.resourceKind = 'questions',
    required this.title,
    required this.language,
    required this.totalQuestions,
    required this.masteredQuestions,
    required this.initialMasteryQuestions,
    required this.attemptedQuestions,
    required this.updatedAt,
    this.chapterCount = 0,
    this.lectureCount = 0,
    this.targetCount = 0,
    this.unreviewedMistakes = 0,
  });

  final int bankId;
  final int materialId;
  final String materialTitle;
  final AiQuestionType questionType;
  final String resourceKind;
  final String title;
  final String language;
  final int totalQuestions;

  /// Questions that reached the mastery threshold.
  final int masteredQuestions;

  /// Questions answered correctly at least once (principle mastery), including
  /// mastered questions. Independent of [masteredQuestions].
  final int initialMasteryQuestions;

  final int attemptedQuestions;
  final DateTime updatedAt;
  final int chapterCount;
  final int lectureCount;

  /// Active questions whose most recent answer was wrong (the current wrong
  /// streak is non-zero). Resolved mistakes are removed automatically when a
  /// later correct answer resets the streak; historical attempt counts are
  /// never changed by this active count.
  final int unreviewedMistakes;

  /// Requested generation target stored with the bank (0 for legacy/manual
  /// banks, which are treated as complete).
  final int targetCount;

  bool get isIncomplete => targetCount > 0 && totalQuestions < targetCount;

  int get remainingQuestions =>
      (totalQuestions - masteredQuestions).clamp(0, totalQuestions);

  /// The two independent mastery indicators (dark full mastery, light
  /// principle mastery) and their arithmetic-average combined score.
  ProgressBreakdown get progressBreakdown => ProgressBreakdown.fromCounts(
        total: totalQuestions,
        mastered: masteredQuestions,
        initialMastery: initialMasteryQuestions,
      );

  /// Combined mastery, 0..1: arithmetic average of full and principle
  /// mastery rates. Zero when the bank is empty.
  double get progress => progressBreakdown.overallFraction;
}
