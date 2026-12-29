import '../entities/question_difficulty.dart';
import 'prompt_templates.dart';

/// Backward-compatible entry point for the KQ2 multiple-choice prompt.
///
/// The complete prompt library lives in `prompt_templates.dart`; this wrapper
/// keeps existing callers and tests working while ensuring the default prompt
/// is the shared library's MCQ prompt, not a duplicated definition.
class QuestionPrompt {
  const QuestionPrompt._();

  /// The default external MCQ prompt, preserved as a compile-time constant for
  /// existing callers.
  static const String text = PromptTemplateLibrary.defaultMcqPrompt;

  static String build() => text;

  /// Builds a dynamic external prompt for any content type using the shared
  /// template library and user-selected settings.
  static String buildFor({
    required PromptContentType contentType,
    int questionCount = 20,
    String outputLanguage = 'en',
    String difficulty = 'medium',
    String lectureTitle = '',
    String sourceText = '',
    String sourceKind = 'text',
    String sourceLanguage = 'ar',
    String targetLanguage = 'en',
    List<String> alreadyTested = const <String>[],
  }) {
    return const PromptTemplateLibrary().buildExternalPrompt(
      contentType: contentType,
      questionCount: questionCount,
      outputLanguage: outputLanguage,
      difficulty: QuestionDifficulty.fromName(difficulty),
      lectureTitle: lectureTitle,
      sourceText: sourceText,
      sourceKind: sourceKind,
      sourceLanguage: sourceLanguage,
      targetLanguage: targetLanguage,
      alreadyTested: alreadyTested,
    );
  }
}
