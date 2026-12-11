import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/domain/services/question_prompt.dart';

void main() {
  test('the compact prompt keeps every explanation empty', () {
    final String prompt = QuestionPrompt.build(withExplanations: false);

    expect(prompt, contains('"explanation": "",'));
    expect(prompt, contains('Explanations must be disabled by default.'));
    expect(prompt, contains('- "explanation": Always an empty string.'));
    expect(prompt, contains('Is every "explanation" empty?'));
    expect(prompt, isNot(contains('source-supported explanation')));
    expect(prompt, isNot(contains('{{')));
  });

  test('the full prompt requires a source-supported explanation', () {
    final String prompt = QuestionPrompt.build(withExplanations: true);

    expect(prompt, isNot(contains('"explanation": "",')));
    expect(prompt, contains('Explanations must be enabled.'));
    expect(
      prompt,
      contains('"explanation": "Short, source-supported explanation.",'),
    );
    expect(
      prompt,
      contains('- "explanation": A short, source-supported explanation'),
    );
    expect(
      prompt,
      contains('Does every "explanation" justify the correct answer'),
    );
    expect(prompt, isNot(contains('{{')));
  });

  test('both variants keep the protocol, JSON shape and option rules', () {
    for (final bool withExplanations in <bool>[false, true]) {
      final String prompt = QuestionPrompt.build(
        withExplanations: withExplanations,
      );
      expect(prompt, contains('KHIARATI_MCQ_V1'));
      expect(prompt, contains('"correctAnswerIndex": 0,'));
      expect(
        prompt,
        contains('Every question must contain exactly four answer options.'),
      );
    }
  });
}
