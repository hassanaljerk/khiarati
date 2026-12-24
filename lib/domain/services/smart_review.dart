import '../entities/question.dart';
import '../entities/question_stats.dart';

/// The four learning states Smart Review distinguishes.
enum ReviewCategory {
  /// Answered incorrectly at least once and not yet mastered.
  incorrect,

  /// Never attempted.
  newQuestion,

  /// Answered correctly at least once but not yet mastered.
  learning,

  /// Reached the mastery threshold (lowest priority; excluded from Smart Retry
  /// itself and available through the Mastered and Full Review modes).
  mastered,
}

/// The pure Smart Review prioritisation rules.
///
/// Order, highest priority first:
/// 1. Incorrectly answered questions.
/// 2. Repeated mistakes get additional priority (more wrong attempts first).
/// 3. Never-attempted questions.
/// 4. Correctly answered but not yet mastered questions, least recently seen
///    first so recently answered questions do not keep reappearing without a
///    learning reason.
/// 5. Mastered questions (lowest priority; excluded from the Smart Retry
///    selection, which is the existing product contract).
///
/// The logic lives here, never in a widget, and is deterministic so it can be
/// unit-tested directly.
class SmartReview {
  const SmartReview();

  /// Classifies a question's history into one of the four learning states.
  ReviewCategory categoryOf(QuestionStats? stats) {
    if (stats == null || stats.totalAttempts == 0) {
      return ReviewCategory.newQuestion;
    }
    if (stats.isMastered) return ReviewCategory.mastered;
    if (stats.incorrectAttempts > 0) return ReviewCategory.incorrect;
    return ReviewCategory.learning;
  }

  /// Numeric priority rank; smaller sorts first.
  int rankOf(QuestionStats? stats) {
    switch (categoryOf(stats)) {
      case ReviewCategory.incorrect:
        return 0;
      case ReviewCategory.newQuestion:
        return 1;
      case ReviewCategory.learning:
        return 2;
      case ReviewCategory.mastered:
        return 3;
    }
  }

  /// Orders [questions] from highest to lowest review priority. Never mutates
  /// the input list or any learning history.
  List<Question> order({
    required List<Question> questions,
    required Map<int, QuestionStats> statsByQuestionId,
  }) {
    final List<Question> copy = List<Question>.of(questions);
    copy.sort((Question a, Question b) => compare(
          a,
          _statsFor(a, statsByQuestionId),
          b,
          _statsFor(b, statsByQuestionId),
        ));
    return copy;
  }

  /// Comparator implementing the priority rules. Exposed for tests and for
  /// callers that already hold the stats for both questions.
  int compare(
    Question a,
    QuestionStats? statsA,
    Question b,
    QuestionStats? statsB,
  ) {
    final int rankA = rankOf(statsA);
    final int rankB = rankOf(statsB);
    if (rankA != rankB) return rankA.compareTo(rankB);

    switch (categoryOf(statsA)) {
      case ReviewCategory.incorrect:
        // Repeated mistakes first, then the longer current wrong streak.
        final int wrongA = statsA!.incorrectAttempts;
        final int wrongB = statsB!.incorrectAttempts;
        if (wrongA != wrongB) return wrongB.compareTo(wrongA);
        final int streakA = statsA.consecutiveIncorrect;
        final int streakB = statsB.consecutiveIncorrect;
        if (streakA != streakB) return streakB.compareTo(streakA);
        final int byDate =
            _oldestFirst(statsA.lastAttemptedAt, statsB.lastAttemptedAt);
        if (byDate != 0) return byDate;
        return _byId(a, b);
      case ReviewCategory.newQuestion:
        return _byId(a, b);
      case ReviewCategory.learning:
        // Least recently answered first, then the shorter correct streak
        // (further from mastery), then row id for stability.
        final int byDate =
            _oldestFirst(statsA!.lastAttemptedAt, statsB!.lastAttemptedAt);
        if (byDate != 0) return byDate;
        final int streakA = statsA.consecutiveCorrect;
        final int streakB = statsB.consecutiveCorrect;
        if (streakA != streakB) return streakA.compareTo(streakB);
        return _byId(a, b);
      case ReviewCategory.mastered:
        final int byDate =
            _oldestFirst(statsA!.lastAttemptedAt, statsB!.lastAttemptedAt);
        if (byDate != 0) return byDate;
        return _byId(a, b);
    }
  }

  int _oldestFirst(DateTime? a, DateTime? b) {
    if (a == b) return 0;
    if (a == null) return -1;
    if (b == null) return 1;
    return a.compareTo(b);
  }

  int _byId(Question a, Question b) => (a.id ?? 0).compareTo(b.id ?? 0);

  QuestionStats? _statsFor(
    Question question,
    Map<int, QuestionStats> statsByQuestionId,
  ) {
    final int? id = question.id;
    return id == null ? null : statsByQuestionId[id];
  }
}
