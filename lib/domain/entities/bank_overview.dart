import 'progress_breakdown.dart';

/// A question bank together with the counters the bank list and home screen
/// need, computed in one SQL pass rather than N+1 queries.
class BankOverview {
  const BankOverview({
    required this.bankId,
    required this.title,
    required this.language,
    required this.totalQuestions,
    required this.masteredQuestions,
    required this.initialMasteryQuestions,
    required this.attemptedQuestions,
    required this.updatedAt,
    this.chapterCount = 0,
    this.lectureCount = 0,
  });

  final int bankId;
  final String title;
  final String language;
  final int totalQuestions;

  /// Questions that reached the mastery threshold.
  final int masteredQuestions;

  /// Questions answered correctly at least once but not yet mastered.
  final int initialMasteryQuestions;

  final int attemptedQuestions;
  final DateTime updatedAt;
  final int chapterCount;
  final int lectureCount;

  int get remainingQuestions =>
      (totalQuestions - masteredQuestions).clamp(0, totalQuestions);

  /// The segmented progress model for this bank: dark completed mastery,
  /// light initial mastery, unfilled remainder, and the arithmetic-average
  /// overall progress.
  ProgressBreakdown get progressBreakdown => ProgressBreakdown.fromCounts(
        total: totalQuestions,
        mastered: masteredQuestions,
        initialMastery: initialMasteryQuestions,
      );

  /// Overall progress, 0..1: the arithmetic average of the completed and
  /// initial mastery rates. Zero when the bank is empty.
  double get progress => progressBreakdown.overallFraction;
}
