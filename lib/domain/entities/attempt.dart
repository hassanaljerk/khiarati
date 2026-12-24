/// One recorded answer. Attempts are append-only and never edited, so the full
/// answer history survives even as the aggregate [QuestionStats] moves forward.
class Attempt {
  const Attempt({
    this.id,
    required this.questionId,
    required this.selectedIndex,
    required this.isCorrect,
    required this.attemptedAt,
  });

  /// Sentinel stored in [selectedIndex] when a re-import changed the option
  /// list so the historical choice can no longer be mapped to a current option
  /// reliably. The attempt itself and its correctness remain untouched.
  static const int unknownSelectedIndex = -1;

  final int? id;
  final int questionId;
  final int selectedIndex;
  final bool isCorrect;
  final DateTime attemptedAt;

  bool get hasKnownSelectedIndex => selectedIndex >= 0;
}
