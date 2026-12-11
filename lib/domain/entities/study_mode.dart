/// The kind of review session the student chooses.
///
/// The persistence layer only ever sees the enum's `name`; never reorder or
/// rename a value without a migration.
enum StudyMode {
  /// Questions never attempted, answered incorrectly, or not yet mastered.
  /// Mastered questions are excluded.
  smartRetry,

  /// Every question in the bank, including mastered ones.
  fullReview,

  /// Questions with at least one recorded incorrect attempt.
  wrongOnly,

  /// Every question, sequential or random.
  allQuestions,

  /// Only questions that are currently mastered.
  masteredOnly,

  /// Never attempted, or answered incorrectly at least once. Questions that
  /// have only ever been answered correctly are hidden, even when they are not
  /// mastered yet. Unlike [wrongOnly], never-attempted questions are included.
  needsPractice;

  /// Parses a stored/JSON value, falling back to [StudyMode.smartRetry].
  static StudyMode fromName(String? value) {
    for (final StudyMode mode in StudyMode.values) {
      if (mode.name == value) return mode;
    }
    return StudyMode.smartRetry;
  }
}
