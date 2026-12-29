import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/domain/entities/ai_generated_question.dart';
import 'package:khiarati/domain/entities/ai_generation_request.dart';
import 'package:khiarati/domain/entities/ai_question_type.dart';
import 'package:khiarati/domain/entities/question_difficulty.dart';
import 'package:khiarati/domain/services/ai_generated_questions_parser.dart';
import 'package:khiarati/domain/services/ai_prompt_engine.dart';
import 'package:khiarati/domain/services/page_processing.dart';
import 'package:khiarati/domain/services/prompt_templates.dart';
import 'package:khiarati/domain/services/question_deduplicator.dart';

void main() {
  const AiGeneratedQuestionsParser parser = AiGeneratedQuestionsParser();
  const AiPromptEngine engine = AiPromptEngine();
  const PromptTemplateLibrary library = PromptTemplateLibrary();

  AiGenerationRequest request(
    AiQuestionType type, {
    int count = 5,
    String source = 'The cell is the basic unit of life.',
  }) {
    return AiGenerationRequest(
      materialId: 1,
      materialTitle: 'Biology',
      questionType: type,
      questionCount: count,
      difficulty: QuestionDifficulty.medium,
      outputLanguage: 'en',
      lectureTitle: 'Cell biology',
      sourceKind: 'text',
      sourceText: source,
    );
  }

  String batch(List<Map<String, Object?>> rows) =>
      jsonEncode(<String, Object?>{'questions': rows});

  AiBatchParseResult parseRows(
    AiQuestionType type,
    List<Map<String, Object?>> rows,
  ) {
    return parser.parse(raw: batch(rows), request: request(type));
  }

  String internalPrompt(AiQuestionType type, {int count = 5}) {
    return engine.buildRequest(
      request: request(type, count: count),
      batchNumber: 1,
      batchCount: 1,
      batchSize: 3,
      alreadyTested: const <String>['Previously tested objective'],
    );
  }

  String externalPrompt(
    PromptContentType type, {
    int count = 7,
    String difficulty = 'hard',
  }) {
    return library.buildExternalPrompt(
      contentType: type,
      questionCount: count,
      outputLanguage: 'ar',
      difficulty: QuestionDifficulty.fromName(difficulty),
      lectureTitle: 'Cell biology',
      sourceText: 'The cell is the basic unit of life.',
    );
  }

  group('TASK 03 True/False', () {
    test('internal and external prompts contain all mandatory rules', () {
      final String internal = internalPrompt(AiQuestionType.trueFalse);
      final String external =
          externalPrompt(PromptContentType.trueFalse, count: 6);
      for (final String prompt in <String>[internal, external]) {
        for (final String rule in <String>[
          'self-contained',
          'judged using the supplied source alone',
          'one meaningful concept',
          'double negatives',
          'vague qualifiers',
          'trick questions',
          'plausible',
          'identifies and corrects the false part',
          'balance between true and false',
          'non-empty explanation',
          'return fewer valid items rather than invent filler',
          'Use only facts directly supported by the supplied source',
          'Avoid duplicate statements',
        ]) {
          expect(prompt, contains(rule), reason: rule);
        }
        expect(prompt, contains('"correct_answer"'));
        expect(prompt, contains('"explanation"'));
        expect(prompt, contains('"learning_objective"'));
      }
      expect(internal, contains('Questions requested in this batch: 3'));
      expect(internal, contains('Difficulty: medium'));
      expect(internal, contains('Output language: en'));
      expect(internal, contains('Cell biology'));
      expect(internal, contains('The cell is the basic unit of life.'));
      expect(
          external, contains('Requested question count: exactly 6 questions'));
      expect(external, contains('Output language: ar'));
      expect(external, contains('Difficulty: "hard"'));
    });

    test('truth values, schema and required explanation are validated', () {
      final Map<String, Object?> trueRow = <String, Object?>{
        'question': 'The cell is the basic unit of life.',
        'correct_answer': 'True',
        'explanation': 'The source states this directly.',
        'learning_objective': 'Cell definition',
      };
      final Map<String, Object?> falseRow = <String, Object?>{
        'question': 'Plants have no cell wall.',
        'correct_answer': 'False',
        'explanation': 'Plants have cell walls.',
        'learning_objective': 'Plant cell structure',
      };
      final AiBatchParseResult valid = parseRows(
        AiQuestionType.trueFalse,
        <Map<String, Object?>>[trueRow, falseRow],
      );
      expect(valid.issues, isEmpty);
      expect(valid.questions.length, 2);
      expect(valid.questions.first.options, <String>['True', 'False']);
      expect(valid.questions.first.correctAnswerIndex, 0);
      expect(valid.questions.last.correctAnswerIndex, 1);

      final Map<String, Object?> badTruth = <String, Object?>{
        ...trueRow,
        'correct_answer': 'Maybe',
      };
      final AiBatchParseResult invalidTruth = parseRows(
        AiQuestionType.trueFalse,
        <Map<String, Object?>>[badTruth],
      );
      expect(invalidTruth.questions, isEmpty);
      expect(invalidTruth.issues.single, contains('True or False'));

      final Map<String, Object?> missingExplanation = <String, Object?>{
        ...trueRow,
      }..remove('explanation');
      final AiBatchParseResult missing = parseRows(
        AiQuestionType.trueFalse,
        <Map<String, Object?>>[missingExplanation],
      );
      expect(missing.questions, isEmpty);
      expect(missing.issues.single, contains('must include an explanation'));

      final Map<String, Object?> blankExplanation = <String, Object?>{
        ...trueRow,
        'explanation': '   ',
      };
      final AiBatchParseResult blank = parseRows(
        AiQuestionType.trueFalse,
        <Map<String, Object?>>[blankExplanation],
      );
      expect(blank.questions, isEmpty);
      expect(blank.issues.single, contains('must include an explanation'));
    });

    test('duplicate true/false items are filtered deterministically', () {
      const QuestionDeduplicator dedupe = QuestionDeduplicator();
      const AiGeneratedQuestion first = AiGeneratedQuestion(
        question: 'The cell is the basic unit of life.',
        correctAnswer: 'True',
        questionType: AiQuestionType.trueFalse,
        difficulty: QuestionDifficulty.medium,
        options: <String>['True', 'False'],
        explanation: 'The source states this directly.',
        learningObjective: 'Cell definition',
      );
      const AiGeneratedQuestion duplicate = AiGeneratedQuestion(
        question: 'The cell is the basic unit of life',
        correctAnswer: 'true',
        questionType: AiQuestionType.trueFalse,
        difficulty: QuestionDifficulty.medium,
        options: <String>['True', 'False'],
        explanation: 'The source states this directly.',
        learningObjective: 'Cell definition',
      );
      final List<AiGeneratedQuestion> accepted = dedupe.filter(
        <AiGeneratedQuestion>[first, duplicate],
        existing: const <DedupeRecord>[],
      );
      expect(accepted.length, 1);
    });
  });

  group('TASK 04 Fill in the Blank', () {
    test('internal and external prompts contain all mandatory rules', () {
      final String internal = internalPrompt(AiQuestionType.fillBlank);
      final String external =
          externalPrompt(PromptContentType.fillBlank, count: 8);
      for (final String prompt in <String>[internal, external]) {
        for (final String rule in <String>[
          'meaningful, complete educational sentence',
          'one clearly identifiable missing word, phrase, value or concept',
          'exactly one clearly marked blank',
          'fair and unambiguous',
          'multiple equally valid answers',
          'accepted_answers',
          'Preserve exact terminology, spelling, numbers, symbols, units',
          'do not require information absent from the source',
          'actual existing fill-in-the-blank JSON schema',
          'not the MCQ/KQ2 schema',
          'return fewer valid items rather than invent filler',
          'Avoid duplicate sentences',
        ]) {
          expect(prompt, contains(rule), reason: rule);
        }
        expect(prompt, contains('"accepted_answers"'));
        expect(prompt, contains('"learning_objective"'));
        expect(prompt, isNot(contains('"f": "KQ2"')));
      }
      expect(internal, contains('The cell is the basic unit of life.'));
      expect(
          external, contains('Requested question count: exactly 8 questions'));
      expect(external, contains('Output language: ar'));
      expect(external, contains('Difficulty: "hard"'));
    });

    test('blank placement, answer validity and schema are validated', () {
      final Map<String, Object?> validRow = <String, Object?>{
        'question': 'The basic unit of life is the ______.',
        'correct_answer': 'cell',
        'accepted_answers': <String>['the cell'],
        'learning_objective': 'Cell definition',
      };
      final AiBatchParseResult valid = parseRows(
        AiQuestionType.fillBlank,
        <Map<String, Object?>>[validRow],
      );
      expect(valid.issues, isEmpty);
      expect(valid.questions.length, 1);
      expect(valid.questions.single.answerText, 'cell');
      expect(valid.questions.single.acceptedAnswers, <String>['the cell']);
      expect(valid.questions.single.options, isEmpty);

      final Map<String, Object?> missingBlank = <String, Object?>{
        ...validRow,
        'question': 'The basic unit of life is the cell.',
      };
      final AiBatchParseResult noBlank = parseRows(
        AiQuestionType.fillBlank,
        <Map<String, Object?>>[missingBlank],
      );
      expect(noBlank.questions, isEmpty);
      expect(
          noBlank.issues.single, contains('exactly one clearly marked blank'));

      final Map<String, Object?> multipleBlanks = <String, Object?>{
        ...validRow,
        'question': 'The ______ is the ______ of life.',
      };
      final AiBatchParseResult twoBlanks = parseRows(
        AiQuestionType.fillBlank,
        <Map<String, Object?>>[multipleBlanks],
      );
      expect(twoBlanks.questions, isEmpty);
      expect(
        twoBlanks.issues.single,
        contains('exactly one clearly marked blank'),
      );

      final Map<String, Object?> emptyAnswer = <String, Object?>{
        ...validRow,
        'correct_answer': '   ',
      };
      final AiBatchParseResult noAnswer = parseRows(
        AiQuestionType.fillBlank,
        <Map<String, Object?>>[emptyAnswer],
      );
      expect(noAnswer.questions, isEmpty);
      expect(noAnswer.issues.join(' '), contains('no correct answer'));

      final Map<String, Object?> missingQuestion = <String, Object?>{
        ...validRow,
      }..remove('question');
      final AiBatchParseResult noQuestion = parseRows(
        AiQuestionType.fillBlank,
        <Map<String, Object?>>[missingQuestion],
      );
      expect(noQuestion.questions, isEmpty);
      expect(noQuestion.issues.join(' '), contains('no question text'));
    });

    test('duplicate fill-in-the-blank items are filtered deterministically',
        () {
      const QuestionDeduplicator dedupe = QuestionDeduplicator();
      const AiGeneratedQuestion first = AiGeneratedQuestion(
        question: 'The basic unit of life is the ______.',
        correctAnswer: 'cell',
        questionType: AiQuestionType.fillBlank,
        difficulty: QuestionDifficulty.medium,
        learningObjective: 'Cell definition',
      );
      const AiGeneratedQuestion duplicate = AiGeneratedQuestion(
        question: 'the basic unit of life is the ______',
        correctAnswer: 'the cell',
        questionType: AiQuestionType.fillBlank,
        difficulty: QuestionDifficulty.medium,
        learningObjective: 'Cell definition',
      );
      final List<AiGeneratedQuestion> accepted = dedupe.filter(
        <AiGeneratedQuestion>[first, duplicate],
        existing: const <DedupeRecord>[],
      );
      expect(accepted.length, 1);
    });
  });

  group('TASK 05 Open-ended Questions and Answers', () {
    test('internal and external prompts contain all mandatory rules', () {
      final String internal = internalPrompt(AiQuestionType.questionAnswer);
      final String external =
          externalPrompt(PromptContentType.questionAnswer, count: 9);
      for (final String prompt in <String>[internal, external]) {
        for (final String rule in <String>[
          'one focused question per item requiring a meaningful written answer',
          'directly addresses the question',
          'essential source-supported points',
          'vague, excessively broad, compound, multi-part, repetitive',
          'matching answer depth to the requested difficulty',
          'Do not require outside facts, external knowledge, invented examples',
          'State a clear learning objective',
          'Avoid duplicate questions',
          'exact existing open-ended Q&A JSON schema',
          'not use the MCQ/KQ2 schema',
          'return fewer valid questions rather than invent facts or filler',
        ]) {
          expect(prompt, contains(rule), reason: rule);
        }
        expect(prompt, contains('"question"'));
        expect(prompt, contains('"correct_answer"'));
        expect(prompt, contains('"learning_objective"'));
        expect(prompt, isNot(contains('"f": "KQ2"')));
      }
      expect(internal, contains('The cell is the basic unit of life.'));
      expect(
          external, contains('Requested question count: exactly 9 questions'));
      expect(external, contains('Output language: ar'));
      expect(external, contains('Difficulty: "hard"'));
    });

    test('schema, completeness, empty content and duplicates are validated',
        () {
      final Map<String, Object?> validRow = <String, Object?>{
        'question': 'What is the basic unit of life?',
        'correct_answer': 'The cell',
        'learning_objective': 'Cell definition',
      };
      final AiBatchParseResult valid = parseRows(
        AiQuestionType.questionAnswer,
        <Map<String, Object?>>[validRow],
      );
      expect(valid.issues, isEmpty);
      expect(valid.questions.single.question, contains('basic unit of life'));
      expect(valid.questions.single.answerText, 'The cell');
      expect(valid.questions.single.learningObjective, 'Cell definition');

      final Map<String, Object?> emptyQuestion = <String, Object?>{
        ...validRow,
        'question': '   ',
      };
      final AiBatchParseResult noQuestion = parseRows(
        AiQuestionType.questionAnswer,
        <Map<String, Object?>>[emptyQuestion],
      );
      expect(noQuestion.questions, isEmpty);
      expect(noQuestion.issues.join(' '), contains('no question text'));

      final Map<String, Object?> emptyAnswer = <String, Object?>{
        ...validRow,
        'correct_answer': '',
      };
      final AiBatchParseResult noAnswer = parseRows(
        AiQuestionType.questionAnswer,
        <Map<String, Object?>>[emptyAnswer],
      );
      expect(noAnswer.questions, isEmpty);
      expect(noAnswer.issues.join(' '), contains('no correct answer'));

      const QuestionDeduplicator dedupe = QuestionDeduplicator();
      const AiGeneratedQuestion first = AiGeneratedQuestion(
        question: 'What is the basic unit of life?',
        correctAnswer: 'The cell',
        questionType: AiQuestionType.questionAnswer,
        difficulty: QuestionDifficulty.medium,
        learningObjective: 'Cell definition',
      );
      const AiGeneratedQuestion duplicate = AiGeneratedQuestion(
        question: 'what is the basic unit of life',
        correctAnswer: 'the cell',
        questionType: AiQuestionType.questionAnswer,
        difficulty: QuestionDifficulty.medium,
        learningObjective: 'Cell definition',
      );
      final List<AiGeneratedQuestion> accepted = dedupe.filter(
        <AiGeneratedQuestion>[first, duplicate],
        existing: const <DedupeRecord>[],
      );
      expect(accepted.length, 1);
    });
  });

  group('TASK 06 English Terminology Extraction', () {
    test('internal and external prompts enforce literal extraction rules', () {
      final String internal = internalPrompt(AiQuestionType.translationWriting);
      final String external = externalPrompt(
        PromptContentType.englishTerminology,
        count: 10,
      );
      for (final String prompt in <String>[internal, external]) {
        for (final String rule in <String>[
          'Extract only English terminology literally present in the original Arabic source.',
          'Never translate Arabic words into English.',
          'Never invent English terms.',
          'Preserve exact spelling and complete multi-word terminology.',
          'Every correct_answer must pass a literal substring check against the original source text',
          'reject translated, invented, misspelled or non-literal terms',
          'During page-by-page processing, extract only from the current page\'s original text',
          'Preserve page number and source reference where available',
          'return fewer valid items and report that fact honestly',
          'actual existing English terminology JSON schema',
          'not use the MCQ/KQ2 schema',
        ]) {
          expect(prompt, contains(rule), reason: rule);
        }
        expect(prompt, contains('"source_language"'));
        expect(prompt, contains('"target_language"'));
        expect(prompt, contains('"correct_answer"'));
        expect(prompt, isNot(contains('"f": "KQ2"')));
      }
      expect(internal, contains('Source language: ar'));
      expect(internal, contains('Target language: en'));
      expect(
          external, contains('Requested question count: exactly 10 questions'));
      expect(external, contains('Source language: ar'));
      expect(external, contains('Target language: en'));
    });

    test('literal terms pass and translated/invented/misspelled terms fail',
        () {
      const String arabicSource =
          'تستخدم الخلية Cell Membrane في تنظيم الدخول.';
      const AiGenerationRequest terminologyRequest = AiGenerationRequest(
        materialId: 1,
        materialTitle: 'Biology',
        questionType: AiQuestionType.translationWriting,
        questionCount: 5,
        difficulty: QuestionDifficulty.medium,
        outputLanguage: 'ar',
        lectureTitle: 'Cell biology',
        sourceKind: 'text',
        sourceText: arabicSource,
        sourceLanguage: 'ar',
        targetLanguage: 'en',
      );
      Map<String, Object?> row(String answer,
              {List<String> accepted = const <String>[]}) =>
          <String, Object?>{
            'question': 'ما المصطلح الإنجليزي الموجود حرفيًا؟',
            'source_language': 'ar',
            'target_language': 'en',
            'correct_answer': answer,
            'accepted_answers': accepted,
            'learning_objective': 'Extract a literal English term',
          };

      final AiBatchParseResult valid = parser.parse(
        raw: batch(<Map<String, Object?>>[
          row('Cell Membrane', accepted: <String>['Cell Membrane']),
        ]),
        request: terminologyRequest,
      );
      expect(valid.issues, isEmpty);
      expect(valid.questions.single.answerText, 'Cell Membrane');
      expect(valid.questions.single.sourceLanguage, 'ar');
      expect(valid.questions.single.targetLanguage, 'en');

      for (final Map<String, Object?> invalidRow in <Map<String, Object?>>[
        row('Nucleus'), // invented/translated, not literally present
        row('Cell Membrain'), // misspelled
        row('الخلية'), // Arabic word, not an English term
      ]) {
        final AiBatchParseResult result = parser.parse(
          raw: batch(<Map<String, Object?>>[invalidRow]),
          request: terminologyRequest,
        );
        expect(result.questions, isEmpty);
        expect(result.issues, isNotEmpty);
      }

      final AiBatchParseResult badAccepted = parser.parse(
        raw: batch(<Map<String, Object?>>[
          row('Cell Membrane', accepted: <String>['Cell Wall']),
        ]),
        request: terminologyRequest,
      );
      expect(badAccepted.questions, isEmpty);
      expect(
        badAccepted.issues.join(' '),
        contains('accepted_answers must appear literally'),
      );

      final AiBatchParseResult emptyAnswer = parser.parse(
        raw: batch(<Map<String, Object?>>[row('')]),
        request: terminologyRequest,
      );
      expect(emptyAnswer.questions, isEmpty);
      expect(emptyAnswer.issues.join(' '), contains('no correct answer'));
    });

    test('duplicate terminology items are filtered deterministically', () {
      const QuestionDeduplicator dedupe = QuestionDeduplicator();
      const AiGeneratedQuestion first = AiGeneratedQuestion(
        question: 'ما المصطلح الإنجليزي الموجود حرفيًا؟',
        correctAnswer: 'Cell Membrane',
        questionType: AiQuestionType.translationWriting,
        difficulty: QuestionDifficulty.medium,
        learningObjective: 'Extract a literal English term',
      );
      const AiGeneratedQuestion duplicate = AiGeneratedQuestion(
        question: 'ما المصطلح الإنجليزي الموجود حرفيًا',
        correctAnswer: 'cell membrane',
        questionType: AiQuestionType.translationWriting,
        difficulty: QuestionDifficulty.medium,
        learningObjective: 'Extract a literal English term',
      );
      final List<AiGeneratedQuestion> accepted = dedupe.filter(
        <AiGeneratedQuestion>[first, duplicate],
        existing: const <DedupeRecord>[],
      );
      expect(accepted.length, 1);
    });

    test('D6: terminology extraction fails closed without source text', () {
      const AiGeneratedQuestionsParser parser = AiGeneratedQuestionsParser();
      const AiGenerationRequest request = AiGenerationRequest(
        materialId: 1,
        materialTitle: 'Biology',
        questionType: AiQuestionType.translationWriting,
        questionCount: 1,
        difficulty: QuestionDifficulty.medium,
        outputLanguage: 'ar',
        lectureTitle: 'Cell biology',
        sourceKind: 'text',
        sourceText: '',
        sourceLanguage: 'ar',
        targetLanguage: 'en',
      );
      final AiBatchParseResult parsed = parser.parse(
        raw: jsonEncode(<String, Object?>{
          'questions': <Map<String, Object?>>[
            <String, Object?>{
              'question': 'ما المصطلح الإنجليزي؟',
              'source_language': 'ar',
              'target_language': 'en',
              'correct_answer': 'Cell Membrane',
              'accepted_answers': <String>[],
              'learning_objective': 'Extract literal term',
            },
          ],
        }),
        request: request,
      );
      expect(parsed.questions, isEmpty);
      expect(parsed.issues.join(' '), contains('source'));
    });

    test('D6 regression: native PDF terminology accepts without literal check',
        () {
      const AiGeneratedQuestionsParser parser = AiGeneratedQuestionsParser();
      const AiGenerationRequest request = AiGenerationRequest(
        materialId: 1,
        materialTitle: 'Biology',
        questionType: AiQuestionType.translationWriting,
        questionCount: 1,
        difficulty: QuestionDifficulty.medium,
        outputLanguage: 'ar',
        lectureTitle: 'Cell biology',
        sourceKind: 'pdf',
        sourceText: '',
        sourceLanguage: 'ar',
        targetLanguage: 'en',
      );
      final AiBatchParseResult parsed = parser.parse(
        raw: jsonEncode(<String, Object?>{
          'questions': <Map<String, Object?>>[
            <String, Object?>{
              'question': 'ما المصطلح الإنجليزي؟',
              'source_language': 'ar',
              'target_language': 'en',
              'correct_answer': 'Cell Membrane',
              'accepted_answers': <String>[],
              'learning_objective': 'Extract literal term',
            },
          ],
        }),
        request: request,
      );
      expect(parsed.issues, isEmpty);
      expect(parsed.questions.single.answerText, 'Cell Membrane');
    });

    test('D6: terminology validates against source quotes without text', () {
      const AiGeneratedQuestionsParser parser = AiGeneratedQuestionsParser();
      const AiGenerationRequest request = AiGenerationRequest(
        materialId: 1,
        materialTitle: 'Biology',
        questionType: AiQuestionType.translationWriting,
        questionCount: 1,
        difficulty: QuestionDifficulty.medium,
        outputLanguage: 'ar',
        lectureTitle: 'Cell biology',
        sourceKind: 'pdf',
        sourceText: '',
        sourceLanguage: 'ar',
        targetLanguage: 'en',
        sourceQuotes: <String>['تستخدم الخلية Cell Membrane في تنظيم الدخول.'],
      );
      String rawFor(String answer) => jsonEncode(<String, Object?>{
            'questions': <Map<String, Object?>>[
              <String, Object?>{
                'question': 'ما المصطلح الإنجليزي؟',
                'source_language': 'ar',
                'target_language': 'en',
                'correct_answer': answer,
                'accepted_answers': <String>[],
                'learning_objective': 'Extract literal term',
              },
            ],
          });
      final AiBatchParseResult valid = parser.parse(
        raw: rawFor('Cell Membrane'),
        request: request,
      );
      expect(valid.issues, isEmpty);
      expect(valid.questions.single.answerText, 'Cell Membrane');
      final AiBatchParseResult invalid = parser.parse(
        raw: rawFor('Cell Wall'),
        request: request,
      );
      expect(invalid.questions, isEmpty);
      expect(invalid.issues.join(' '), contains('literally'));
    });
  });

  group('TASK 07 Definitions', () {
    test('internal and external prompts contain all mandatory rules', () {
      final String internal = internalPrompt(AiQuestionType.definitions);
      final String external =
          externalPrompt(PromptContentType.definitions, count: 11);
      for (final String prompt in <String>[internal, external]) {
        for (final String rule in <String>[
          'Select meaningful concepts actually present in the supplied source',
          'Preserve the exact scientific or educational meaning',
          'do not merge distinct concepts or add unsupported synonyms',
          'do not add definitions from general knowledge',
          'avoid circular definitions',
          'Include the exact source term in the term field',
          'Avoid duplicate terms, duplicate definitions',
          'exact existing definitions JSON schema',
          'not use the MCQ/KQ2 schema',
          'return fewer valid definitions rather than invent or repeat entries',
        ]) {
          expect(prompt, contains(rule), reason: rule);
        }
        expect(prompt, contains('"term"'));
        expect(prompt, contains('"correct_answer"'));
        expect(prompt, contains('"learning_objective"'));
        expect(prompt, isNot(contains('"f": "KQ2"')));
      }
      expect(internal, contains('The cell is the basic unit of life.'));
      expect(
          external, contains('Requested question count: exactly 11 questions'));
      expect(external, contains('Output language: ar'));
      expect(external, contains('Difficulty: "hard"'));
    });

    test('schema, term presence, completeness and duplicates are validated',
        () {
      final Map<String, Object?> validRow = <String, Object?>{
        'question': 'Define the following term: cell',
        'term': 'Cell',
        'correct_answer': 'The basic structural unit of life.',
        'learning_objective': 'Cell definition',
      };
      final AiBatchParseResult valid = parseRows(
        AiQuestionType.definitions,
        <Map<String, Object?>>[validRow],
      );
      expect(valid.issues, isEmpty);
      expect(valid.questions.single.term, 'Cell');
      expect(valid.questions.single.answerText, contains('structural unit'));

      final Map<String, Object?> missingTerm = <String, Object?>{
        ...validRow,
      }..remove('term');
      final AiBatchParseResult noTerm = parseRows(
        AiQuestionType.definitions,
        <Map<String, Object?>>[missingTerm],
      );
      expect(noTerm.questions, isEmpty);
      expect(noTerm.issues.single, contains('must include a term'));

      final Map<String, Object?> unsupportedTerm = <String, Object?>{
        ...validRow,
        'term': 'Mitochondrion',
      };
      final AiBatchParseResult notInSource = parseRows(
        AiQuestionType.definitions,
        <Map<String, Object?>>[unsupportedTerm],
      );
      expect(notInSource.questions, isEmpty);
      expect(
        notInSource.issues.single,
        contains('term must be present in the supplied source'),
      );

      final Map<String, Object?> emptyAnswer = <String, Object?>{
        ...validRow,
        'correct_answer': '   ',
      };
      final AiBatchParseResult noAnswer = parseRows(
        AiQuestionType.definitions,
        <Map<String, Object?>>[emptyAnswer],
      );
      expect(noAnswer.questions, isEmpty);
      expect(noAnswer.issues.join(' '), contains('no correct answer'));

      final Map<String, Object?> schema =
          engine.responseSchema(AiQuestionType.definitions);
      final Map<String, Object?> props =
          (schema['properties']! as Map).cast<String, Object?>();
      final Map<String, Object?> questions =
          (props['questions']! as Map).cast<String, Object?>();
      final Map<String, Object?> items =
          (questions['items']! as Map).cast<String, Object?>();
      final List<String> required = (items['required']! as List).cast<String>();
      expect(required, contains('term'));

      const QuestionDeduplicator dedupe = QuestionDeduplicator();
      const AiGeneratedQuestion first = AiGeneratedQuestion(
        question: 'Define the following term: cell',
        correctAnswer: 'The basic structural unit of life.',
        questionType: AiQuestionType.definitions,
        difficulty: QuestionDifficulty.medium,
        term: 'Cell',
        learningObjective: 'Cell definition',
      );
      const AiGeneratedQuestion duplicate = AiGeneratedQuestion(
        question: 'Define the following term: cell',
        correctAnswer: 'the basic structural unit of life',
        questionType: AiQuestionType.definitions,
        difficulty: QuestionDifficulty.medium,
        term: 'cell',
        learningObjective: 'Cell definition',
      );
      final List<AiGeneratedQuestion> accepted = dedupe.filter(
        <AiGeneratedQuestion>[first, duplicate],
        existing: const <DedupeRecord>[],
      );
      expect(accepted.length, 1);
    });
  });

  group('TASK 08 Understanding and Analysis', () {
    test('internal and external prompts contain all mandatory rules', () {
      final String internal =
          internalPrompt(AiQuestionType.understandingAnalysis);
      final String external =
          externalPrompt(PromptContentType.understandingAnalysis, count: 12);
      for (final String prompt in <String>[internal, external]) {
        for (final String rule in <String>[
          'comprehension, relationships, comparison, interpretation, cause/effect, classification or reasoning',
          'require understanding rather than merely copying a sentence from the source',
          'one focused analytical task at a time',
          'derivable from the supplied material',
          'Avoid requiring external knowledge, outside facts, unstated assumptions, speculative causal relationships or personal opinion.',
          'non-empty explanation',
          'Avoid trivial recall questions and superficial rewordings',
          'Match the reasoning complexity to the selected difficulty',
          'Avoid duplicate questions',
          'exact existing understanding-and-analysis JSON schema',
          'not use the MCQ/KQ2 schema',
          'return fewer valid questions rather than invent content',
        ]) {
          expect(prompt, contains(rule), reason: rule);
        }
        expect(prompt, contains('"explanation"'));
        expect(prompt, contains('"correct_answer"'));
        expect(prompt, contains('"learning_objective"'));
        expect(prompt, isNot(contains('"f": "KQ2"')));
      }
      expect(internal, contains('The cell is the basic unit of life.'));
      expect(
          external, contains('Requested question count: exactly 12 questions'));
      expect(external, contains('Output language: ar'));
      expect(external, contains('Difficulty: "hard"'));
    });

    test('schema, answer presence, explanation and duplicates are validated',
        () {
      final Map<String, Object?> validRow = <String, Object?>{
        'question': 'Why is the cell considered the basic unit of life?',
        'correct_answer': 'Because all living organisms are made of cells.',
        'explanation': 'The source states this directly.',
        'learning_objective': 'Explain cell importance',
      };
      final AiBatchParseResult valid = parseRows(
        AiQuestionType.understandingAnalysis,
        <Map<String, Object?>>[validRow],
      );
      expect(valid.issues, isEmpty);
      expect(valid.questions.single.answerText, contains('living organisms'));
      expect(valid.questions.single.explanation, contains('source states'));

      final Map<String, Object?> missingExplanation = <String, Object?>{
        ...validRow,
      }..remove('explanation');
      final AiBatchParseResult noExplanation = parseRows(
        AiQuestionType.understandingAnalysis,
        <Map<String, Object?>>[missingExplanation],
      );
      expect(noExplanation.questions, isEmpty);
      expect(
        noExplanation.issues.single,
        contains('must include an explanation'),
      );

      final Map<String, Object?> emptyAnswer = <String, Object?>{
        ...validRow,
        'correct_answer': '  ',
      };
      final AiBatchParseResult noAnswer = parseRows(
        AiQuestionType.understandingAnalysis,
        <Map<String, Object?>>[emptyAnswer],
      );
      expect(noAnswer.questions, isEmpty);
      expect(noAnswer.issues.join(' '), contains('no correct answer'));

      final Map<String, Object?> schema =
          engine.responseSchema(AiQuestionType.understandingAnalysis);
      final Map<String, Object?> props =
          (schema['properties']! as Map).cast<String, Object?>();
      final Map<String, Object?> questions =
          (props['questions']! as Map).cast<String, Object?>();
      final Map<String, Object?> items =
          (questions['items']! as Map).cast<String, Object?>();
      final List<String> required = (items['required']! as List).cast<String>();
      expect(required, contains('explanation'));

      const QuestionDeduplicator dedupe = QuestionDeduplicator();
      const AiGeneratedQuestion first = AiGeneratedQuestion(
        question: 'Why is the cell considered the basic unit of life?',
        correctAnswer: 'Because all living organisms are made of cells.',
        questionType: AiQuestionType.understandingAnalysis,
        difficulty: QuestionDifficulty.medium,
        explanation: 'The source states this directly.',
        learningObjective: 'Explain cell importance',
      );
      const AiGeneratedQuestion duplicate = AiGeneratedQuestion(
        question: 'why is the cell considered the basic unit of life',
        correctAnswer: 'because all living organisms are made of cells',
        questionType: AiQuestionType.understandingAnalysis,
        difficulty: QuestionDifficulty.medium,
        explanation: 'The source states this directly.',
        learningObjective: 'Explain cell importance',
      );
      final List<AiGeneratedQuestion> accepted = dedupe.filter(
        <AiGeneratedQuestion>[first, duplicate],
        existing: const <DedupeRecord>[],
      );
      expect(accepted.length, 1);
    });
  });

  group('TASK 09 Flashcards', () {
    test('internal and external prompts contain all mandatory rules', () {
      const AiGenerationRequest flashRequest = AiGenerationRequest(
        materialId: 1,
        materialTitle: 'Biology',
        questionType: AiQuestionType.multipleChoice,
        questionCount: 8,
        difficulty: QuestionDifficulty.medium,
        outputLanguage: 'en',
        lectureTitle: 'Cell biology',
        sourceKind: 'text',
        sourceText: 'The cell is the basic unit of life.',
        resourceKind: 'flashcards',
      );
      final String internal = engine.buildFlashcardRequest(
        request: flashRequest,
        batchNumber: 1,
        batchCount: 1,
        batchSize: 3,
        alreadyTested: const <String>['Previously tested objective'],
      );
      final String external =
          externalPrompt(PromptContentType.flashcards, count: 8);
      for (final String prompt in <String>[internal, external]) {
        for (final String rule in <String>[
          'one clearly defined fact, term, relationship or concept',
          'focused, concise front',
          'concise, correct, source-grounded back',
          'Avoid trivial clues, duplicate cards, overlapping or trivially similar cards, and outside information',
          'Preserve exact terminology, values, symbols and distinctions',
          'non-empty learning_objective',
          'exact existing flashcard JSON schema',
          'not use the MCQ/KQ2 schema',
          'return fewer valid cards rather than invent filler',
        ]) {
          expect(prompt, contains(rule), reason: rule);
        }
        expect(prompt, contains('FLASHCARDS'));
        expect(prompt, contains('"cards"'));
        expect(prompt, contains('"front"'));
        expect(prompt, contains('"back"'));
        expect(prompt, contains('"learning_objective"'));
      }
      expect(internal, contains('Cards requested in this batch: 3'));
      expect(internal, contains('Difficulty: medium'));
      expect(internal, contains('Output language: en'));
      expect(internal, contains('Cell biology'));
      expect(internal, contains('The cell is the basic unit of life.'));
      expect(external, contains('Requested flashcard count: exactly 8 cards'));
      expect(external, contains('Output language: ar'));
      expect(external, contains('Difficulty: "hard"'));
    });

    test('flashcard schema, front/back completeness and duplicates are checked',
        () {
      const AiGeneratedQuestionsParser parser = AiGeneratedQuestionsParser();
      final String validJson = jsonEncode(<String, Object?>{
        'cards': <Map<String, Object?>>[
          <String, Object?>{
            'front': 'What is the basic unit of life?',
            'back': 'The cell',
            'explanation': 'Stated in the source.',
            'learning_objective': 'Cell definition',
          },
        ],
      });
      final AiFlashcardParseResult valid = parser.parseFlashcards(validJson);
      expect(valid.issues, isEmpty);
      expect(valid.cards.single.front, contains('basic unit of life'));
      expect(valid.cards.single.back, 'The cell');
      expect(valid.cards.single.learningObjective, 'Cell definition');

      final AiFlashcardParseResult missingBack = parser.parseFlashcards(
        jsonEncode(<String, Object?>{
          'cards': <Map<String, Object?>>[
            <String, Object?>{
              'front': 'Missing back',
              'learning_objective': 'Cell definition',
            },
          ],
        }),
      );
      expect(missingBack.cards, isEmpty);
      expect(missingBack.issues.single, contains('front and back'));

      final AiFlashcardParseResult missingObjective = parser.parseFlashcards(
        jsonEncode(<String, Object?>{
          'cards': <Map<String, Object?>>[
            <String, Object?>{
              'front': 'What is the basic unit of life?',
              'back': 'The cell',
            },
          ],
        }),
      );
      expect(missingObjective.cards, isEmpty);
      expect(
        missingObjective.issues.single,
        contains('must include a learning_objective'),
      );

      final Map<String, Object?> schema = engine.flashcardResponseSchema();
      final Map<String, Object?> props =
          (schema['properties']! as Map).cast<String, Object?>();
      final Map<String, Object?> cards =
          (props['cards']! as Map).cast<String, Object?>();
      final Map<String, Object?> items =
          (cards['items']! as Map).cast<String, Object?>();
      final List<String> required = (items['required']! as List).cast<String>();
      expect(required, contains('front'));
      expect(required, contains('back'));
      expect(required, contains('learning_objective'));

      const QuestionDeduplicator dedupe = QuestionDeduplicator();
      const AiGeneratedQuestion first = AiGeneratedQuestion(
        question: 'What is the basic unit of life?',
        correctAnswer: 'The cell',
        questionType: AiQuestionType.multipleChoice,
        difficulty: QuestionDifficulty.medium,
        learningObjective: 'Cell definition',
      );
      const AiGeneratedQuestion duplicate = AiGeneratedQuestion(
        question: 'what is the basic unit of life',
        correctAnswer: 'the cell',
        questionType: AiQuestionType.multipleChoice,
        difficulty: QuestionDifficulty.medium,
        learningObjective: 'Cell definition',
      );
      final List<AiGeneratedQuestion> accepted = dedupe.filter(
        <AiGeneratedQuestion>[first, duplicate],
        existing: const <DedupeRecord>[],
      );
      expect(accepted.length, 1);
    });
  });

  group('TASK 10 Global Generation Rules', () {
    test(
        'all eight tools share global rules, settings builder and traceability',
        () {
      for (final PromptContentType type in PromptContentType.values) {
        final AiQuestionType aiType =
            PromptTemplateLibrary.aiQuestionTypeFor(type);
        final AiGenerationRequest baseRequest = AiGenerationRequest(
          materialId: 1,
          materialTitle: 'Biology',
          questionType: aiType,
          questionCount: 9,
          difficulty: QuestionDifficulty.hard,
          outputLanguage: 'en',
          lectureTitle: 'Cell biology',
          sourceKind: 'text',
          sourceText: 'The cell is the basic unit of life.',
          resourceKind:
              type == PromptContentType.flashcards ? 'flashcards' : 'questions',
        );
        final String internal = type == PromptContentType.flashcards
            ? engine.buildFlashcardRequest(
                request: baseRequest,
                batchNumber: 1,
                batchCount: 1,
                batchSize: 3,
                alreadyTested: const <String>[],
              )
            : engine.buildRequest(
                request: baseRequest,
                batchNumber: 1,
                batchCount: 1,
                batchSize: 3,
                alreadyTested: const <String>[],
              );
        final String external = library.buildExternalPrompt(
          contentType: type,
          questionCount: 9,
          outputLanguage: 'en',
          difficulty: QuestionDifficulty.hard,
          lectureTitle: 'Cell biology',
          sourceText: 'The cell is the basic unit of life.',
        );
        for (final String prompt in <String>[internal, external]) {
          expect(prompt, contains(PromptTemplateLibrary.commonSystemPrompt),
              reason: type.name);
          expect(
            prompt,
            contains(PromptTemplateLibrary.specializedInstructions[type]!),
            reason: type.name,
          );
          expect(prompt, contains(PromptTemplateLibrary.sharedValidationRules),
              reason: type.name);
          expect(prompt, contains('Preserve source and page traceability'),
              reason: type.name);
          expect(prompt, contains('Apply deterministic validation'),
              reason: type.name);
          expect(prompt, contains('semantic quality'), reason: type.name);
          expect(prompt, contains('The cell is the basic unit of life.'),
              reason: type.name);
          expect(prompt, contains('Cell biology'), reason: type.name);
          expect(prompt, contains('Output language: en'), reason: type.name);
          expect(prompt, contains('Difficulty'), reason: type.name);
          expect(prompt, contains('Content type:'), reason: type.name);
          expect(prompt, isNot(contains('TODO')), reason: type.name);
          expect(prompt, isNot(contains('{{')), reason: type.name);
        }
      }
    });

    test(
        'shared settings builder preserves count, language, difficulty and source',
        () {
      final String internal = internalPrompt(
        AiQuestionType.multipleChoice,
        count: 13,
      );
      final String external = externalPrompt(
        PromptContentType.multipleChoice,
        count: 13,
        difficulty: 'easy',
      );
      expect(internal, contains('Questions requested in this batch: 3'));
      expect(internal, contains('Difficulty: medium'));
      expect(internal, contains('Output language: en'));
      expect(internal, contains('Cell biology'));
      expect(internal, contains('The cell is the basic unit of life.'));
      expect(
          external, contains('Requested question count: exactly 13 questions'));
      expect(external, contains('Difficulty: "easy"'));
      expect(external, contains('Output language: ar'));
      expect(external, contains('Cell biology'));
      expect(external, contains('The cell is the basic unit of life.'));
      expect(external, contains('"f": "KQ2"'));
      expect(external, contains('"o"'));
    });
  });

  group('TASK 12 Final integration and verification', () {
    test('all eight tools use matching templates, settings and parsers', () {
      for (final PromptContentType type in PromptContentType.values) {
        final String display = PromptTemplateLibrary.displayName(type);
        final String source = type == PromptContentType.englishTerminology
            ? 'المصدر يحتوي Cell Membrane هنا.'
            : type == PromptContentType.definitions
                ? 'The cell is the basic unit of life.'
                : 'Source material for integration.';
        final String external = library.buildExternalPrompt(
          contentType: type,
          questionCount: 4,
          outputLanguage: 'ar',
          difficulty: QuestionDifficulty.easy,
          lectureTitle: 'Final title',
          sourceText: source,
        );
        expect(external, contains(display), reason: type.name);
        expect(external, contains('Output language: ar'), reason: type.name);
        expect(external, contains('Difficulty: "easy"'), reason: type.name);
        expect(external, contains('Final title'), reason: type.name);
        expect(external, contains(source), reason: type.name);
        expect(
          external,
          contains(PromptTemplateLibrary.specializedInstructions[type]!),
          reason: type.name,
        );
        expect(external, isNot(contains('TODO')), reason: type.name);
        expect(external, isNot(contains('placeholder')), reason: type.name);

        final AiQuestionType aiType =
            PromptTemplateLibrary.aiQuestionTypeFor(type);
        final AiGenerationRequest aiRequest = AiGenerationRequest(
          materialId: 1,
          materialTitle: 'Biology',
          questionType: aiType,
          questionCount: 4,
          difficulty: QuestionDifficulty.easy,
          outputLanguage: 'ar',
          lectureTitle: 'Final title',
          sourceKind: 'text',
          sourceText: source,
          resourceKind:
              type == PromptContentType.flashcards ? 'flashcards' : 'questions',
        );
        final String internal = type == PromptContentType.flashcards
            ? engine.buildFlashcardRequest(
                request: aiRequest,
                batchNumber: 1,
                batchCount: 1,
                batchSize: 4,
                alreadyTested: const <String>[],
              )
            : engine.buildRequest(
                request: aiRequest,
                batchNumber: 1,
                batchCount: 1,
                batchSize: 4,
                alreadyTested: const <String>[],
              );
        expect(internal, contains(display), reason: type.name);
        expect(internal, contains(source), reason: type.name);
        expect(internal, contains('Final title'), reason: type.name);
        expect(
          internal,
          contains(PromptTemplateLibrary.specializedInstructions[type]!),
          reason: type.name,
        );
        expect(
          internal,
          contains(PromptTemplateLibrary.commonSystemPrompt),
          reason: type.name,
        );

        // Verify each prompt maps to a parser that accepts its actual schema.
        if (type == PromptContentType.flashcards) {
          final AiFlashcardParseResult parsed =
              parser.parseFlashcards(jsonEncode(<String, Object?>{
            'cards': <Map<String, Object?>>[
              <String, Object?>{
                'front': 'What is the cell?',
                'back': 'The basic unit of life.',
                'explanation': 'Stated in the source.',
                'learning_objective': 'Define cell',
              },
            ],
          }));
          expect(parsed.issues, isEmpty, reason: type.name);
          expect(parsed.cards.length, 1, reason: type.name);
          continue;
        }
        final Map<String, Object?> row;
        switch (type) {
          case PromptContentType.multipleChoice:
            row = <String, Object?>{
              'question': 'Which option is supported?',
              'options': <String>['Alpha', 'Bravo', 'Gamma', 'Delta'],
              'correct_answer': 'Alpha',
              'explanation': 'The source supports Alpha.',
              'learning_objective': 'Identify Alpha',
            };
            break;
          case PromptContentType.trueFalse:
            row = <String, Object?>{
              'question': 'The cell is the basic unit of life.',
              'correct_answer': 'True',
              'explanation': 'The source states this directly.',
              'learning_objective': 'Cell definition',
            };
            break;
          case PromptContentType.fillBlank:
            row = <String, Object?>{
              'question': 'The basic unit of life is the ______.',
              'correct_answer': 'cell',
              'accepted_answers': <String>['cell'],
              'learning_objective': 'Cell definition',
            };
            break;
          case PromptContentType.questionAnswer:
            row = <String, Object?>{
              'question': 'What is the basic unit of life?',
              'correct_answer': 'The cell',
              'learning_objective': 'Cell definition',
            };
            break;
          case PromptContentType.englishTerminology:
            row = <String, Object?>{
              'question': 'ما المصطلح الإنجليزي الموجود حرفيًا؟',
              'source_language': 'ar',
              'target_language': 'en',
              'correct_answer': 'Cell Membrane',
              'accepted_answers': <String>['Cell Membrane'],
              'learning_objective': 'Extract literal term',
            };
            break;
          case PromptContentType.definitions:
            row = <String, Object?>{
              'question': 'Define the following term: cell',
              'term': 'Cell',
              'correct_answer': 'The basic structural unit of life.',
              'learning_objective': 'Cell definition',
            };
            break;
          case PromptContentType.understandingAnalysis:
            row = <String, Object?>{
              'question': 'Why is the cell considered the basic unit of life?',
              'correct_answer':
                  'Because all living organisms are made of cells.',
              'explanation': 'The source states this directly.',
              'learning_objective': 'Explain cell importance',
            };
            break;
          case PromptContentType.flashcards:
            continue;
        }
        final AiBatchParseResult parsed = parser.parse(
          raw: batch(<Map<String, Object?>>[row]),
          request: AiGenerationRequest(
            materialId: 1,
            materialTitle: 'Biology',
            questionType: aiType,
            questionCount: 1,
            difficulty: QuestionDifficulty.easy,
            outputLanguage: 'ar',
            lectureTitle: 'Final title',
            sourceKind: 'text',
            sourceText: source,
            resourceKind: 'questions',
          ),
        );
        expect(parsed.issues, isEmpty, reason: type.name);
        expect(parsed.questions.length, 1, reason: type.name);
      }
    });

    test('page orchestration preserves page references end to end', () async {
      const SourcePageExtractor extractor = SourcePageExtractor();
      const PageByPageProcessor processor = PageByPageProcessor();
      final PageExtractionResult extraction = extractor.extractText(
        'Alpha page content.\fBeta page content.',
        sourceTitle: 'Final source',
      );
      final PageProcessingResult result = await processor.process(
        pages: extraction.pages,
        requestedCount: 4,
        existing: const <DedupeRecord>[],
        generatePage: (SourcePage page) async => <AiGeneratedQuestion>[
          AiGeneratedQuestion(
            question: page.pageNumber == 1 ? 'What is Alpha?' : 'What is Beta?',
            correctAnswer: page.pageNumber == 1 ? 'Alpha' : 'Beta',
            questionType: AiQuestionType.multipleChoice,
            difficulty: QuestionDifficulty.easy,
            options: const <String>['Alpha', 'Bravo', 'Gamma', 'Delta'],
            explanation: 'Grounded in the page.',
            learningObjective:
                page.pageNumber == 1 ? 'Identify Alpha' : 'Identify Beta',
          ),
        ],
      );
      expect(result.allPagesProcessed, isTrue);
      expect(result.accepted.length, 2);
      expect(result.accepted[0].sourcePage, 1);
      expect(result.accepted[0].sourceReference, contains('#page:1'));
      expect(result.accepted[1].sourcePage, 2);
      expect(result.accepted[1].sourceReference, contains('#page:2'));
    });
  });

  group('TASK 15 Performance optimization', () {
    test(
        'deterministic cache key covers fingerprint, page, template, settings and model',
        () {
      final String key = PromptTemplateLibrary.cacheKey(
        sourceFingerprint: 'text:abc123',
        pageNumber: 2,
        contentType: PromptContentType.multipleChoice,
        questionCount: 20,
        outputLanguage: 'en',
        difficulty: QuestionDifficulty.medium,
        model: 'gemini-3.8-flash',
      );
      expect(key, contains('text:abc123'));
      expect(key, contains('page:2'));
      expect(
          key, contains('template:${PromptTemplateLibrary.templateVersion}'));
      expect(key, contains('type:multipleChoice'));
      expect(key, contains('count:20'));
      expect(key, contains('lang:en'));
      expect(key, contains('difficulty:medium'));
      expect(key, contains('model:gemini-3.8-flash'));
      expect(
        PromptTemplateLibrary.cacheKey(
          sourceFingerprint: 'text:abc123',
          pageNumber: 2,
          contentType: PromptContentType.multipleChoice,
          questionCount: 20,
          outputLanguage: 'en',
          difficulty: QuestionDifficulty.medium,
          model: 'gemini-3.8-flash',
        ),
        key,
      );
      expect(
        PromptTemplateLibrary.cacheKey(
          sourceFingerprint: 'text:abc123',
          pageNumber: 3,
          contentType: PromptContentType.multipleChoice,
          questionCount: 20,
          outputLanguage: 'en',
          difficulty: QuestionDifficulty.medium,
          model: 'gemini-3.8-flash',
        ),
        isNot(key),
      );
      expect(
        PromptTemplateLibrary.cacheKey(
          sourceFingerprint: 'text:abc123',
          pageNumber: 2,
          contentType: PromptContentType.multipleChoice,
          questionCount: 20,
          outputLanguage: 'en',
          difficulty: QuestionDifficulty.medium,
          model: 'gemini-3.6-flash',
        ),
        isNot(key),
      );
    });

    test(
        'shared templates and persisted page reuse avoid duplicate definitions',
        () {
      expect(PromptTemplateLibrary.templateVersion, isNotEmpty);
      expect(PromptTemplateLibrary.specializedInstructions.length, 8);
      final String internal = internalPrompt(AiQuestionType.multipleChoice);
      final String external = externalPrompt(PromptContentType.multipleChoice);
      expect(
        internal,
        contains(PromptTemplateLibrary.multipleChoiceInstructions),
      );
      expect(
        external,
        contains(PromptTemplateLibrary.multipleChoiceInstructions),
      );
    });
  });
}
