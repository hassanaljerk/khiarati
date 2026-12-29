import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/domain/entities/ai_generated_question.dart';
import 'package:khiarati/domain/entities/ai_generation_request.dart';
import 'package:khiarati/domain/entities/ai_question_type.dart';
import 'package:khiarati/domain/entities/question_difficulty.dart';
import 'package:khiarati/domain/services/ai_generated_questions_parser.dart';
import 'package:khiarati/domain/services/ai_prompt_engine.dart';
import 'package:khiarati/domain/services/import_models.dart';
import 'package:khiarati/domain/services/import_parser.dart';
import 'package:khiarati/domain/services/prompt_templates.dart';
import 'package:khiarati/domain/services/question_prompt.dart';

void main() {
  const AiGeneratedQuestionsParser parser = AiGeneratedQuestionsParser();
  const AiPromptEngine engine = AiPromptEngine();
  const PromptTemplateLibrary library = PromptTemplateLibrary();

  AiGenerationRequest mcqRequest({
    int count = 5,
    String source = 'The source supports Alpha, Bravo, Gamma and Delta.',
  }) {
    return AiGenerationRequest(
      materialId: 1,
      materialTitle: 'Biology',
      questionType: AiQuestionType.multipleChoice,
      questionCount: count,
      difficulty: QuestionDifficulty.medium,
      outputLanguage: 'en',
      lectureTitle: 'Cell biology',
      sourceKind: 'text',
      sourceText: source,
    );
  }

  Map<String, Object?> validRow() => <String, Object?>{
        'question': 'Which option is supported by the source?',
        'options': <String>['Alpha', 'Bravo', 'Gamma', 'Delta'],
        'correct_answer': 'Alpha',
        'explanation': 'The source directly supports Alpha.',
        'learning_objective': 'Identify the supported option',
      };

  String batch(List<Map<String, Object?>> rows) =>
      jsonEncode(<String, Object?>{'questions': rows});

  AiBatchParseResult parseRow(
    Map<String, Object?> row, {
    AiGenerationRequest? request,
  }) {
    return parser.parse(
      raw: batch(<Map<String, Object?>>[row]),
      request: request ?? mcqRequest(),
    );
  }

  test('exactly four options are required and fewer/more are rejected', () {
    final AiBatchParseResult valid = parseRow(validRow());
    expect(valid.issues, isEmpty);
    expect(valid.questions.length, 1);
    expect(valid.questions.single.options.length, 4);
    expect(valid.questions.single.correctAnswerIndex, 0);

    final Map<String, Object?> three = validRow();
    three['options'] = <String>['Alpha', 'Bravo', 'Gamma'];
    final AiBatchParseResult fewer = parseRow(three);
    expect(fewer.questions, isEmpty);
    expect(fewer.issues.single, contains('exactly four'));

    final Map<String, Object?> five = validRow();
    five['options'] = <String>['Alpha', 'Bravo', 'Gamma', 'Delta', 'Echo'];
    final AiBatchParseResult more = parseRow(five);
    expect(more.questions, isEmpty);
    expect(more.issues.single, contains('exactly four'));
  });

  test('empty and malformed options are rejected without silent dropping', () {
    final Map<String, Object?> empty = validRow();
    empty['options'] = <String>['Alpha', '   ', 'Gamma', 'Delta'];
    final AiBatchParseResult emptyResult = parseRow(empty);
    expect(emptyResult.questions, isEmpty);
    expect(emptyResult.issues.single, contains('empty or malformed'));

    final Map<String, Object?> nonString = validRow();
    nonString['options'] = <Object?>['Alpha', 2, 'Gamma', 'Delta'];
    final AiBatchParseResult nonStringResult = parseRow(nonString);
    expect(nonStringResult.questions, isEmpty);
    expect(nonStringResult.issues.single, contains('empty or malformed'));

    final Map<String, Object?> extraEmpty = validRow();
    extraEmpty['options'] = <String>['Alpha', 'Bravo', 'Gamma', 'Delta', ''];
    final AiBatchParseResult extraEmptyResult = parseRow(extraEmpty);
    expect(extraEmptyResult.questions, isEmpty);
    expect(extraEmptyResult.issues.single, contains('exactly four'));
  });

  test('exactly one correct answer is required: zero and multiple fail', () {
    final Map<String, Object?> missing = validRow()..remove('correct_answer');
    final AiBatchParseResult missingResult = parseRow(missing);
    expect(missingResult.questions, isEmpty);
    expect(missingResult.issues.join(' '), contains('no correct answer'));

    final Map<String, Object?> blank = validRow()..['correct_answer'] = '  ';
    final AiBatchParseResult blankResult = parseRow(blank);
    expect(blankResult.questions, isEmpty);
    expect(blankResult.issues.join(' '), contains('no correct answer'));

    final Map<String, Object?> multiple = validRow()
      ..['correct_answer'] = <String>['Alpha', 'Bravo'];
    final AiBatchParseResult multipleResult = parseRow(multiple);
    expect(multipleResult.questions, isEmpty);
    expect(
      multipleResult.issues.join(' '),
      contains('exactly one correct answer'),
    );

    final Map<String, Object?> extraField = validRow()
      ..['correct_answers'] = <String>['Alpha', 'Bravo'];
    final AiBatchParseResult extraResult = parseRow(extraField);
    expect(extraResult.questions, isEmpty);
    expect(
      extraResult.issues.join(' '),
      contains('exactly one correct answer'),
    );

    final Map<String, Object?> mismatch = validRow()
      ..['correct_answer'] = 'Omega';
    final AiBatchParseResult mismatchResult = parseRow(mismatch);
    expect(mismatchResult.questions, isEmpty);
    expect(mismatchResult.issues.single, contains('exactly match'));
  });

  test('exact and normalized duplicate options are rejected', () {
    final Map<String, Object?> exact = validRow();
    exact['options'] = <String>['Alpha', 'Alpha', 'Gamma', 'Delta'];
    final AiBatchParseResult exactResult = parseRow(exact);
    expect(exactResult.questions, isEmpty);
    expect(exactResult.issues.single, contains('duplicate options'));

    final Map<String, Object?> equivalent = validRow();
    equivalent['options'] = <String>['Alpha', ' alpha. ', 'Gamma', 'Delta'];
    final AiBatchParseResult equivalentResult = parseRow(equivalent);
    expect(equivalentResult.questions, isEmpty);
    expect(equivalentResult.issues.single, contains('duplicate or equivalent'));
  });

  test('deterministically ambiguous all/none options are rejected', () {
    final Map<String, Object?> row = validRow();
    row['options'] = <String>[
      'All of the above',
      'Bravo',
      'Gamma',
      'Delta',
    ];
    row['correct_answer'] = 'All of the above';
    final AiBatchParseResult result = parseRow(row);
    expect(result.questions, isEmpty);
    expect(result.issues.single, contains('ambiguous all/none'));
  });

  test('correct-answer length imbalance is rejected for characters and words',
      () {
    final Map<String, Object?> characters = validRow();
    characters['options'] = <String>[
      'Short',
      'Tiny',
      'Small',
      'A very long answer option that reveals itself',
    ];
    characters['correct_answer'] = 'Short';
    final AiBatchParseResult charResult = parseRow(characters);
    expect(charResult.questions, isEmpty);
    expect(charResult.issues.single, contains('not similar in length'));

    final Map<String, Object?> words = validRow();
    words['options'] = <String>[
      'Cytoskeleton',
      'The cell wall',
      'Chloroplast',
      'Mitochondria',
    ];
    words['correct_answer'] = 'Cytoskeleton';
    final AiBatchParseResult wordResult = parseRow(words);
    expect(wordResult.questions, isEmpty);
    expect(wordResult.issues.single, contains('not similar in length (words)'));
  });

  test('MCQ explanation is required and invalid rows fail safely', () {
    final Map<String, Object?> missing = validRow()..remove('explanation');
    final AiBatchParseResult missingResult = parseRow(missing);
    expect(missingResult.questions, isEmpty);
    expect(
        missingResult.issues.single, contains('must include an explanation'));

    final Map<String, Object?> blank = validRow()..['explanation'] = '   ';
    final AiBatchParseResult blankResult = parseRow(blank);
    expect(blankResult.questions, isEmpty);
    expect(blankResult.issues.single, contains('must include an explanation'));

    final AiBatchParseResult badJson = parser.parse(
      raw: 'not json',
      request: mcqRequest(),
    );
    expect(badJson.questions, isEmpty);
    expect(badJson.issues.single, contains('not valid JSON'));

    final AiBatchParseResult emptyEnvelope = parser.parse(
      raw: batch(<Map<String, Object?>>[]),
      request: mcqRequest(),
    );
    expect(emptyEnvelope.questions, isEmpty);
    expect(emptyEnvelope.sourceExhausted, isTrue);
  });

  test('partial valid results are preserved while invalid rows are reported',
      () {
    final Map<String, Object?> invalid = validRow();
    invalid['options'] = <String>['Alpha', 'Bravo', 'Gamma'];
    final AiBatchParseResult result = parser.parse(
      raw: batch(<Map<String, Object?>>[validRow(), invalid]),
      request: mcqRequest(),
    );
    expect(result.questions.length, 1);
    expect(result.issues.single, contains('exactly four'));
    expect(result.questions.single.correctAnswer, 'Alpha');
  });

  test('internal MCQ prompt includes every mandatory rule and setting', () {
    final AiGenerationRequest request = mcqRequest(count: 8);
    final String prompt = engine.buildRequest(
      request: request,
      batchNumber: 2,
      batchCount: 3,
      batchSize: 3,
      alreadyTested: const <String>['Previously tested objective'],
    );
    for (final String expected in <String>[
      PromptTemplateLibrary.commonSystemPrompt,
      PromptTemplateLibrary.multipleChoiceInstructions,
      PromptTemplateLibrary.sharedValidationRules,
      'Questions requested in this batch: 3',
      'Batch: 2 of 3',
      'Difficulty: medium',
      'Output language: en',
      'Cell biology',
      'The source supports Alpha, Bravo, Gamma and Delta.',
      'Previously tested objective',
      'Every question MUST include an explanation.',
      'Never reveal the correct answer through wording, length, formatting, position, or extra detail.',
      'Answer option length consistency is mandatory.',
      'correct_answer',
      'options',
    ]) {
      expect(prompt, contains(expected));
    }
  });

  test('external MCQ prompt shares the same rules and remains KQ2-compatible',
      () {
    final String external = library.buildExternalPrompt(
      contentType: PromptContentType.multipleChoice,
      questionCount: 7,
      outputLanguage: 'ar',
      difficulty: QuestionDifficulty.hard,
      lectureTitle: 'Cell biology',
      sourceText: 'The source supports Alpha, Bravo, Gamma and Delta.',
    );
    for (final String expected in <String>[
      PromptTemplateLibrary.commonSystemPrompt,
      PromptTemplateLibrary.multipleChoiceInstructions,
      PromptTemplateLibrary.sharedValidationRules,
      'Requested question count: exactly 7 questions',
      'Output language: ar',
      'Difficulty: "hard"',
      'Cell biology',
      'The source supports Alpha, Bravo, Gamma and Delta.',
      'exactly FOUR answer options',
      'Every question MUST include an explanation.',
      'No duplicate or semantically equivalent options',
      'Answer option length consistency is mandatory.',
      '"f": "KQ2"',
      '"o"',
      '"a"',
      '"e"',
    ]) {
      expect(external, contains(expected));
    }
    expect(external, contains('Return valid JSON only.'));
    expect(external, contains('Do not include Markdown formatting.'));
  });

  test('legacy QuestionPrompt.text remains the default importable KQ2 prompt',
      () {
    expect(QuestionPrompt.text, PromptTemplateLibrary.defaultMcqPrompt);
    expect(
      QuestionPrompt.text,
      contains(PromptTemplateLibrary.commonSystemPrompt),
    );
    expect(
      QuestionPrompt.text,
      startsWith('You are an educational multiple-choice question generator.'),
    );
    expect(
      QuestionPrompt.text,
      endsWith(
        'The output must be directly importable into the Khiarati application.',
      ),
    );
    expect(QuestionPrompt.text, contains('"f": "KQ2"'));
    expect(QuestionPrompt.text, isNot(contains('KHIARATI_MCQ_V1')));
    expect(
      library.buildExternalPrompt(
        contentType: PromptContentType.multipleChoice,
      ),
      QuestionPrompt.text,
    );
  });

  test('MCQ response schema requires four options and explanation', () {
    final Map<String, Object?> schema =
        engine.responseSchema(AiQuestionType.multipleChoice);
    final Map<String, Object?> properties =
        (schema['properties']! as Map).cast<String, Object?>();
    final Map<String, Object?> questions =
        (properties['questions']! as Map).cast<String, Object?>();
    final Map<String, Object?> items =
        (questions['items']! as Map).cast<String, Object?>();
    final Map<String, Object?> itemProperties =
        (items['properties']! as Map).cast<String, Object?>();
    final List<String> required = (items['required']! as List).cast<String>();
    final Map<String, Object?> options =
        (itemProperties['options']! as Map).cast<String, Object?>();
    expect(required, contains('options'));
    expect(required, contains('explanation'));
    expect(required, contains('correct_answer'));
    expect(options['minItems'], 4);
    expect(options['maxItems'], 4);
  });

  test('KQ2 MCQ import compatibility remains intact', () {
    const ImportParser importParser = ImportParser();
    final ImportPreview preview = importParser.parse(
      jsonEncode(<String, Object?>{
        'f': 'KQ2',
        'n': 'Cells',
        'l': 'en',
        'q': <Object?>[
          <String, Object?>{
            'i': '1',
            't': 'Which option is supported?',
            'o': <String>['Alpha', 'Bravo', 'Gamma', 'Delta'],
            'a': 'Bravo',
            'e': 'The source supports Bravo.',
          },
        ],
      }),
    );
    expect(preview.hasFatal, isFalse);
    expect(preview.canImport, isTrue);
    expect(preview.validCount, 1);
    final ParsedQuestion question = preview.validQuestions.single;
    expect(question.options.length, 4);
    expect(question.options[question.correctAnswerIndex], 'Bravo');
    expect(question.explanation, 'The source supports Bravo.');
  });
}
