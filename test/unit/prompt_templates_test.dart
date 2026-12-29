import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/domain/entities/ai_generation_request.dart';
import 'package:khiarati/domain/entities/ai_question_type.dart';
import 'package:khiarati/domain/entities/question_difficulty.dart';
import 'package:khiarati/domain/services/ai_prompt_engine.dart';
import 'package:khiarati/domain/services/lecture_generation_prompt.dart';
import 'package:khiarati/domain/services/prompt_templates.dart';
import 'package:khiarati/domain/services/question_prompt.dart';

void main() {
  const PromptTemplateLibrary library = PromptTemplateLibrary();

  test('library exposes all eight specialized content types', () {
    expect(PromptContentType.values.length, 8);
    for (final PromptContentType type in PromptContentType.values) {
      final String instructions =
          PromptTemplateLibrary.specializedInstructions[type]!;
      expect(instructions.trim(), isNotEmpty, reason: type.name);
      expect(instructions.toUpperCase(), contains('MANDATORY RULES'));
      expect(
        PromptTemplateLibrary.outputContract(
          type,
          manualImportKq2: type == PromptContentType.multipleChoice,
        ),
        contains('"'),
      );
      expect(
        PromptTemplateLibrary.exampleFor(
          type,
          manualImportKq2: type == PromptContentType.multipleChoice,
        ),
        contains('"'),
      );
    }
  });

  test('internal engine and external copy share the specialized templates', () {
    for (final PromptContentType type in PromptContentType.values) {
      final String common =
          PromptTemplateLibrary.specializedInstructions[type]!.trim();
      expect(
        PromptTemplateLibrary.buildSystemPromptForContent(type),
        contains(common),
      );
    }
    expect(
      PromptTemplateLibrary.contentTypeForAiQuestionType(
        AiQuestionType.translationWriting,
      ),
      PromptContentType.englishTerminology,
    );
    expect(
      AiPromptEngine.typePrompts[AiQuestionType.translationWriting],
      PromptTemplateLibrary.englishTerminologyInstructions,
    );
  });

  test('English terminology prompt enforces literal source extraction', () {
    const String instructions =
        PromptTemplateLibrary.englishTerminologyInstructions;
    for (final String rule in <String>[
      'Extract only English terminology literally present in the original Arabic source.',
      'Never translate Arabic words into English.',
      'Never invent English terms.',
      'Preserve exact spelling and complete multi-word terminology.',
      'Verify every term against the original source text.',
    ]) {
      expect(instructions, contains(rule));
    }
    const AiGenerationRequest request = AiGenerationRequest(
      materialId: 1,
      materialTitle: 'Biology',
      questionType: AiQuestionType.translationWriting,
      questionCount: 5,
      difficulty: QuestionDifficulty.medium,
      outputLanguage: 'ar',
      lectureTitle: 'Arabic lecture',
      sourceKind: 'text',
      sourceText: 'تستخدم الخلية Cell Membrane في تنظيم الدخول.',
      sourceLanguage: 'en',
      targetLanguage: 'ar',
    );
    final String internal = const AiPromptEngine().buildRequest(
      request: request,
      batchNumber: 1,
      batchCount: 1,
      batchSize: 5,
      alreadyTested: const <String>[],
    );
    expect(internal, contains('English Terminology Extraction'));
    expect(internal, contains('Source language: ar'));
    expect(internal, contains('Target language: en'));
    expect(internal, contains('correct_answer'));
    expect(internal, contains('"source_language": "ar"'));
    expect(internal, contains('Cell Membrane'));
  });

  test('multiple-choice prompt includes strict option and grounding rules', () {
    const String instructions =
        PromptTemplateLibrary.multipleChoiceInstructions;
    for (final String rule in <String>[
      'exactly FOUR answer options',
      'Exactly one option must be correct',
      'homogeneous in category, grammatical structure, level of detail, and approximate length',
      'plausible, challenging distractors',
      'Never reveal the correct answer through wording, length, formatting, position, or extra detail',
      'No duplicate or semantically equivalent options',
      'grounded in the supplied source',
      'Answer option length consistency is mandatory.',
    ]) {
      expect(instructions, contains(rule));
    }
  });

  test(
      'dynamic external prompt includes settings, source, contract and example',
      () {
    final String prompt = library.buildExternalPrompt(
      contentType: PromptContentType.englishTerminology,
      questionCount: 12,
      outputLanguage: 'ar',
      difficulty: QuestionDifficulty.hard,
      lectureTitle: 'Cell biology',
      sourceText: 'تستخدم الخلية Cell Membrane في تنظيم الدخول.',
    );
    expect(prompt, contains('English Terminology Extraction'));
    expect(prompt, contains('exactly 12 questions'));
    expect(prompt, contains('Output language: ar'));
    expect(prompt, contains('Difficulty: "hard"'));
    expect(prompt, contains('Cell biology'));
    expect(prompt, contains('Cell Membrane'));
    expect(prompt, contains('"questions"'));
    expect(prompt, contains('"correct_answer"'));
    expect(prompt,
        contains('Verify every term against the original source text.'));
    expect(prompt, contains('Return valid JSON only.'));
  });

  test('MCQ external copy remains importable KQ2 while using the library rules',
      () {
    final String prompt = library.buildExternalPrompt(
      contentType: PromptContentType.multipleChoice,
      questionCount: 8,
      outputLanguage: 'en',
      difficulty: QuestionDifficulty.medium,
      sourceText: 'The cell is the basic unit of life.',
    );
    expect(prompt, contains('"f": "KQ2"'));
    expect(prompt, contains('"t"'));
    expect(prompt, contains('"o"'));
    expect(prompt, contains('exactly FOUR answer options'));
    expect(prompt, contains('The cell is the basic unit of life.'));
    expect(prompt, contains('Do not include Markdown formatting.'));
  });

  test('flashcards use the cards contract in internal and external builders',
      () {
    const AiGenerationRequest request = AiGenerationRequest(
      materialId: 1,
      materialTitle: 'Biology',
      questionType: AiQuestionType.multipleChoice,
      questionCount: 4,
      difficulty: QuestionDifficulty.easy,
      outputLanguage: 'en',
      lectureTitle: 'Cells',
      sourceKind: 'text',
      sourceText: 'The cell is the basic unit of life.',
      resourceKind: 'flashcards',
    );
    final String internal = const AiPromptEngine().buildFlashcardRequest(
      request: request,
      batchNumber: 1,
      batchCount: 1,
      batchSize: 4,
      alreadyTested: const <String>[],
    );
    final String external = library.buildExternalPrompt(
      contentType: PromptContentType.flashcards,
      questionCount: 4,
      outputLanguage: 'en',
      difficulty: QuestionDifficulty.easy,
      sourceText: 'The cell is the basic unit of life.',
    );
    for (final String prompt in <String>[internal, external]) {
      expect(prompt, contains('FLASHCARDS'));
      expect(prompt, contains('"cards"'));
      expect(prompt, contains('"front"'));
      expect(prompt, contains('"back"'));
      expect(prompt, contains('learning_objective'));
    }
    expect(external, contains('exactly 4 cards'));
  });

  test('legacy durable helpers delegate to the shared library', () {
    expect(QuestionPrompt.text, PromptTemplateLibrary.defaultMcqPrompt);
    final String lecture = LectureGenerationPrompt.build(
      questionCount: 15,
      difficulty: 'hard',
    );
    expect(lecture, contains('exactly 15'));
    expect(lecture, contains('"hard"'));
    expect(lecture, contains('"f": "KQ2"'));
  });
}
