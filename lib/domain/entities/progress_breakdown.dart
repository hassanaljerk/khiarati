/// The two independent learning mastery indicators of a bank, group or the
/// whole library.
///
/// * [mastered] / full mastery (darker indicator) — questions that reached the
///   configured mastery threshold.
/// * [initialMastery] / principle mastery (lighter indicator) — questions
///   answered correctly at least once. A mastered question is still counted
///   here because mastering it does not remove the earlier correct attempt.
///
/// The two indicators are **independent**: each is clamped against [total] on
/// its own and neither is calculated by subtracting the other. Both can reach
/// 100% at the same time. The combined mastery score is the arithmetic average
/// of the two percentages, never their sum:
///
///   combined = (fullMasteryPercent + principleMasteryPercent) / 2
///
/// Example: principle 60%, full 80% -> combined 70%.
/// Data is never redistributed between the two indicators.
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
    // Each indicator is clamped independently against total; mastering a
    // question must never reduce principle mastery and vice versa.
    final int safeMastered = mastered.clamp(0, safeTotal);
    final int safeInitial = initialMastery.clamp(0, safeTotal);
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

  /// Questions not yet fully mastered (pending full mastery).
  int get remaining => (total - mastered).clamp(0, total);

  bool get isEmpty => total == 0;

  /// 0..1 share of the bar occupied by mastered questions (dark segment).
  double get completedMasteryFraction => total == 0 ? 0 : mastered / total;

  /// 0..1 share of the light (principle) indicator: questions answered
  /// correctly at least once.
  double get initialMasteryFraction => total == 0 ? 0 : initialMastery / total;

  /// Alias for the lighter indicator (principle mastery), 0..1.
  double get principleMasteryFraction => initialMasteryFraction;

  /// Alias for the darker indicator (full mastery), 0..1.
  double get fullMasteryFraction => completedMasteryFraction;

  /// 0..1 share of questions not yet fully mastered.
  double get remainingFraction => total == 0 ? 0 : remaining / total;

  /// 0..100 full mastery percentage (darker indicator).
  double get completedMasteryPercent => completedMasteryFraction * 100;

  /// Alias for the darker indicator percentage.
  double get fullMasteryPercent => completedMasteryPercent;

  /// 0..100 principle mastery percentage (lighter indicator).
  double get initialMasteryPercent => initialMasteryFraction * 100;

  /// Alias for the lighter indicator percentage.
  double get principleMasteryPercent => initialMasteryPercent;

  /// Combined mastery score: arithmetic average of the two independent
  /// percentages, 0..100.
  double get overallPercent =>
      (completedMasteryPercent + initialMasteryPercent) / 2;

  /// Alias for [overallPercent].
  double get combinedMasteryPercent => overallPercent;

  /// Arithmetic average of the two independent fractions, 0..1.
  double get overallFraction =>
      (completedMasteryFraction + initialMasteryFraction) / 2;

  /// Alias for [overallFraction].
  double get combinedMasteryFraction => overallFraction;

  @override
  bool operator ==(Object other) =>
      other is ProgressBreakdown &&
      other.total == total &&
      other.mastered == mastered &&
      other.initialMastery == initialMastery;

  @override
  int get hashCode => Object.hash(total, mastered, initialMastery);
}
