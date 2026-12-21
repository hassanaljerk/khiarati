/// Exam readiness and mastery figures derived only from stored learning
/// history. Pure so the formula is testable and never duplicated in a widget.
///
/// * [masteryRate] — mastered / total questions.
/// * [coverage] — attempted / total questions.
/// * [accuracy] — correct attempts / all attempts.
/// * [readiness] — 0.5 * masteryRate + 0.25 * coverage + 0.25 * accuracy.
///
/// An empty library reports 0 for every figure.
class ReadinessMetrics {
  const ReadinessMetrics({
    required this.masteryRate,
    required this.coverage,
    required this.accuracy,
    required this.readiness,
  });

  final double masteryRate;
  final double coverage;
  final double accuracy;
  final double readiness;
}

class ReadinessCalculator {
  const ReadinessCalculator();

  ReadinessMetrics compute({
    required int totalQuestions,
    required int masteredQuestions,
    required int attemptedQuestions,
    required int totalAttempts,
    required int correctAttempts,
  }) {
    if (totalQuestions <= 0) {
      return const ReadinessMetrics(
        masteryRate: 0,
        coverage: 0,
        accuracy: 0,
        readiness: 0,
      );
    }
    final double mastery =
        (masteredQuestions.clamp(0, totalQuestions)) / totalQuestions;
    final double coverage =
        (attemptedQuestions.clamp(0, totalQuestions)) / totalQuestions;
    final double accuracy = totalAttempts <= 0
        ? 0
        : (correctAttempts.clamp(0, totalAttempts)) / totalAttempts;
    final double readiness =
        (0.5 * mastery + 0.25 * coverage + 0.25 * accuracy).clamp(0, 1);
    return ReadinessMetrics(
      masteryRate: mastery,
      coverage: coverage,
      accuracy: accuracy,
      readiness: readiness,
    );
  }
}
