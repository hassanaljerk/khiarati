import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/domain/entities/ai_generated_question.dart';
import 'package:khiarati/domain/entities/ai_question_type.dart';
import 'package:khiarati/domain/entities/knowledge_map.dart';
import 'package:khiarati/domain/entities/question_difficulty.dart';
import 'package:khiarati/domain/services/question_verifier.dart';

KnowledgeItem _item() => const KnowledgeItem(
      id: 'p1-i1',
      kind: 'definition',
      statement: 'A cell is the basic unit of life.',
      quote: 'الخلية وحدة بناء الكائن الحي.',
      importance: 5,
      page: 1,
    );

AiGeneratedQuestion _mcq() => const AiGeneratedQuestion(
      question: 'What is the basic unit of life?',
      correctAnswer: 'Cell',
      options: <String>['Cell', 'Tissue', 'Organ', 'System'],
      correctAnswerIndex: 0,
      explanation: 'The source states the cell is the basic unit.',
      learningObjective: 'Identify the cell',
      questionType: AiQuestionType.multipleChoice,
      difficulty: QuestionDifficulty.medium,
      sourceItemId: 'p1-i1',
    );

void main() {
  const QuestionVerifier verifier = QuestionVerifier();

  test('verification prompt omits marked answer and explanation', () {
    final String prompt = QuestionVerifier.buildPrompt(<VerificationQuestion>[
      VerificationQuestion(
        questionId: 'p1-i1',
        question: _mcq().question,
        options: _mcq().options,
        sourceItem: _item(),
      ),
    ]);
    expect(prompt, contains('INDEPENDENT QUESTION VERIFICATION'));
    expect(prompt, contains('What is the basic unit of life?'));
    expect(prompt, contains('Cell'));
    expect(prompt, contains('Tissue'));
    expect(prompt, contains('Source item:'));
    expect(prompt, contains('الخلية وحدة بناء الكائن الحي.'));
    expect(prompt, isNot(contains('correct answer is')));
    expect(prompt, isNot(contains('explanation')));
    expect(prompt, contains('multipleCorrect'));
    expect(prompt, contains('sourceSupports'));
  });

  test('parses checks strictly and rejects unknown or duplicate ids', () {
    final VerificationParseResult valid = QuestionVerifier.parse(
      jsonEncode(<String, Object?>{
        'checks': <Object?>[
          <String, Object?>{
            'questionId': 'p1-i1',
            'answer': 'Cell',
            'multipleCorrect': false,
            'sourceSupports': true,
            'reason': '',
          },
        ],
      }),
      expectedIds: <String>{'p1-i1'},
    );
    expect(valid.isValid, isTrue);
    expect(valid.checks['p1-i1']!.answer, 'Cell');

    final VerificationParseResult unknown = QuestionVerifier.parse(
      jsonEncode(<String, Object?>{
        'checks': <Object?>[
          <String, Object?>{
            'questionId': 'p1-i2',
            'answer': 'Cell',
            'multipleCorrect': false,
            'sourceSupports': true,
            'reason': '',
          },
        ],
      }),
      expectedIds: <String>{'p1-i1'},
    );
    expect(unknown.isValid, isFalse);
    expect(unknown.issues.join(' '), contains('unknown questionId'));
  });

  test('evaluates accepted, mismatch, ambiguous and unsupported decisions', () {
    final AiGeneratedQuestion candidate = _mcq();
    expect(
      QuestionVerifier.evaluate(
        candidate: candidate,
        check: const VerificationCheck(
          questionId: 'p1-i1',
          answer: 'Cell',
          multipleCorrect: false,
          sourceSupports: true,
          reason: '',
        ),
      ),
      isNull,
    );
    expect(
      QuestionVerifier.evaluate(
        candidate: candidate,
        check: const VerificationCheck(
          questionId: 'p1-i1',
          answer: 'Tissue',
          multipleCorrect: false,
          sourceSupports: true,
          reason: '',
        ),
      ),
      'mismatch',
    );
    expect(
      QuestionVerifier.evaluate(
        candidate: candidate,
        check: const VerificationCheck(
          questionId: 'p1-i1',
          answer: 'Cell',
          multipleCorrect: true,
          sourceSupports: true,
          reason: '',
        ),
      ),
      'ambiguous',
    );
    expect(
      QuestionVerifier.evaluate(
        candidate: candidate,
        check: const VerificationCheck(
          questionId: 'p1-i1',
          answer: 'Cell',
          multipleCorrect: false,
          sourceSupports: false,
          reason: '',
        ),
      ),
      'unsupported',
    );
  });

  test('normalizes True/False answers in Arabic and English', () {
    const AiGeneratedQuestion tf = AiGeneratedQuestion(
      question: 'Statement',
      correctAnswer: 'True',
      options: <String>['True', 'False'],
      questionType: AiQuestionType.trueFalse,
      difficulty: QuestionDifficulty.medium,
      sourceItemId: 'p1-i1',
    );
    expect(
      QuestionVerifier.evaluate(
        candidate: tf,
        check: const VerificationCheck(
          questionId: 'p1-i1',
          answer: 'صحيح',
          multipleCorrect: false,
          sourceSupports: true,
          reason: '',
        ),
      ),
      isNull,
    );
    expect(
      QuestionVerifier.evaluate(
        candidate: tf,
        check: const VerificationCheck(
          questionId: 'p1-i1',
          answer: 'False',
          multipleCorrect: false,
          sourceSupports: true,
          reason: '',
        ),
      ),
      'mismatch',
    );
  });
}
