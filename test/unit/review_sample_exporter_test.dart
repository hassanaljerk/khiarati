import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:khiarati/domain/entities/question.dart';
import 'package:khiarati/domain/entities/question_type.dart';
import 'package:khiarati/domain/services/review_sample_exporter.dart';

void main() {
  test('exports at most 30 review questions with traceability fields', () {
    final List<Question> questions = <Question>[
      for (int i = 1; i <= 35; i++)
        Question(
          id: i,
          bankId: 1,
          externalId: 'op-p1-i$i',
          text: 'Question $i?',
          options: const <QuestionOption>[
            QuestionOption(position: 0, text: 'A'),
            QuestionOption(position: 1, text: 'B'),
          ],
          correctAnswerIndex: 0,
          explanation: 'Explanation $i',
          answerText: 'A',
        ),
      const Question(
        id: 99,
        bankId: 1,
        externalId: 'deleted',
        text: 'Deleted?',
        isDeleted: true,
      ),
    ];
    final String json = ReviewSampleExporter.buildJson(
      questions: questions,
      bankTitle: 'Biology',
      exportedAt: DateTime.utc(2026, 12, 31),
    );
    final Map<String, Object?> decoded =
        (jsonDecode(json) as Map).cast<String, Object?>();
    expect(decoded['bank'], 'Biology');
    expect(decoded['count'], 30);
    final List<Object?> exported = decoded['questions']! as List<Object?>;
    expect(exported, hasLength(30));
    final Map<String, Object?> first =
        (exported.first! as Map).cast<String, Object?>();
    expect(first['externalId'], 'op-p1-i1');
    expect(first['question'], 'Question 1?');
    expect(first['correctAnswer'], 'A');
    expect(first['explanation'], 'Explanation 1');
    expect(
      exported.any(
          (Object? item) => item is Map && item['externalId'] == 'deleted'),
      isFalse,
    );
  });

  test('keeps answer-based question types and empty options safely', () {
    final String json = ReviewSampleExporter.buildJson(
      questions: const <Question>[
        Question(
          bankId: 1,
          externalId: 'fill-1',
          text: 'The capital is ____.',
          answerText: 'Paris',
          type: QuestionType.fillBlank,
        ),
      ],
      bankTitle: 'Geography',
      exportedAt: DateTime.utc(2026, 12, 31),
    );
    final Map<String, Object?> decoded =
        (jsonDecode(json) as Map).cast<String, Object?>();
    final Map<String, Object?> question =
        ((decoded['questions']! as List<Object?>).first! as Map)
            .cast<String, Object?>();
    expect(question['type'], 'fillBlank');
    expect(question['options'], isEmpty);
    expect(question['correctAnswer'], 'Paris');
  });
}
