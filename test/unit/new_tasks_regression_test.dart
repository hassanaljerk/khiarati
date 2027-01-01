import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/domain/entities/ai_generation_request.dart';
import 'package:khiarati/domain/entities/ai_question_type.dart';
import 'package:khiarati/domain/entities/flashcard.dart';
import 'package:khiarati/domain/entities/material.dart';
import 'package:khiarati/domain/entities/question.dart';
import 'package:khiarati/domain/entities/question_bank.dart';
import 'package:khiarati/domain/entities/question_difficulty.dart';
import 'package:khiarati/domain/entities/question_type.dart';
import 'package:khiarati/domain/services/ai_educational_prompts.dart';
import 'package:khiarati/domain/services/ai_generated_questions_parser.dart';
import 'package:khiarati/domain/services/material_export_builder.dart';
import 'package:khiarati/domain/services/material_import.dart';
import 'package:khiarati/domain/services/prompt_templates.dart';

void main() {
  const AiGeneratedQuestionsParser parser = AiGeneratedQuestionsParser();

  AiGenerationRequest request(AiQuestionType type) => AiGenerationRequest(
        materialId: 1,
        materialTitle: 'Biology',
        questionType: type,
        questionCount: 1,
        difficulty: QuestionDifficulty.medium,
        outputLanguage: 'ar',
        lectureTitle: 'Cells',
        sourceKind: 'text',
        sourceText:
            'Cell uses Mitochondrion to produce ATP. الخلية وحدة الحياة. Cell is the basic unit.',
      );

  test('prompt schemas require explanation and terminology contracts', () {
    final Map<String, Object?> tf = PromptTemplateLibrary.responseSchema(
      AiQuestionType.trueFalse,
    );
    final Map<String, Object?> tfItems =
        ((tf['properties'] as Map)['questions'] as Map)['items'] as Map;
    expect((tfItems['required'] as List).contains('explanation'), isTrue);

    final Map<String, Object?> term = PromptTemplateLibrary.responseSchema(
      AiQuestionType.translationWriting,
    );
    final Map<String, Object?> termItems =
        ((term['properties'] as Map)['questions'] as Map)['items'] as Map;
    final List<Object?> required = termItems['required'] as List<Object?>;
    expect(
        required,
        containsAll(<String>[
          'source_language',
          'target_language',
          'accepted_answers',
        ]));
  });

  test('every question type has a deterministic valid fixture', () {
    final Map<AiQuestionType, Map<String, Object?>> fixtures =
        <AiQuestionType, Map<String, Object?>>{
      AiQuestionType.multipleChoice: <String, Object?>{
        'question': 'Which organelle produces ATP?',
        'options': <String>['Nucleus', 'Mitochondrion', 'Golgi', 'Ribosome'],
        'correct_answer': 'Mitochondrion',
        'explanation': 'Mitochondria produce ATP.',
        'learning_objective': 'Identify ATP organelle',
      },
      AiQuestionType.trueFalse: <String, Object?>{
        'question': 'Mitochondria produce ATP.',
        'correct_answer': 'True',
        'explanation': 'The source confirms this.',
        'learning_objective': 'Verify ATP statement',
      },
      AiQuestionType.fillBlank: <String, Object?>{
        'question': 'The ____ produces ATP.',
        'correct_answer': 'Mitochondrion',
        'accepted_answers': <String>['mitochondria'],
        'learning_objective': 'Recall ATP organelle',
      },
      AiQuestionType.questionAnswer: <String, Object?>{
        'question': 'Which organelle produces ATP?',
        'correct_answer': 'Mitochondrion',
        'learning_objective': 'Explain ATP production',
      },
      AiQuestionType.translationWriting: <String, Object?>{
        'question': 'ما المصطلح الإنجليزي للخلية؟',
        'source_language': 'ar',
        'target_language': 'en',
        'correct_answer': 'Cell',
        'accepted_answers': <String>[],
        'learning_objective': 'Extract literal English term',
      },
      AiQuestionType.definitions: <String, Object?>{
        'term': 'Cell',
        'question': 'Define Cell.',
        'correct_answer': 'The basic unit of life.',
        'learning_objective': 'Define cell',
      },
      AiQuestionType.understandingAnalysis: <String, Object?>{
        'question': 'Why is the mitochondrion important?',
        'correct_answer': 'It produces ATP for the cell.',
        'explanation': 'The source states this role.',
        'learning_objective': 'Analyze organelle role',
      },
      AiQuestionType.flashcards: <String, Object?>{
        'front': 'Which organelle produces ATP?',
        'back': 'Mitochondrion',
        'explanation': 'Site of respiration.',
        'learning_objective': 'Recall ATP organelle',
      },
    };
    for (final AiQuestionType type in AiQuestionType.values) {
      final Map<String, Object?> row = fixtures[type]!;
      final String raw = type == AiQuestionType.flashcards
          ? jsonEncode(<String, Object?>{
              'cards': <Object?>[row],
            })
          : jsonEncode(<String, Object?>{
              'questions': <Object?>[row],
            });
      if (type == AiQuestionType.flashcards) {
        final AiFlashcardParseResult result = parser.parseFlashcards(raw);
        expect(result.cards.length, 1, reason: type.name);
        expect(result.issues, isEmpty, reason: type.name);
      } else {
        final AiBatchParseResult result = parser.parse(
          raw: raw,
          request: request(type),
        );
        expect(result.questions.length, 1, reason: type.name);
        expect(result.issues, isEmpty, reason: type.name);
      }
    }
  });

  test('parser rejects missing objective, invalid accepted answers and terms',
      () {
    final AiBatchParseResult missingObjective = parser.parse(
      raw: jsonEncode(<String, Object?>{
        'questions': <Object?>[
          <String, Object?>{
            'question': 'Which?',
            'correct_answer': 'A',
            'learning_objective': '',
          },
        ],
      }),
      request: request(AiQuestionType.questionAnswer),
    );
    expect(missingObjective.questions, isEmpty);
    expect(missingObjective.issues.join(' '), contains('learning_objective'));

    final AiBatchParseResult badAccepted = parser.parse(
      raw: jsonEncode(<String, Object?>{
        'questions': <Object?>[
          <String, Object?>{
            'question': 'The ____ organelle.',
            'correct_answer': 'Mitochondrion',
            'accepted_answers': <Object?>['ok', 7],
            'learning_objective': 'Recall',
          },
        ],
      }),
      request: request(AiQuestionType.fillBlank),
    );
    expect(badAccepted.questions, isEmpty);
    expect(badAccepted.issues.join(' '), contains('accepted_answers'));

    final AiBatchParseResult badTerm = parser.parse(
      raw: jsonEncode(<String, Object?>{
        'questions': <Object?>[
          <String, Object?>{
            'question': 'Term?',
            'source_language': 'en',
            'target_language': 'ar',
            'correct_answer': 'Cell',
            'accepted_answers': <String>[],
            'learning_objective': 'Extract',
          },
        ],
      }),
      request: request(AiQuestionType.translationWriting),
    );
    expect(badTerm.questions, isEmpty);
    expect(badTerm.issues.join(' '), contains('source_language'));
  });

  test('material import prompt and parser enforce source traceability', () {
    final AiGenerationRequest req = MaterialImportPrompt.perPageRequest(
      materialId: 1,
      materialTitle: 'Biology',
      questionTypeName: AiQuestionType.multipleChoice.name,
      perPageCount: 2,
      outputLanguage: 'en',
    );
    const String page =
        'Mitochondria produce ATP through cellular respiration.';
    final String prompt = MaterialImportPrompt.build(
      baseRequest: req,
      pageNumber: 2,
      pageCount: 4,
      pageText: page,
    );
    expect(prompt, contains('Page number: 2 of 4'));
    expect(prompt, contains('source_quote'));
    expect(prompt, contains('uncertain'));

    final Map<String, Object?> row = <String, Object?>{
      'question': 'What organelle produces ATP?',
      'options': <String>['Mitochondria', 'Nucleus', 'Golgi', 'Ribosome'],
      'correct_answer': 'Mitochondria',
      'explanation': 'The page states mitochondria produce ATP.',
      'learning_objective': 'Identify ATP producer',
      'source_page': 2,
      'source_quote': 'Mitochondria produce ATP',
      'uncertain': true,
      'uncertainty_reason': 'Check nuance.',
    };
    final MaterialPageParseResult parsed =
        const MaterialImportParser().parsePage(
      raw: jsonEncode(<String, Object?>{
        'questions': <Object?>[row],
      }),
      request: req,
      pageNumber: 2,
      pageText: page,
    );
    expect(parsed.questions.length, 1);
    expect(parsed.questions.single.uncertain, isTrue);
    expect(parsed.questions.single.sourcePage, 2);

    final Map<String, Object?> wrongPage = Map<String, Object?>.from(row)
      ..['source_page'] = 3;
    expect(
      const MaterialImportParser()
          .parsePage(
            raw: jsonEncode(<String, Object?>{
              'questions': <Object?>[wrongPage],
            }),
            request: req,
            pageNumber: 2,
            pageText: page,
          )
          .questions,
      isEmpty,
    );
    final Map<String, Object?> inventedQuote = Map<String, Object?>.from(row)
      ..['source_quote'] = 'Invented quote';
    expect(
      const MaterialImportParser()
          .parsePage(
            raw: jsonEncode(<String, Object?>{
              'questions': <Object?>[inventedQuote],
            }),
            request: req,
            pageNumber: 2,
            pageText: page,
          )
          .issues
          .join(' '),
      contains('not found'),
    );
  });

  test('AI explanation prompts support questions, flashcards and terms', () {
    final Question question = Question(
      bankId: 1,
      externalId: 'q1',
      text: 'ما وظيفة الميتوكوندريا؟',
      options: const <QuestionOption>[],
      correctAnswerIndex: 0,
      answerText: 'إنتاج الطاقة',
      explanation: 'تنتج ATP.',
      type: QuestionType.questionAnswer,
    );
    final String questionPrompt =
        AiEducationalPrompts.explainQuestion(question: question);
    expect(questionPrompt, contains('إنتاج الطاقة'));
    expect(questionPrompt, contains('ATP'));

    const Flashcard card = Flashcard(
      bankId: 1,
      front: 'ATP organelle?',
      back: 'Mitochondrion',
      explanation: 'Respiration site.',
    );
    expect(
      AiEducationalPrompts.explainFlashcard(card),
      contains('Mitochondrion'),
    );
  });

  test('material export preserves Arabic Unicode and question metadata', () {
    final String json = buildMaterialExportJson(
      material: const StudyMaterial(
        id: 1,
        title: 'الأحياء',
        description: 'وصف',
      ),
      sources: const <SubjectSource>[
        SubjectSource(
          id: 1,
          materialId: 1,
          title: 'مصدر',
          text: 'نص عربي',
        ),
      ],
      banks: const <QuestionBank>[
        QuestionBank(
          id: 1,
          title: 'بنك',
          questionType: AiQuestionType.fillBlank,
        ),
      ],
      questionsByBank: <int, List<Question>>{
        1: <Question>[
          const Question(
            bankId: 1,
            externalId: 'q1',
            text: 'ما وحدة الحياة؟',
            options: <QuestionOption>[],
            correctAnswerIndex: 0,
            answerText: 'الخلية',
            acceptedAnswers: <String>['خلية'],
            learningObjective: 'تعريف الخلية',
            explanation: 'الخلية هي الوحدة الأساسية.',
            type: QuestionType.fillBlank,
          ),
        ],
      },
      flashcardsByBank: <int, List<FlashcardView>>{
        1: const <FlashcardView>[
          FlashcardView(
            flashcard: Flashcard(
              bankId: 1,
              front: 'سؤال',
              back: 'جواب',
            ),
            stats: null,
            bankTitle: 'بنك',
          ),
        ],
      },
      exportedAt: DateTime.utc(2026, 1, 1),
    );
    final Map<String, Object?> root =
        (jsonDecode(json) as Map).cast<String, Object?>();
    expect((root['material'] as Map)['title'], 'الأحياء');
    final Map<String, Object?> bank =
        (root['banks']! as List).first as Map<String, Object?>;
    final Map<String, Object?> question =
        (bank['questions']! as List).first as Map<String, Object?>;
    expect(question['answerText'], 'الخلية');
    expect((question['acceptedAnswers'] as List).first, 'خلية');
    expect(question['learningObjective'], 'تعريف الخلية');
  });
}
