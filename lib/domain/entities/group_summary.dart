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
  });

  final StudyGroup group;

  /// The ids of the questions currently in the group, in group order. Used to
  /// launch a group-only study session.
  final List<int> questionIds;

  final int total;
  final int attempted;
  final int mastered;

  int get unattempted => (total - attempted).clamp(0, total);

  /// Attempted at least once but not yet mastered.
  int get inProgress => (attempted - mastered).clamp(0, total);

  /// Mastered share of the group's questions, 0..1.
  double get masteryRate => total == 0 ? 0 : mastered / total;

  /// Share of the group reviewed at least once, 0..1.
  double get coverage => total == 0 ? 0 : attempted / total;

  bool get isEmpty => total == 0;
}
