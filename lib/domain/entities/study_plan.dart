import 'progress_breakdown.dart';
import 'question.dart';
import 'question_stats.dart';
import 'study_mode.dart';

/// A bank's questions, their histories and the size of each review mode.
///
/// Computed once per bank so the mode picker can show real counts without the
/// UI re-running the selection logic six times.
class StudyPlan {
  const StudyPlan({
    required this.questions,
    required this.statsByQuestionId,
    required this.counts,
  });

  final List<Question> questions;
  final Map<int, QuestionStats> statsByQuestionId;
  final Map<StudyMode, int> counts;

  int get total => questions.length;

  int get mastered {
    int value = 0;
    for (final QuestionStats stats in statsByQuestionId.values) {
      if (stats.isMastered) value++;
    }
    return value;
  }

  /// Questions answered correctly at least once (principle mastery). This is
  /// independent of full mastery: mastering a question does not remove it.
  int get initialMastery {
    int value = 0;
    for (final QuestionStats stats in statsByQuestionId.values) {
      if (stats.correctAttempts > 0) value++;
    }
    return value;
  }

  ProgressBreakdown get progressBreakdown => ProgressBreakdown.fromCounts(
        total: total,
        mastered: mastered,
        initialMastery: initialMastery,
      );

  /// Combined mastery, 0..1: arithmetic average of full and principle rates.
  double get progress => progressBreakdown.overallFraction;

  int countFor(StudyMode mode) => counts[mode] ?? 0;
}
