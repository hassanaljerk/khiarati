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
    expect(
        prompt, contains('originalCorrect=true AND independentCorrect=true'));
    expect(prompt, contains('equivalent=false'));
    expect(prompt, contains('original answer must not pass'));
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

  test('second check accepts only when all correctness and equivalence hold',
      () {
    for (final bool sourceSupports in <bool>[false, true]) {
      for (final bool originalCorrect in <bool>[false, true]) {
        for (final bool independentCorrect in <bool>[false, true]) {
          for (final bool equivalent in <bool>[false, true]) {
            final OpenAnswerSecondCheck check = OpenAnswerSecondCheck(
              questionId: 'q1',
              originalCorrect: originalCorrect,
              independentCorrect: independentCorrect,
              equivalent: equivalent,
              sourceSupports: sourceSupports,
              reason: '',
            );
            final String? decision =
                QuestionVerifier.evaluateOpenAnswerSecondCheck(check);
            final String label =
                'source=$sourceSupports original=$originalCorrect '
                'independent=$independentCorrect equivalent=$equivalent';
            if (!sourceSupports) {
              expect(decision, 'unsupported', reason: label);
            } else if (originalCorrect && independentCorrect && equivalent) {
              expect(decision, isNull, reason: label);
            } else {
              expect(decision, 'mismatch', reason: label);
            }
          }
        }
      }
    }
  });

  test(
      'original correct without established equivalence is rejected, '
      'and accepted original is never replaced', () {
    const OpenAnswerSecondCheck originalCorrectOnly = OpenAnswerSecondCheck(
      questionId: 'q1',
      originalCorrect: true,
      independentCorrect: true,
      equivalent: false,
      sourceSupports: true,
      reason: 'equivalent not established',
    );
    expect(
      QuestionVerifier.evaluateOpenAnswerSecondCheck(originalCorrectOnly),
      'mismatch',
    );

    const OpenAnswerSecondCheck originalOnly = OpenAnswerSecondCheck(
      questionId: 'q1',
      originalCorrect: true,
      independentCorrect: false,
      equivalent: false,
      sourceSupports: true,
      reason: '',
    );
    expect(
      QuestionVerifier.evaluateOpenAnswerSecondCheck(originalOnly),
      'mismatch',
    );

    const OpenAnswerSecondCheck equivalentButOriginalWrong =
        OpenAnswerSecondCheck(
      questionId: 'q1',
      originalCorrect: false,
      independentCorrect: true,
      equivalent: true,
      sourceSupports: true,
      reason: '',
    );
    expect(
      QuestionVerifier.evaluateOpenAnswerSecondCheck(
        equivalentButOriginalWrong,
      ),
      'mismatch',
    );

    const OpenAnswerSecondCheck equivalentButIndependentWrong =
        OpenAnswerSecondCheck(
      questionId: 'q1',
      originalCorrect: true,
      independentCorrect: false,
      equivalent: true,
      sourceSupports: true,
      reason: '',
    );
    expect(
      QuestionVerifier.evaluateOpenAnswerSecondCheck(
        equivalentButIndependentWrong,
      ),
      'mismatch',
    );

    const OpenAnswerSecondCheck allConditionsMet = OpenAnswerSecondCheck(
      questionId: 'q1',
      originalCorrect: true,
      independentCorrect: true,
      equivalent: true,
      sourceSupports: true,
      reason: '',
    );
    expect(
      QuestionVerifier.evaluateOpenAnswerSecondCheck(allConditionsMet),
      isNull,
    );
  });
}
