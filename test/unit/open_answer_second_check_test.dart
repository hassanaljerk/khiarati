import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/domain/entities/knowledge_map.dart';
import 'package:khiarati/domain/services/question_verifier.dart';

const KnowledgeItem _item = KnowledgeItem(
  id: 'p1-i1',
  kind: 'concept',
  statement: 'The cell is the basic unit of life.',
  quote: 'The cell is the basic unit of life.',
  importance: 4,
  page: 1,
);

void main() {
  test('second-check prompt evaluates both answers against source only', () {
    final String prompt = QuestionVerifier.buildOpenAnswerSecondCheckPrompt(
      <OpenAnswerVerificationQuestion>[
        const OpenAnswerVerificationQuestion(
          questionId: 'q1',
          question: 'What is the basic unit of life?',
          originalAnswer: 'The cell',
          independentAnswer: 'Cell',
          sourceItem: _item,
        ),
      ],
    );
    expect(prompt, contains('OPEN ANSWER SECOND CHECK'));
    expect(prompt, contains('Original answer: The cell'));
    expect(prompt, contains('Independent answer: Cell'));
    expect(prompt, contains('Source item:'));
    expect(prompt, contains('Do not prefer the original answer'));
    expect(prompt, contains('never invent'));
    expect(prompt, contains('originalCorrect'));
    expect(prompt, contains('independentCorrect'));
    expect(prompt, contains('equivalent'));
  });

  test('second-check parser validates ids, booleans and completeness', () {
    final String ok = jsonEncode(<String, Object?>{
      'checks': <Object?>[
        <String, Object?>{
          'questionId': 'q1',
          'originalCorrect': true,
          'independentCorrect': true,
          'equivalent': true,
          'sourceSupports': true,
          'reason': '',
        },
      ],
    });
    final OpenAnswerSecondCheckParseResult parsed =
        QuestionVerifier.parseOpenAnswerSecondCheck(ok,
            expectedIds: <String>{'q1'});
    expect(parsed.isValid, isTrue);
    expect(parsed.checks['q1']!.originalCorrect, isTrue);

    final OpenAnswerSecondCheckParseResult missing =
        QuestionVerifier.parseOpenAnswerSecondCheck(ok,
            expectedIds: <String>{'q1', 'q2'});
    expect(missing.isValid, isFalse);
    expect(missing.issues.join(' '), contains('missing questionId'));

    final OpenAnswerSecondCheckParseResult unknown =
        QuestionVerifier.parseOpenAnswerSecondCheck(ok,
            expectedIds: <String>{'q2'});
    expect(unknown.isValid, isFalse);

    final OpenAnswerSecondCheckParseResult badBool =
        QuestionVerifier.parseOpenAnswerSecondCheck(
      jsonEncode(<String, Object?>{
        'checks': <Object?>[
          <String, Object?>{
            'questionId': 'q1',
            'originalCorrect': 'yes',
            'independentCorrect': true,
            'equivalent': true,
            'sourceSupports': true,
            'reason': '',
          },
        ],
      }),
      expectedIds: <String>{'q1'},
    );
    expect(badBool.isValid, isFalse);
    expect(badBool.issues.join(' '), contains('invalid booleans'));
  });

  test('second check keeps original only when correct or equivalent+correct',
      () {
    const OpenAnswerSecondCheck keepOriginal = OpenAnswerSecondCheck(
      questionId: 'q1',
      originalCorrect: true,
      independentCorrect: false,
      equivalent: false,
      sourceSupports: true,
      reason: '',
    );
    expect(
        QuestionVerifier.evaluateOpenAnswerSecondCheck(keepOriginal), isNull);

    const OpenAnswerSecondCheck keepEquivalent = OpenAnswerSecondCheck(
      questionId: 'q1',
      originalCorrect: false,
      independentCorrect: true,
      equivalent: true,
      sourceSupports: true,
      reason: '',
    );
    expect(
        QuestionVerifier.evaluateOpenAnswerSecondCheck(keepEquivalent), isNull);

    const OpenAnswerSecondCheck rejectMismatch = OpenAnswerSecondCheck(
      questionId: 'q1',
      originalCorrect: false,
      independentCorrect: true,
      equivalent: false,
      sourceSupports: true,
      reason: '',
    );
    expect(QuestionVerifier.evaluateOpenAnswerSecondCheck(rejectMismatch),
        'mismatch');

    const OpenAnswerSecondCheck rejectBothEquivWrong = OpenAnswerSecondCheck(
      questionId: 'q1',
      originalCorrect: false,
      independentCorrect: false,
      equivalent: true,
      sourceSupports: true,
      reason: '',
    );
    expect(
      QuestionVerifier.evaluateOpenAnswerSecondCheck(rejectBothEquivWrong),
      'mismatch',
    );

    const OpenAnswerSecondCheck rejectUnsupported = OpenAnswerSecondCheck(
      questionId: 'q1',
      originalCorrect: true,
      independentCorrect: true,
      equivalent: true,
      sourceSupports: false,
      reason: '',
    );
    expect(
      QuestionVerifier.evaluateOpenAnswerSecondCheck(rejectUnsupported),
      'unsupported',
    );
  });
}
