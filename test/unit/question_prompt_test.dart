import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/domain/services/question_prompt.dart';

void main() {
  test('the embedded prompt is the complete KQ2 prompt', () {
    const String prompt = QuestionPrompt.text;

    expect(
        prompt,
        startsWith('You are an educational multiple-choice '
            'question generator.'));
    expect(
      prompt,
      endsWith('The output must be directly importable into the Khiarati '
          'application.'),
    );
    expect(prompt, contains('A. Understand the material'));
    expect(prompt, contains('B. Create questions'));
    expect(prompt, contains('C. Explain every answer'));
    expect(prompt, contains('D. Output format'));
    expect(prompt, contains('E. Output rules'));
    expect(prompt, contains('Every question MUST include an explanation.'));
    expect(
        prompt,
        contains('Generate the result using this exact compact '
            'JSON format:'));
    expect(prompt, contains('"f": "KQ2",'));
    expect(prompt, contains('"n": "Question Bank Name",'));
    expect(prompt, contains('"a": "Option B",'));
    expect(prompt, contains('"e": "Explanation of the correct answer."'));
    expect(prompt, contains('- f must always equal KQ2.'));
    expect(prompt, contains('Do not include Markdown formatting.'));
    expect(prompt, contains('Do not include code fences.'));
    expect(prompt, contains('Return valid JSON only.'));
    expect(prompt, isNot(contains('KHIARATI_MCQ_V1')));
    expect(prompt, isNot(contains('correctAnswerIndex')));
    expect(prompt, isNot(contains('{{')));
    expect(prompt, isNot(contains('Explanations must be disabled')));
  });

  test('build returns the same single prompt', () {
    expect(QuestionPrompt.build(), QuestionPrompt.text);
  });

  test('there is no explanation toggle or second variant left', () {
    expect(QuestionPrompt.text, isNot(contains('withExplanations')));
    expect(
      QuestionPrompt.text,
      isNot(contains('Without explanations')),
    );
  });
}
