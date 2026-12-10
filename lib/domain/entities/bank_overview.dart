/// A question bank together with the counters the bank list and home screen
/// need, computed in one SQL pass rather than N+1 queries.
class BankOverview {
  const BankOverview({
    required this.bankId,
    required this.title,
    required this.language,
    required this.totalQuestions,
    required this.masteredQuestions,
    required this.attemptedQuestions,
    required this.updatedAt,
  });

  final int bankId;
  final String title;
  final String language;
  final int totalQuestions;
  final int masteredQuestions;
  final int attemptedQuestions;
  final DateTime updatedAt;

  int get remainingQuestions =>
      (totalQuestions - masteredQuestions).clamp(0, totalQuestions);

  /// 0..1, zero when the bank is empty.
  double get progress =>
      totalQuestions == 0 ? 0 : masteredQuestions / totalQuestions;
}
