/// A simple, documented spaced-review schedule (not a claim of scientific
/// validation): mistakes and new questions are due immediately; questions
/// answered correctly are revisited after a fixed interval ladder based on
/// their consecutive-correct streak. Mastered questions are excluded from
/// daily review (available through Mastered / Full Review).
class SpacedRepetition {
  const SpacedRepetition();

  /// Days until the next review, indexed by consecutive correct answers.
  static const List<int> intervalsDays = <int>[0, 1, 3, 7, 14, 30];

  int intervalDaysFor(int consecutiveCorrect) {
    if (consecutiveCorrect <= 0) return 0;
    final int index = consecutiveCorrect.clamp(0, intervalsDays.length - 1);
    return intervalsDays[index];
  }

  /// Whether a question is due for review at [now]. Never-attempted or
  /// incorrect questions are always due; mastered questions are not.
  bool isDue({
    required bool isMastered,
    required int consecutiveCorrect,
    required int incorrectAttempts,
    DateTime? lastAttemptedAt,
    DateTime? now,
  }) {
    if (isMastered) return false;
    if (lastAttemptedAt == null || incorrectAttempts > 0) return true;
    final int interval = intervalDaysFor(consecutiveCorrect);
    if (interval == 0) return true;
    final DateTime moment = now ?? DateTime.now();
    return !moment.isBefore(lastAttemptedAt.add(Duration(days: interval)));
  }
}
