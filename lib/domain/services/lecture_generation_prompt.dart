import '../entities/question_difficulty.dart';
import 'prompt_templates.dart';

/// Prompt sent with a lecture PDF to the student's configured AI provider.
///
/// It uses the same shared MCQ template library as internal question
/// generation and external prompt copying, requesting the importable KQ2
/// contract so the response is validated and reviewed before anything is saved.
class LectureGenerationPrompt {
  const LectureGenerationPrompt._();

  static String build({
    required int questionCount,
    required String difficulty,
  }) {
    final int count = questionCount < 1 ? 1 : questionCount;
    final String level =
        difficulty.trim().isEmpty ? 'medium' : difficulty.trim();
    return const PromptTemplateLibrary().buildExternalPrompt(
      contentType: PromptContentType.multipleChoice,
      questionCount: count,
      outputLanguage: 'same as source material',
      difficulty: QuestionDifficulty.fromName(level),
      sourceKind: 'pdf',
    );
  }
}
