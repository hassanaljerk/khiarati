import '../entities/question.dart';

/// One question's outcome in a timed exam.
class ExamQuestionResult {
  const ExamQuestionResult({
    required this.question,
    required this.selectedIndex,
  });

  final Question question;

  /// Display index chosen by the student, or null when left unanswered.
  final int? selectedIndex;

  bool get answered => selectedIndex != null;

  bool get correct =>
      selectedIndex != null && selectedIndex == question.correctAnswerIndex;
}

/// Score for one topic (or the whole subject when questions have no topic).
class ExamTopicResult {
  const ExamTopicResult({
    required this.topic,
    required this.total,
    required this.correct,
  });

  final String topic;
  final int total;
  final int correct;

  int get wrong => (total - correct).clamp(0, total);

  double get accuracy => total == 0 ? 0 : correct / total;
}

/// The complete, pure outcome of a timed exam. Computed from stored answers
/// only; nothing here is persisted or modifies learning history by itself.
class ExamResult {
  const ExamResult({
    required this.totalQuestions,
    required this.correctCount,
    required this.answeredCount,
    required this.byTopic,
    required this.results,
  });

  final int totalQuestions;
  final int correctCount;
  final int answeredCount;
  final List<ExamTopicResult> byTopic;
  final List<ExamQuestionResult> results;

  int get wrongCount => (answeredCount - correctCount).clamp(0, answeredCount);

  int get unansweredCount =>
      (totalQuestions - answeredCount).clamp(0, totalQuestions);

  /// Correct answers divided by all exam questions (unanswered are wrong).
  double get accuracy =>
      totalQuestions == 0 ? 0 : correctCount / totalQuestions;

  List<Question> get wrongQuestions => <Question>[
        for (final ExamQuestionResult result in results)
          if (!result.correct) result.question,
      ];
}

/// Pure scoring rules for timed exams.
class ExamScorer {
  const ExamScorer();

  /// [answers] maps question id to the display option index chosen. Questions
  /// without an answer count as wrong in the total score.
  ExamResult score({
    required List<Question> questions,
    required Map<int, int> answers,
    String fallbackTopic = '',
  }) {
    final List<ExamQuestionResult> results = <ExamQuestionResult>[];
    final Map<String, List<ExamQuestionResult>> grouped =
        <String, List<ExamQuestionResult>>{};

    int correct = 0;
    int answered = 0;
    for (final Question question in questions) {
      final int? id = question.id;
      final int? selected = id == null ? null : answers[id];
      final ExamQuestionResult result = ExamQuestionResult(
        question: question,
        selectedIndex: selected,
      );
      results.add(result);
      if (result.answered) answered++;
      if (result.correct) correct++;
      final String topic = question.topic.trim().isNotEmpty
          ? question.topic.trim()
          : (fallbackTopic.trim().isNotEmpty
              ? fallbackTopic.trim()
              : 'General');
      grouped.putIfAbsent(topic, () => <ExamQuestionResult>[]).add(result);
    }

    final List<ExamTopicResult> byTopic = <ExamTopicResult>[
      for (final MapEntry<String, List<ExamQuestionResult>> entry
          in grouped.entries)
        ExamTopicResult(
          topic: entry.key,
          total: entry.value.length,
          correct:
              entry.value.where((ExamQuestionResult r) => r.correct).length,
        ),
    ]..sort((ExamTopicResult a, ExamTopicResult b) {
        final int byAccuracy = b.accuracy.compareTo(a.accuracy);
        if (byAccuracy != 0) return byAccuracy;
        return a.topic.compareTo(b.topic);
      });

    return ExamResult(
      totalQuestions: questions.length,
      correctCount: correct,
      answeredCount: answered,
      byTopic: byTopic,
      results: results,
    );
  }
}
