import 'dart:math';

import '../entities/question.dart';
import '../entities/question_stats.dart';
import '../entities/study_mode.dart';

/// Chooses which questions a session contains, for a given [StudyMode].
///
/// Pure and deterministic (given a [Random] seed), so the filtering rules of
/// every mode are covered by unit tests rather than by reading a widget.
class QuestionSelector {
  const QuestionSelector();

  /// Returns the questions for [mode], ordered sequentially or shuffled.
  ///
  /// [statsByQuestionId] is keyed by [Question.id]; a missing entry means the
  /// question has never been attempted. Questions with a null (unsaved) id are
  /// treated as never attempted.
  List<Question> select({
    required List<Question> questions,
    required Map<int, QuestionStats> statsByQuestionId,
    required StudyMode mode,
    bool randomOrder = false,
    Random? random,
  }) {
    final List<Question> filtered = questions
        .where((Question q) => _include(q, statsByQuestionId, mode))
        .toList();

    if (randomOrder) {
      filtered.shuffle(random ?? Random());
    } else if (mode == StudyMode.smartRetry ||
        mode == StudyMode.needsPractice) {
      filtered.sort(_smartRetryComparator(statsByQuestionId));
    }
    return filtered;
  }

  bool _include(
    Question question,
    Map<int, QuestionStats> statsByQuestionId,
    StudyMode mode,
  ) {
    final QuestionStats? stats = _statsFor(question, statsByQuestionId);
    switch (mode) {
      case StudyMode.smartRetry:
        // Never attempted, answered incorrectly, or not yet mastered.
        // Mastered questions never appear here.
        return stats == null || !stats.isMastered;
      case StudyMode.fullReview:
      case StudyMode.allQuestions:
        return true;
      case StudyMode.wrongOnly:
        return stats != null && stats.incorrectAttempts > 0;
      case StudyMode.masteredOnly:
        return stats != null && stats.isMastered;
      case StudyMode.needsPractice:
        // Keep mistakes and questions never tried; hide anything the student
        // has only ever answered correctly (mastered or not).
        return stats == null || stats.incorrectAttempts > 0;
    }
  }

  QuestionStats? _statsFor(
    Question question,
    Map<int, QuestionStats> statsByQuestionId,
  ) {
    final int? id = question.id;
    return id == null ? null : statsByQuestionId[id];
  }

  /// Priority: questions with a recorded wrong answer and no mastery first,
  /// then never-attempted questions, then the remaining unmastered ones. Ties
  /// are broken by the oldest last attempt, then by row id for stability.
  int Function(Question, Question) _smartRetryComparator(
    Map<int, QuestionStats> statsByQuestionId,
  ) {
    return (Question a, Question b) {
      final int pa = _priority(_statsFor(a, statsByQuestionId));
      final int pb = _priority(_statsFor(b, statsByQuestionId));
      if (pa != pb) return pa.compareTo(pb);

      final DateTime? da = _statsFor(a, statsByQuestionId)?.lastAttemptedAt;
      final DateTime? db = _statsFor(b, statsByQuestionId)?.lastAttemptedAt;
      if (da != db) {
        // Never attempted (null) sorts before older attempts.
        if (da == null) return -1;
        if (db == null) return 1;
        return da.compareTo(db);
      }
      return (a.id ?? 0).compareTo(b.id ?? 0);
    };
  }

  int _priority(QuestionStats? stats) {
    if (stats == null) return 1; // never attempted
    if (stats.incorrectAttempts > 0) return 0; // needs the most practice
    return 2; // attempted correctly, still building a streak
  }
}
