/// A saved timed-exam attempt. Exams are stored separately from ordinary
/// practice attempts so examining never alters practice mastery history.
class ExamRecord {
  const ExamRecord({
    this.id,
    this.bankId,
    required this.bankTitle,
    required this.subjectScope,
    required this.totalQuestions,
    required this.correctCount,
    required this.answeredCount,
    required this.durationSeconds,
    required this.startedAt,
    required this.finishedAt,
  });

  final int? id;
  final int? bankId;
  final String bankTitle;
  final String subjectScope;
  final int totalQuestions;
  final int correctCount;
  final int answeredCount;
  final int durationSeconds;
  final DateTime startedAt;
  final DateTime finishedAt;

  double get accuracy =>
      totalQuestions == 0 ? 0 : correctCount / totalQuestions;
}

/// One question outcome inside a saved exam, with snapshots so history stays
/// meaningful even if the question is later edited or soft-deleted.
class ExamQuestionRecord {
  const ExamQuestionRecord({
    required this.questionId,
    required this.questionText,
    required this.topic,
    required this.selectedIndex,
    required this.correctIndex,
    required this.isCorrect,
    required this.position,
  });

  final int? questionId;
  final String questionText;
  final String topic;
  final int? selectedIndex;
  final int correctIndex;
  final bool isCorrect;
  final int position;
}
