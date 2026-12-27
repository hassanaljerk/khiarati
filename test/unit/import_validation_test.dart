import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/domain/services/import_models.dart';
import 'package:khiarati/domain/services/import_validation.dart';

void main() {
  const ParsedQuestion valid = ParsedQuestion(
    externalId: 'q1',
    text: 'Question?',
    options: <String>['A', 'B'],
    correctAnswerIndex: 0,
    explanation: 'Because.',
    sourceIndex: 1,
  );

  test('accepts a valid parsed question', () {
    expect(ParsedQuestionValidator.errors(valid), isEmpty);
    expect(
      ParsedQuestionValidator.errors(valid, requireExplanation: true),
      isEmpty,
    );
  });

  test('rejects empty, duplicate, missing and out-of-range options', () {
    expect(
      ParsedQuestionValidator.errors(
        const ParsedQuestion(
          externalId: 'q1',
          text: 'Q',
          options: <String>['A', 'A'],
          correctAnswerIndex: 0,
          sourceIndex: 1,
        ),
      ),
      contains('options'),
    );
    expect(
      ParsedQuestionValidator.errors(
        const ParsedQuestion(
          externalId: 'q1',
          text: 'Q',
          options: <String>['A', ' B ', 'B'],
          correctAnswerIndex: 0,
          sourceIndex: 1,
        ),
      ),
      contains('options'),
    );
    expect(
      ParsedQuestionValidator.errors(
        const ParsedQuestion(
          externalId: 'q1',
          text: 'Q',
          options: <String>['A'],
          correctAnswerIndex: 0,
          sourceIndex: 1,
        ),
      ),
      contains('options'),
    );
    expect(
      ParsedQuestionValidator.errors(
        const ParsedQuestion(
          externalId: 'q1',
          text: 'Q',
          options: <String>['A', ''],
          correctAnswerIndex: 0,
          sourceIndex: 1,
        ),
      ),
      contains('options'),
    );
    expect(
      ParsedQuestionValidator.errors(
        const ParsedQuestion(
          externalId: 'q1',
          text: 'Q',
          options: <String>['A', 'B'],
          correctAnswerIndex: 2,
          sourceIndex: 1,
        ),
      ),
      contains('correct answer'),
    );
  });

  test('rejects empty text, explanation when required, and oversized fields',
      () {
    expect(
      ParsedQuestionValidator.errors(
        const ParsedQuestion(
          externalId: 'q1',
          text: '   ',
          options: <String>['A', 'B'],
          correctAnswerIndex: 0,
          sourceIndex: 1,
        ),
      ),
      contains('question text'),
    );
    expect(
      ParsedQuestionValidator.errors(
        const ParsedQuestion(
          externalId: 'q1',
          text: 'Q',
          options: <String>['A', 'B'],
          correctAnswerIndex: 0,
          explanation: '',
          sourceIndex: 1,
        ),
        requireExplanation: true,
      ),
      contains('explanation'),
    );
    expect(
      ParsedQuestionValidator.errors(
        const ParsedQuestion(
          externalId: 'q1',
          text: 'Q',
          options: <String>['A', 'B'],
          correctAnswerIndex: 0,
          explanation: '',
          sourceIndex: 1,
        ),
      ),
      isEmpty,
    );
    expect(
      ParsedQuestionValidator.errors(
        ParsedQuestion(
          externalId: 'q1',
          text: 'x' * (ImportLimits.maxQuestionTextLength + 1),
          options: const <String>['A', 'B'],
          correctAnswerIndex: 0,
          sourceIndex: 1,
        ),
      ),
      contains('question text'),
    );
    expect(
      ParsedQuestionValidator.errors(
        ParsedQuestion(
          externalId: 'q1',
          text: 'Q',
          options: <String>['A', 'x' * (ImportLimits.maxOptionTextLength + 1)],
          correctAnswerIndex: 0,
          sourceIndex: 1,
        ),
      ),
      contains('options'),
    );
  });

  test('rejects empty or oversized ids', () {
    expect(
      ParsedQuestionValidator.errors(
        const ParsedQuestion(
          externalId: '   ',
          text: 'Q',
          options: <String>['A', 'B'],
          correctAnswerIndex: 0,
          sourceIndex: 1,
        ),
      ),
      contains('question id'),
    );
    expect(
      ParsedQuestionValidator.errors(
        ParsedQuestion(
          externalId: 'x' * (ImportLimits.maxExternalIdLength + 1),
          text: 'Q',
          options: const <String>['A', 'B'],
          correctAnswerIndex: 0,
          sourceIndex: 1,
        ),
      ),
      contains('question id'),
    );
  });
}
