import '../entities/ai_generation_request.dart';
import '../entities/ai_question_type.dart';
import 'prompt_templates.dart';

/// Backward-compatible facade over [PromptTemplateLibrary].
///
/// The actual global instructions, specialized content-type modules, JSON
/// contracts, validation rules and examples live in one place:
/// `lib/domain/services/prompt_templates.dart`.
class AiPromptEngine {
  const AiPromptEngine();

  static const String commonSystemPrompt =
      PromptTemplateLibrary.commonSystemPrompt;

  static const Map<AiQuestionType, String> typePrompts =
      PromptTemplateLibrary.typePrompts;

  static const String flashcardPrompt = PromptTemplateLibrary.flashcardPrompt;

  static String buildSystemPrompt(AiQuestionType type) =>
      PromptTemplateLibrary.buildSystemPrompt(type);

  /// Builds one internal Gemini batch prompt using the shared prompt library.
  String buildRequest({
    required AiGenerationRequest request,
    required int batchNumber,
    required int batchCount,
    required int batchSize,
    required List<String> alreadyTested,
  }) {
    return const PromptTemplateLibrary().buildInternalPrompt(
      request: request,
      batchNumber: batchNumber,
      batchCount: batchCount,
      batchSize: batchSize,
      alreadyTested: alreadyTested,
    );
  }

  /// Builds one flashcard batch prompt using the same shared prompt library.
  String buildFlashcardRequest({
    required AiGenerationRequest request,
    required int batchNumber,
    required int batchCount,
    required int batchSize,
    required List<String> alreadyTested,
  }) {
    return const PromptTemplateLibrary().buildInternalPrompt(
      request: request,
      batchNumber: batchNumber,
      batchCount: batchCount,
      batchSize: batchSize,
      alreadyTested: alreadyTested,
      forceFlashcards: true,
    );
  }

  Map<String, Object?> flashcardResponseSchema() =>
      PromptTemplateLibrary.flashcardResponseSchema();

  /// Structured-output schema passed to Gemini for this type.
  Map<String, Object?> responseSchema(AiQuestionType type) =>
      PromptTemplateLibrary.responseSchema(type);
}
