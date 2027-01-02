import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/domain/entities/ai_generated_question.dart';
import 'package:khiarati/domain/entities/ai_generation_request.dart';
import 'package:khiarati/domain/entities/ai_question_type.dart';
import 'package:khiarati/domain/entities/question_difficulty.dart';
import 'package:khiarati/domain/services/ai_generated_questions_parser.dart';

void main() {
  const AiGeneratedQuestionsParser parser = AiGeneratedQuestionsParser();

  AiGenerationRequest request(AiQuestionType type) => AiGenerationRequest(
        materialId: 1,
        materialTitle: 'Biology',
        questionType: type,
        questionCount: 5,
        difficulty: QuestionDifficulty.medium,
        outputLanguage: 'en',
        lectureTitle: 'Cells',
        sourceKind: 'text',
        sourceText: 'The cell is the basic unit of life.',
      );

  String json(List<Map<String, Object?>> questions) =>
      jsonEncode(<String, Object?>{'questions': questions});

  test('parses a balanced four-option multiple-choice batch', () {
    final AiBatchParseResult result = parser.parse(
      raw: json(<Map<String, Object?>>[
        <String, Object?>{
          'question': 'Which organelle produces most ATP?',
          'options': <String>[
            'Nucleus',
            'Ribosome',
            'Mitochondrion',
            'Vacuole'
          ],
          'correct_answer': 'Mitochondrion',
          'explanation': 'Mitochondria generate ATP.',
          'learning_objective': 'Identify the energy organelle',
        },
      ]),
      request: request(AiQuestionType.multipleChoice),
    );
    expect(result.issues, isEmpty);
    expect(result.questions.length, 1);
    final AiGeneratedQuestion q = result.questions.single;
    expect(q.options.length, 4);
    expect(q.correctAnswerIndex, 2);
    expect(q.correctAnswer, 'Mitochondrion');
    expect(q.learningObjective, 'Identify the energy organelle');
  });

  test('rejects MCQ with wrong option count, mismatch or length imbalance', () {
    final AiBatchParseResult three = parser.parse(
      raw: json(<Map<String, Object?>>[
        <String, Object?>{
          'question': 'Q?',
          'options': <String>['A1', 'B1', 'C1'],
          'correct_answer': 'A1',
          'learning_objective': 'x',
        },
      ]),
      request: request(AiQuestionType.multipleChoice),
    );
    expect(three.questions, isEmpty);
    expect(three.issues.single, contains('exactly four'));

    final AiBatchParseResult mismatch = parser.parse(
      raw: json(<Map<String, Object?>>[
        <String, Object?>{
          'question': 'Q?',
          'options': <String>['Alpha', 'Beta', 'Gamma', 'Delta'],
          'correct_answer': 'Omega',
          'learning_objective': 'x',
        },
      ]),
      request: request(AiQuestionType.multipleChoice),
    );
    expect(mismatch.questions, isEmpty);
    expect(mismatch.issues.single, contains('exactly match'));

    final AiBatchParseResult imbalance = parser.parse(
      raw: json(<Map<String, Object?>>[
        <String, Object?>{
          'question': 'Q?',
          'options': <String>[
            'Short',
            'Tiny',
            'Small',
            'A very long answer option that reveals itself',
          ],
          'correct_answer': 'Short',
          'learning_objective': 'x',
        },
      ]),
      request: request(AiQuestionType.multipleChoice),
    );
    expect(imbalance.questions, isEmpty);
    expect(imbalance.issues.single, contains('not similar in length'));
  });

  test('parses True or False and normalizes canonical options', () {
    final AiBatchParseResult result = parser.parse(
      raw: json(<Map<String, Object?>>[
        <String, Object?>{
          'question': 'The cell is the basic unit of life.',
          'correct_answer': 'True',
          'explanation': 'This is stated in the source.',
          'learning_objective': 'Cell definition',
        },
        <String, Object?>{
          'question': 'Plants have no cell wall.',
          'correct_answer': 'False',
          'explanation': 'Plants have cell walls.',
          'learning_objective': 'Plant cell structure',
        },
      ]),
      request: request(AiQuestionType.trueFalse),
    );
    expect(result.issues, isEmpty);
    expect(result.questions.length, 2);
    expect(result.questions.first.options, <String>['True', 'False']);
    expect(result.questions.first.correctAnswerIndex, 0);
    expect(result.questions.last.correctAnswerIndex, 1);
  });

  test('parses fill-in-the-blank, question-answer and definitions', () {
    final AiBatchParseResult fill = parser.parse(
      raw: json(<Map<String, Object?>>[
        <String, Object?>{
          'question': 'The basic unit of life is the ______.',
          'correct_answer': 'cell',
          'accepted_answers': <String>['the cell'],
          'learning_objective': 'Cell definition',
        },
      ]),
      request: request(AiQuestionType.fillBlank),
    );
    expect(fill.issues, isEmpty);
    expect(fill.questions.single.acceptedAnswers, <String>['the cell']);
    expect(fill.questions.single.options, isEmpty);

    final AiBatchParseResult qa = parser.parse(
      raw: json(<Map<String, Object?>>[
        <String, Object?>{
          'question': 'What is the basic unit of life?',
          'correct_answer': 'The cell',
          'learning_objective': 'Cell definition',
        },
      ]),
      request: request(AiQuestionType.questionAnswer),
    );
    expect(qa.issues, isEmpty);
    expect(qa.questions.single.answerText, 'The cell');

    final AiBatchParseResult defs = parser.parse(
      raw: json(<Map<String, Object?>>[
        <String, Object?>{
          'question': 'Define the following term: cell',
          'term': 'Cell',
          'correct_answer': 'The basic structural unit of life.',
          'learning_objective': 'Cell definition',
        },
      ]),
      request: request(AiQuestionType.definitions),
    );
    expect(defs.issues, isEmpty);
    expect(defs.questions.single.term, 'Cell');
  });

  test('parses translation writing and understanding analysis', () {
    final AiBatchParseResult writing = parser.parse(
      raw: json(<Map<String, Object?>>[
        <String, Object?>{
          'question': 'ما المصطلح الإنجليزي الموجود حرفيًا في النص؟',
          'source_language': 'ar',
          'target_language': 'en',
          'correct_answer': 'cell',
          'accepted_answers': <String>['cell'],
          'learning_objective': 'Extract a literal English term',
        },
      ]),
      request: request(AiQuestionType.translationWriting),
    );
    expect(writing.issues, isEmpty);
    expect(writing.questions.single.sourceLanguage, 'ar');
    expect(writing.questions.single.targetLanguage, 'en');

    final AiBatchParseResult analysis = parser.parse(
      raw: json(<Map<String, Object?>>[
        <String, Object?>{
          'question': 'Why is the cell considered the basic unit of life?',
          'correct_answer': 'Because all living organisms are made of cells.',
          'explanation': 'The source states this directly.',
          'learning_objective': 'Explain cell importance',
        },
      ]),
      request: request(AiQuestionType.understandingAnalysis),
    );
    expect(analysis.issues, isEmpty);
    expect(analysis.questions.single.explanation, contains('source'));
  });

  test('True/False accepts localized truth words, punctuation and booleans',
      () {
    final AiBatchParseResult result = parser.parse(
      raw: json(<Map<String, Object?>>[
        <String, Object?>{
          'question': 'العبارة الأولى صحيحة.',
          'correct_answer': 'صحيحة.',
          'explanation': 'النص يذكر ذلك.',
          'learning_objective': 'فهم العبارة',
        },
        <String, Object?>{
          'question': 'العبارة الثانية خاطئة.',
          'correct_answer': 'خاطئة!',
          'explanation': 'التصحيح مذكور في النص.',
          'learning_objective': 'تصحيح الخطأ',
        },
        <String, Object?>{
          'question': 'Statement three is true.',
          'correct_answer': true,
          'explanation': 'The source states it.',
          'learning_objective': 'Recall',
        },
        <String, Object?>{
          'question': 'Statement four is false.',
          'correct_answer': false,
          'explanation': 'The source contradicts it.',
          'learning_objective': 'Recall',
        },
      ]),
      request: request(AiQuestionType.trueFalse),
    );
    expect(result.issues, isEmpty);
    expect(result.questions, hasLength(4));
    expect(
      result.questions.map((AiGeneratedQuestion q) => q.correctAnswerIndex),
      <int>[0, 1, 0, 1],
    );
  });

  test('English terminology matches source across wrapping and case variants',
      () {
    final AiBatchParseResult result = parser.parse(
      raw: json(<Map<String, Object?>>[
        <String, Object?>{
          'question': 'ما المصطلح الإنجليزي؟',
          'source_language': 'ar',
          'target_language': 'en',
          'correct_answer': 'cell membrane',
          'accepted_answers': <String>['Cell Membrane'],
          'learning_objective': 'Term extraction',
        },
      ]),
      request: const AiGenerationRequest(
        materialId: 1,
        materialTitle: 'Biology',
        questionType: AiQuestionType.translationWriting,
        questionCount: 5,
        difficulty: QuestionDifficulty.medium,
        outputLanguage: 'ar',
        lectureTitle: 'Cells',
        sourceKind: 'text',
        sourceText: 'تستخدم الخلية Cell\nMembrane في تنظيم الدخول.',
      ),
    );
    expect(result.issues, isEmpty);
    expect(result.questions.single.correctAnswer, 'cell membrane');
  });

  test('invalid JSON and missing answers are reported, never invented', () {
    final AiBatchParseResult badJson = parser.parse(
      raw: 'not json',
      request: request(AiQuestionType.questionAnswer),
    );
    expect(badJson.questions, isEmpty);
    expect(badJson.issues.single, contains('not valid JSON'));

    final AiBatchParseResult missing = parser.parse(
      raw: json(<Map<String, Object?>>[
        <String, Object?>{'question': 'Q?', 'learning_objective': 'x'},
      ]),
      request: request(AiQuestionType.questionAnswer),
    );
    expect(missing.questions, isEmpty);
    expect(missing.issues.single, contains('no correct answer'));
  });
}
