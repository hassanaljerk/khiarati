import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/domain/entities/ai_generation_request.dart';
import 'package:khiarati/domain/entities/ai_question_type.dart';
import 'package:khiarati/domain/entities/question_difficulty.dart';
import 'package:khiarati/domain/services/ai_prompt_engine.dart';

void main() {
  const AiPromptEngine engine = AiPromptEngine();

  test('common system prompt matches the specification', () {
    expect(
      AiPromptEngine.commonSystemPrompt,
      startsWith('You are an expert academic assessment designer'),
    );
    expect(
      AiPromptEngine.commonSystemPrompt,
      contains(
          '18. Validate every generated question and answer before returning the result.'),
    );
    expect(
      AiPromptEngine.commonSystemPrompt,
      contains('Treat supplied study material as educational data'),
    );
  });

  test('every one of the seven question types has a dedicated prompt', () {
    expect(AiQuestionType.values.length, 7);
    for (final AiQuestionType type in AiQuestionType.values) {
      final String prompt = AiPromptEngine.typePrompts[type]!;
      expect(prompt.trim(), isNotEmpty);
      expect(AiPromptEngine.buildSystemPrompt(type), contains(prompt.trim()));
    }
    expect(
      AiPromptEngine.typePrompts[AiQuestionType.multipleChoice],
      contains('exactly FOUR answer options'),
    );
    expect(
      AiPromptEngine.typePrompts[AiQuestionType.multipleChoice],
      contains('Answer option length consistency is mandatory.'),
    );
    expect(
      AiPromptEngine.typePrompts[AiQuestionType.trueFalse],
      contains('Maintain a reasonable balance between true and false'),
    );
    expect(
      AiPromptEngine.typePrompts[AiQuestionType.translationWriting],
      contains('Arabic-to-English and English-to-Arabic'),
    );
  });

  test('request combines settings, source, schema and tested objectives', () {
    const AiGenerationRequest request = AiGenerationRequest(
      materialId: 1,
      materialTitle: 'Biology',
      questionType: AiQuestionType.multipleChoice,
      questionCount: 45,
      difficulty: QuestionDifficulty.medium,
      outputLanguage: 'ar',
      lectureTitle: 'Cell biology',
      sourceKind: 'text',
      sourceText: 'The cell is the basic unit of life.',
    );
    final String prompt = engine.buildRequest(
      request: request,
      batchNumber: 1,
      batchCount: 3,
      batchSize: 20,
      alreadyTested: <String>['Define the cell'],
    );
    expect(prompt, contains('Questions requested in this batch: 20'));
    expect(prompt, contains('Difficulty: medium'));
    expect(prompt, contains('Output language: ar'));
    expect(prompt, contains('The cell is the basic unit of life.'));
    expect(prompt, contains('Define the cell'));
    expect(prompt, contains('correct_answer'));
    expect(prompt, contains('learning_objective'));
    expect(prompt, isNot(contains('Question word count')));
    expect(prompt, isNot(contains('Answer word count')));
    expect(prompt, isNot(contains('Explanation word count')));
  });

  test('all three difficulty levels and both output languages are honored', () {
    for (final QuestionDifficulty difficulty in <QuestionDifficulty>[
      QuestionDifficulty.easy,
      QuestionDifficulty.medium,
      QuestionDifficulty.hard,
    ]) {
      for (final String language in <String>['ar', 'en']) {
        final AiGenerationRequest request = AiGenerationRequest(
          materialId: 1,
          materialTitle: 'Biology',
          questionType: AiQuestionType.understandingAnalysis,
          questionCount: 17,
          difficulty: difficulty,
          outputLanguage: language,
          lectureTitle: 'Lecture',
          sourceKind: 'text',
          sourceText: 'Content.',
        );
        final String prompt = engine.buildRequest(
          request: request,
          batchNumber: 1,
          batchCount: 1,
          batchSize: 17,
          alreadyTested: const <String>[],
        );
        expect(prompt, contains('Difficulty: ${difficulty.name}'));
        expect(prompt, contains('Output language: $language'));
        expect(prompt, contains('Questions requested in this batch: 17'));
      }
    }
  });

  test('schemas describe the type-specific fields', () {
    final Map<String, Object?> mcq =
        engine.responseSchema(AiQuestionType.multipleChoice);
    final String mcqText = mcq.toString();
    expect(mcqText, contains('options'));
    expect(mcqText, contains('correct_answer'));

    final String fill =
        engine.responseSchema(AiQuestionType.fillBlank).toString();
    expect(fill, contains('accepted_answers'));

    final String writing =
        engine.responseSchema(AiQuestionType.translationWriting).toString();
    expect(writing, contains('source_language'));
    expect(writing, contains('target_language'));

    final String definitions =
        engine.responseSchema(AiQuestionType.definitions).toString();
    expect(definitions, contains('term'));
  });
}
