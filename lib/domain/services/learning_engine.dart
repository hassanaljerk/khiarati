import '../../core/constants/app_constants.dart';
import '../entities/question_stats.dart';

/// The learning rules, isolated from storage and from the interface.
///
/// Everything here is a pure function of its inputs: the engine never reads a
/// clock (the caller passes `now`) and never touches a database. That is what
/// makes the mastery rule testable on its own and impossible to accidentally
/// re-implement inside a widget.
///
/// Rules:
///  * A question becomes mastered after `masteryThreshold` consecutive correct
///    answers.
///  * Any incorrect answer resets the consecutive-correct streak, ends the
///    mastery, and is recorded forever.
///  * Attempts, correct/incorrect counts and first/last dates are cumulative
///    and are never destroyed by a later answer.
class LearningEngine {
  const LearningEngine();

  /// Applies one answer to a history, returning the advanced history.
  ///
  /// [stats] may be null for a question that has never been answered.
  QuestionStats applyAnswer({
    required QuestionStats? stats,
    required int questionId,
    required bool correct,
    required int selectedIndex,
    required DateTime now,
    required int masteryThreshold,
  }) {
    final QuestionStats current = stats ?? QuestionStats.empty(questionId);
    final int threshold =
        AppConstants.normalizeMasteryThreshold(masteryThreshold);

    final int total = current.totalAttempts + 1;
    final int correctCount = current.correctAttempts + (correct ? 1 : 0);
    final int incorrectCount = current.incorrectAttempts + (correct ? 0 : 1);

    int consecutiveCorrect;
    int consecutiveIncorrect;
    bool isMastered;

    if (correct) {
      consecutiveCorrect = current.consecutiveCorrect + 1;
      consecutiveIncorrect = 0;
      // Mastery is sticky once reached until a wrong answer revokes it; a later
      // correct answer cannot un-master a mastered question.
      isMastered = current.isMastered || consecutiveCorrect >= threshold;
    } else {
      consecutiveCorrect = 0;
      consecutiveIncorrect = current.consecutiveIncorrect + 1;
      isMastered = false;
    }

    return QuestionStats(
      questionId: questionId,
      totalAttempts: total,
      correctAttempts: correctCount,
      incorrectAttempts: incorrectCount,
      consecutiveCorrect: consecutiveCorrect,
      consecutiveIncorrect: consecutiveIncorrect,
      isMastered: isMastered,
      lastAttemptedAt: now,
      lastSelectedIndex: selectedIndex,
      firstAttemptedAt: current.firstAttemptedAt ?? now,
    );
  }

  /// Recomputes mastery from a history when the threshold changes without any
  /// new answer. This never erases counts or attempts; it re-evaluates the
  /// flag in both directions so a lowered threshold can promote a qualifying
  /// streak and a raised threshold revokes mastery that no longer qualifies.
  QuestionStats reevaluateMastery(QuestionStats stats, int masteryThreshold) {
    final int threshold =
        AppConstants.normalizeMasteryThreshold(masteryThreshold);
    final bool shouldBeMastered = stats.consecutiveCorrect >= threshold;
    if (stats.isMastered == shouldBeMastered) return stats;
    return stats.copyWith(isMastered: shouldBeMastered);
  }
}
