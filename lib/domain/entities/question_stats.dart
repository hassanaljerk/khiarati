/// The persistent, per-question learning history.
///
/// This record is the students' work and is never deleted because a bank was
/// re-imported, a question text changed, or the mastery threshold moved. It is
/// only ever merged forward by [LearningEngine].
class QuestionStats {
  const QuestionStats({
    required this.questionId,
    this.totalAttempts = 0,
    this.correctAttempts = 0,
    this.incorrectAttempts = 0,
    this.consecutiveCorrect = 0,
    this.consecutiveIncorrect = 0,
    this.isMastered = false,
    this.lastAttemptedAt,
    this.lastSelectedIndex,
    this.firstAttemptedAt,
  });

  /// A brand-new history for a question that has never been answered.
  const QuestionStats.empty(this.questionId)
      : totalAttempts = 0,
        correctAttempts = 0,
        incorrectAttempts = 0,
        consecutiveCorrect = 0,
        consecutiveIncorrect = 0,
        isMastered = false,
        lastAttemptedAt = null,
        lastSelectedIndex = null,
        firstAttemptedAt = null;

  final int questionId;
  final int totalAttempts;
  final int correctAttempts;
  final int incorrectAttempts;

  /// Current streak of correct answers. Reset to 0 on any wrong answer.
  final int consecutiveCorrect;

  /// Current streak of wrong answers. Reset to 0 on any correct answer.
  final int consecutiveIncorrect;

  /// Whether the question has met the mastery threshold most recently.
  /// Revoked immediately when answered incorrectly in any updating mode.
  final bool isMastered;

  final DateTime? lastAttemptedAt;
  final int? lastSelectedIndex;
  final DateTime? firstAttemptedAt;

  bool get hasBeenAttempted => totalAttempts > 0;

  /// Accuracy in the range 0..1, or null when never attempted.
  double? get accuracy =>
      totalAttempts == 0 ? null : correctAttempts / totalAttempts;

  QuestionStats copyWith({
    int? totalAttempts,
    int? correctAttempts,
    int? incorrectAttempts,
    int? consecutiveCorrect,
    int? consecutiveIncorrect,
    bool? isMastered,
    DateTime? lastAttemptedAt,
    int? lastSelectedIndex,
    DateTime? firstAttemptedAt,
  }) {
    return QuestionStats(
      questionId: questionId,
      totalAttempts: totalAttempts ?? this.totalAttempts,
      correctAttempts: correctAttempts ?? this.correctAttempts,
      incorrectAttempts: incorrectAttempts ?? this.incorrectAttempts,
      consecutiveCorrect: consecutiveCorrect ?? this.consecutiveCorrect,
      consecutiveIncorrect: consecutiveIncorrect ?? this.consecutiveIncorrect,
      isMastered: isMastered ?? this.isMastered,
      lastAttemptedAt: lastAttemptedAt ?? this.lastAttemptedAt,
      lastSelectedIndex: lastSelectedIndex ?? this.lastSelectedIndex,
      firstAttemptedAt: firstAttemptedAt ?? this.firstAttemptedAt,
    );
  }
}
