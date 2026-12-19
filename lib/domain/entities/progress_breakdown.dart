/// The two-part learning progress of a bank, group or the whole library.
///
/// * [mastered] — questions that reached the configured mastery threshold.
/// * [initialMastery] — questions answered correctly at least once but not yet
///   mastered. A mastered question is never counted here as well.
///
/// The visual bar is the actual distribution of questions: [mastered] dark,
/// [initialMastery] light and [remaining] unfilled. The overall progress
/// figure is a separate number and is the **arithmetic average** of the two
/// individual percentages, never their sum:
///
///   overall = (completedMasteryPercent + initialMasteryPercent) / 2
///
/// With 45 mastered and 25 initially mastered out of 100:
/// completed = 45%, initial = 25%, overall = (45 + 25) / 2 = 35%.
class ProgressBreakdown {
  const ProgressBreakdown({
    required this.total,
    required this.mastered,
    required this.initialMastery,
  });

  /// Builds a breakdown from raw counts, clamping inconsistent or negative
  /// values so an empty or partially loaded bank can never overflow.
  factory ProgressBreakdown.fromCounts({
    required int total,
    required int mastered,
    required int initialMastery,
  }) {
    final int safeTotal = total < 0 ? 0 : total;
    final int safeMastered = mastered.clamp(0, safeTotal);
    // A mastered question must never be counted again in initial mastery.
    final int safeInitial = initialMastery.clamp(0, safeTotal - safeMastered);
    return ProgressBreakdown(
      total: safeTotal,
      mastered: safeMastered,
      initialMastery: safeInitial,
    );
  }

  static const ProgressBreakdown empty =
      ProgressBreakdown(total: 0, mastered: 0, initialMastery: 0);

  final int total;
  final int mastered;
  final int initialMastery;

  /// Questions that have not been answered correctly yet.
  int get remaining => (total - mastered - initialMastery).clamp(0, total);

  bool get isEmpty => total == 0;

  /// 0..1 share of the bar occupied by mastered questions (dark segment).
  double get completedMasteryFraction => total == 0 ? 0 : mastered / total;

  /// 0..1 share of the bar occupied by initial mastery (light segment).
  double get initialMasteryFraction => total == 0 ? 0 : initialMastery / total;

  /// 0..1 share of the remaining, unfilled questions.
  double get remainingFraction => total == 0 ? 0 : remaining / total;

  /// 0..100 completed mastery percentage.
  double get completedMasteryPercent => completedMasteryFraction * 100;

  /// 0..100 initial mastery percentage.
  double get initialMasteryPercent => initialMasteryFraction * 100;

  /// Arithmetic average of the two individual percentages, 0..100.
  double get overallPercent =>
      (completedMasteryPercent + initialMasteryPercent) / 2;

  /// Arithmetic average of the two individual fractions, 0..1.
  double get overallFraction =>
      (completedMasteryFraction + initialMasteryFraction) / 2;

  @override
  bool operator ==(Object other) =>
      other is ProgressBreakdown &&
      other.total == total &&
      other.mastered == mastered &&
      other.initialMastery == initialMastery;

  @override
  int get hashCode => Object.hash(total, mastered, initialMastery);
}
