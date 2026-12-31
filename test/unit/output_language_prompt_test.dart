import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/domain/entities/ai_generated_question.dart';
import 'package:khiarati/domain/entities/ai_generation_request.dart';
import 'package:khiarati/domain/entities/ai_question_type.dart';
import 'package:khiarati/domain/entities/question_difficulty.dart';
import 'package:khiarati/domain/services/ai_generated_questions_parser.dart';
import 'package:khiarati/domain/services/ai_prompt_engine.dart';
import 'package:khiarati/domain/services/prompt_templates.dart';

void main() {
  const AiPromptEngine engine = AiPromptEngine();
  const PromptTemplateLibrary library = PromptTemplateLibrary();
  const AiGeneratedQuestionsParser parser = AiGeneratedQuestionsParser();

  AiGenerationRequest request(
    String outputLanguage, {
    AiQuestionType questionType = AiQuestionType.multipleChoice,
    String resourceKind = 'questions',
    String sourceText =
        'The cell is the basic unit of life. الخلية وحدة الحياة.',
  }) {
    return AiGenerationRequest(
      materialId: 1,
      materialTitle: 'Biology',
      questionType: questionType,
      resourceKind: resourceKind,
      questionCount: 10,
      difficulty: QuestionDifficulty.medium,
      outputLanguage: outputLanguage,
      lectureTitle: 'Cell biology',
      sourceKind: 'text',
      sourceText: sourceText,
    );
  }

  AiGenerationRequest requestForType(
    PromptContentType type, {
    String outputLanguage = 'source',
    String sourceText =
        'The cell is the basic unit of life. الخلية وحدة الحياة.',
  }) {
    final AiQuestionType aiType = PromptTemplateLibrary.aiQuestionTypeFor(type);
    return request(
      outputLanguage,
      questionType: aiType,
      resourceKind:
          type == PromptContentType.flashcards ? 'flashcards' : 'questions',
      sourceText: sourceText,
    );
  }

  String internalPrompt(
    PromptContentType type, {
    String outputLanguage = 'source',
    String sourceText =
        'The cell is the basic unit of life. الخلية وحدة الحياة.',
  }) {
    final AiGenerationRequest base = requestForType(
      type,
      outputLanguage: outputLanguage,
      sourceText: sourceText,
    );
    return type == PromptContentType.flashcards
        ? engine.buildFlashcardRequest(
            request: base,
            batchNumber: 1,
            batchCount: 1,
            batchSize: 5,
            alreadyTested: const <String>[],
          )
        : engine.buildRequest(
            request: base,
            batchNumber: 1,
            batchCount: 1,
            batchSize: 5,
            alreadyTested: const <String>[],
          );
  }

  String externalPrompt(
    PromptContentType type, {
    String outputLanguage = 'source',
    String sourceText =
        'The cell is the basic unit of life. الخلية وحدة الحياة.',
  }) {
    return library.buildExternalPrompt(
      contentType: type,
      questionCount: 5,
      outputLanguage: outputLanguage,
      difficulty: QuestionDifficulty.medium,
      sourceText: sourceText,
    );
  }

  test('same as source language preserves source language and meaning rules',
      () {
    final String prompt = engine.buildRequest(
      request: request('source'),
      batchNumber: 1,
      batchCount: 1,
      batchSize: 10,
      alreadyTested: const <String>[],
    );
    expect(prompt, contains('same as source material'));
    expect(prompt, contains('do not automatically translate'));
    expect(prompt, contains('without changing the original meaning'));
    expect(prompt, contains('preserve both as they appear'));
    expect(prompt, contains('do not invent one'));
  });

  test(
      'all eight content types respect same-as-source without conflicting rules',
      () {
    for (final PromptContentType type in PromptContentType.values) {
      for (final String prompt in <String>[
        internalPrompt(type),
        externalPrompt(type),
      ]) {
        expect(prompt, contains('same as source material'), reason: type.name);
        if (type == PromptContentType.englishTerminology) {
          final String lower = prompt.toLowerCase();
          expect(lower,
              contains('correct_answer must still be the exact english term'),
              reason: type.name);
          expect(lower, contains('extraction is not translation'),
              reason: type.name);
          expect(lower, contains('never return explanatory sentences'),
              reason: type.name);
          expect(prompt, contains('add Arabic translations'),
              reason: type.name);
          expect(prompt, isNot(contains('Output language: ar')),
              reason: type.name);
        } else {
          expect(prompt, contains('do not automatically translate'),
              reason: type.name);
          expect(prompt, contains('do not invent'), reason: type.name);
          expect(
              prompt,
              isNot(contains(
                  'correct_answer must remain the exact English term')),
              reason: type.name);
        }
      }
    }
  });

  test('terminology rules stay valid for Arabic, English and bilingual sources',
      () {
    for (final String source in <String>[
      'الخلية وحدة بناء الكائن الحي.',
      'The cell is the basic unit of life.',
      'تستخدم الخلية Cell Membrane في تنظيم الدخول.',
      'توجد DNA replication داخل النواة.',
    ]) {
      for (final String prompt in <String>[
        internalPrompt(PromptContentType.englishTerminology,
            sourceText: source),
        externalPrompt(PromptContentType.englishTerminology,
            sourceText: source),
      ]) {
        expect(prompt, contains(source));
        expect(
            prompt,
            contains(
                'Extract only English terminology literally present in the original Arabic source.'));
        expect(prompt, contains('Never translate Arabic words into English.'));
        expect(
          prompt,
          contains('English-only or bilingual'),
        );
        expect(prompt, contains('add Arabic translations'));
      }
    }
  });

  test('terminology parser rejects translated/mixed/sentence answers', () {
    const String source =
        'تستخدم الخلية Cell Membrane في تنظيم الدخول. E. coli بكتيريا شائعة.';
    final AiGenerationRequest terminologyRequest = requestForType(
      PromptContentType.englishTerminology,
      sourceText: source,
    );
    Map<String, Object?> row(String answer) => <String, Object?>{
          'question': 'ما المصطلح الإنجليزي الموجود حرفيًا؟',
          'source_language': 'ar',
          'target_language': 'en',
          'correct_answer': answer,
          'accepted_answers': <String>[],
          'learning_objective': 'Extract a literal English term',
        };
    AiBatchParseResult parse(String answer) => parser.parse(
          raw: jsonEncode(<String, Object?>{
            'questions': <Map<String, Object?>>[row(answer)],
          }),
          request: terminologyRequest,
        );

    final AiBatchParseResult valid = parse('Cell Membrane');
    expect(valid.issues, isEmpty);
    expect(valid.questions.single.answerText, 'Cell Membrane');

    // Scientific terms may contain internal periods (for example E. coli),
    // while trailing periods and sentence boundaries remain invalid.
    final AiBatchParseResult periodTerm = parse('E. coli');
    expect(periodTerm.issues, isEmpty);
    expect(periodTerm.questions.single.answerText, 'E. coli');

    for (final String invalid in <String>[
      'Cell Membrane.',
      'E. coli.',
      'Cell Membrane الخلية',
      'This is a long explanatory sentence about the Cell Membrane in biology',
      'This is a sentence. Another sentence',
      'الخلية',
    ]) {
      final AiBatchParseResult result = parse(invalid);
      expect(result.questions, isEmpty, reason: invalid);
      expect(result.issues, isNotEmpty, reason: invalid);
    }

    // Native PDFs validate terminology against knowledge-map quotes (no
    // exemption); sentence/Arabic/mixed answers are still rejected.
    const AiGenerationRequest pdfRequest = AiGenerationRequest(
      materialId: 1,
      materialTitle: 'Biology',
      questionType: AiQuestionType.translationWriting,
      questionCount: 1,
      difficulty: QuestionDifficulty.medium,
      outputLanguage: 'source',
      lectureTitle: 'Cell biology',
      sourceKind: 'pdf',
      sourceText: '',
      sourceQuotes: <String>['Cell Membrane is in the source.'],
    );
    AiBatchParseResult parsePdf(String answer) => parser.parse(
          raw: jsonEncode(<String, Object?>{
            'questions': <Map<String, Object?>>[row(answer)],
          }),
          request: pdfRequest,
        );
    expect(parsePdf('Cell Membrane').issues, isEmpty);
    expect(parsePdf('Cell Membrane.').questions, isEmpty);
    expect(parsePdf('Cell Membrane الخلية').questions, isEmpty);
  });

  test(
      'PDF sources with unknown language metadata tell the model to follow '
      'the source language', () {
    for (final PromptContentType type in <PromptContentType>[
      PromptContentType.multipleChoice,
      PromptContentType.englishTerminology,
      PromptContentType.flashcards,
    ]) {
      final AiQuestionType aiType =
          PromptTemplateLibrary.aiQuestionTypeFor(type);
      final AiGenerationRequest request = AiGenerationRequest(
        materialId: 1,
        materialTitle: 'Arabic PDF',
        questionType: aiType,
        resourceKind:
            type == PromptContentType.flashcards ? 'flashcards' : 'questions',
        questionCount: 5,
        difficulty: QuestionDifficulty.medium,
        outputLanguage: 'source',
        lectureTitle: 'Arabic PDF',
        sourceKind: 'pdf',
        sourceText: '',
      );
      final String internal = type == PromptContentType.flashcards
          ? engine.buildFlashcardRequest(
              request: request,
              batchNumber: 1,
              batchCount: 1,
              batchSize: 5,
              alreadyTested: const <String>[],
            )
          : engine.buildRequest(
              request: request,
              batchNumber: 1,
              batchCount: 1,
              batchSize: 5,
              alreadyTested: const <String>[],
            );
      final String external = library.buildExternalPrompt(
        contentType: type,
        questionCount: 5,
        outputLanguage: 'source',
        sourceKind: 'pdf',
        sourceText: '',
      );
      for (final String prompt in <String>[internal, external]) {
        expect(prompt, contains('Source language metadata may be unknown'),
            reason: type.name);
        expect(prompt, contains('follow'), reason: type.name);
        expect(prompt, contains('default to English'), reason: type.name);
      }
    }
  });

  test('explicit Arabic and English choices remain translation-capable', () {
    for (final PromptContentType type in PromptContentType.values) {
      for (final String language in <String>['ar', 'en']) {
        final String prompt = internalPrompt(
          type,
          outputLanguage: language,
        );
        expect(prompt, contains('Output language: $language'),
            reason: '${type.name} $language');
        expect(
            prompt, isNot(contains('Output language: same as source material')),
            reason: '${type.name} $language');
      }
    }
  });
}
