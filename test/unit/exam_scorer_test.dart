import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/domain/entities/question.dart';
import 'package:khiarati/domain/services/exam_scorer.dart';

Question _q(int id, {String topic = ''}) {
  return Question(
    id: id,
    bankId: 1,
    externalId: 'q$id',
    text: 'Question $id',
    topic: topic,
    options: const <QuestionOption>[
      QuestionOption(position: 0, text: 'A'),
      QuestionOption(position: 1, text: 'B'),
    ],
    correctAnswerIndex: 1,
  );
}

void main() {
  const ExamScorer scorer = ExamScorer();

  test('scores answered, wrong and unanswered questions', () {
    final ExamResult result = scorer.score(
      questions: <Question>[_q(1), _q(2), _q(3), _q(4)],
      answers: <int, int>{1: 1, 2: 0, 3: 1},
    );
    expect(result.totalQuestions, 4);
    expect(result.answeredCount, 3);
    expect(result.correctCount, 2);
    expect(result.wrongCount, 1);
    expect(result.unansweredCount, 1);
    expect(result.accuracy, closeTo(0.5, 0.0001));
    expect(result.wrongQuestions.map((Question q) => q.id), <int>[2, 4]);
  });

  test('empty exam is safe', () {
    final ExamResult result = scorer
        .score(questions: const <Question>[], answers: const <int, int>{});
    expect(result.totalQuestions, 0);
    expect(result.accuracy, 0);
    expect(result.byTopic, isEmpty);
  });

  test('groups by topic and falls back to the subject name', () {
    final ExamResult result = scorer.score(
      questions: <Question>[
        _q(1, topic: 'Atoms'),
        _q(2, topic: 'Atoms'),
        _q(3),
      ],
      answers: <int, int>{1: 1, 2: 0, 3: 1},
      fallbackTopic: 'Chemistry',
    );
    expect(result.byTopic.length, 2);
    final ExamTopicResult atoms =
        result.byTopic.firstWhere((ExamTopicResult t) => t.topic == 'Atoms');
    expect(atoms.total, 2);
    expect(atoms.correct, 1);
    expect(atoms.wrong, 1);
    expect(atoms.accuracy, closeTo(0.5, 0.0001));
    final ExamTopicResult chemistry = result.byTopic
        .firstWhere((ExamTopicResult t) => t.topic == 'Chemistry');
    expect(chemistry.total, 1);
    expect(chemistry.correct, 1);
    expect(chemistry.accuracy, 1);
    // Higher accuracy topics sort first.
    expect(result.byTopic.first.topic, 'Chemistry');
  });
}
