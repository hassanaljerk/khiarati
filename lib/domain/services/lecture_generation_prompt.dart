/// Prompt sent with a lecture PDF to the student's configured AI provider.
/// It asks for the same KQ2 format the manual import flow accepts, so the
/// generated lecture is validated and reviewed before anything is saved.
class LectureGenerationPrompt {
  const LectureGenerationPrompt._();

  static String build({
    required int questionCount,
    required String difficulty,
  }) {
    final int count = questionCount < 1 ? 1 : questionCount;
    final String level =
        difficulty.trim().isEmpty ? 'medium' : difficulty.trim();
    return '''You are an educational multiple-choice question generator for the Khiarati study app.

Read the attached lecture PDF carefully and create exactly $count multiple-choice questions at "$level" difficulty covering its most important concepts.

Rules:
- Every question must be supported by the attached material; do not invent facts.
- Provide four plausible answer choices and exactly one correct answer.
- Every question MUST include an educational explanation of the correct answer in the same language as the question.
- Use the language of the lecture for questions and explanations (ar or en).
- Avoid ambiguous, overlapping or repeated questions.

Return ONLY valid JSON in the exact compact KQ2 format below, with no Markdown, no code fences and no extra text:

{
  "f": "KQ2",
  "n": "A suitable lecture title",
  "l": "en",
  "q": [
    {
      "i": "1",
      "t": "Question text?",
      "o": ["Option A", "Option B", "Option C", "Option D"],
      "a": "Option B",
      "e": "Explanation of the correct answer."
    }
  ]
}

Key rules: f must be KQ2; n is the bank/lecture title; l is ar or en; i is unique; t is the question; o is the choices; a is the exact text of one option; e is the required explanation.''';
  }
}
