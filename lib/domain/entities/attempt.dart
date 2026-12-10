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

  final int? id;
  final int questionId;
  final int selectedIndex;
  final bool isCorrect;
  final DateTime attemptedAt;
}
