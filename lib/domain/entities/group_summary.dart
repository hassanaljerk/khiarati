import 'progress_breakdown.dart';
import 'study_group.dart';

/// A study group together with the figures its card shows.
///
/// All counts are derived from the group's question ids and the *existing*
/// per-question learning history — no progress is stored on the group itself,
/// so a question shared by two groups reports one, consistent history.
class GroupSummary {
  const GroupSummary({
    required this.group,
    required this.questionIds,
    required this.total,
    required this.attempted,
    required this.mastered,
    this.initialMastery = 0,
  });

  final StudyGroup group;

  /// The ids of the questions currently in the group, in group order. Used to
  /// launch a group-only study session.
  final List<int> questionIds;

  final int total;
  final int attempted;
  final int mastered;

  /// Questions in the group answered correctly at least once (principle
  /// mastery), independent of full mastery.
  final int initialMastery;

  int get unattempted => (total - attempted).clamp(0, total);

  /// Attempted at least once but not yet mastered.
  int get inProgress => (attempted - mastered).clamp(0, total);

  /// Two independent mastery indicators and their arithmetic-average combined
  /// mastery score.
  ProgressBreakdown get progressBreakdown => ProgressBreakdown.fromCounts(
        total: total,
        mastered: mastered,
        initialMastery: initialMastery,
      );

  /// Full mastery share of the group's questions, 0..1.
  double get masteryRate => progressBreakdown.fullMasteryFraction;

  /// Principle mastery share of the group's questions, 0..1.
  double get initialMasteryRate => progressBreakdown.principleMasteryFraction;

  /// Combined mastery, 0..1: arithmetic average of the two mastery rates.
  double get progress => progressBreakdown.combinedMasteryFraction;

  /// Share of the group reviewed at least once, 0..1.
  double get coverage => total == 0 ? 0 : attempted / total;

  bool get isEmpty => total == 0;
}
