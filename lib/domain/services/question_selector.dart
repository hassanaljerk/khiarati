import 'dart:math';

import '../entities/question.dart';
import '../entities/question_stats.dart';
import '../entities/question_type.dart';
import '../entities/study_mode.dart';
import 'smart_review.dart';

/// Chooses which questions a session contains, for a given [StudyMode].
///
/// Pure and deterministic (given a [Random] seed), so the filtering rules of
/// every mode are covered by unit tests rather than by reading a widget.
class QuestionSelector {
  const QuestionSelector({SmartReview smartReview = const SmartReview()})
      : _smartReview = smartReview;

  final SmartReview _smartReview;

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
        .where(
          (Question q) =>
              !q.isDeleted &&
              q.type == QuestionType.mcq &&
              _include(q, statsByQuestionId, mode),
        )
        .toList();

    if (randomOrder) {
      filtered.shuffle(random ?? Random());
    } else if (mode == StudyMode.smartRetry ||
        mode == StudyMode.needsPractice) {
      return _smartReview.order(
        questions: filtered,
        statsByQuestionId: statsByQuestionId,
      );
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
}
