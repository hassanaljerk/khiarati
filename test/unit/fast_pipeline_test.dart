import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/data/services/ai_service.dart';
import 'package:khiarati/domain/entities/ai_generated_question.dart';
import 'package:khiarati/domain/entities/ai_config.dart';
import 'package:khiarati/domain/entities/ai_generation_request.dart';
import 'package:khiarati/domain/entities/ai_question_type.dart';
import 'package:khiarati/domain/entities/question_difficulty.dart';
import 'package:khiarati/domain/services/ai_generated_questions_parser.dart';
import 'package:khiarati/domain/services/fast_source_sections.dart';
import 'package:khiarati/domain/services/generation_slot_ledger.dart';
import 'package:khiarati/domain/services/material_import.dart';

void main() {
  test('Fast splitter produces ordered non-overlapping natural sections', () {
    final String source = <String>[
      '[Page 1]\nFirst page content.',
      '[Page 2]\nSecond page content.',
      '[Page 3]\nThird page content.',
      '[Page 4]\nFourth page content.',
    ].join('\n\n');
    final List<String> sections =
        const FastSourceSectionSplitter().split(source);
    expect(sections.length, greaterThanOrEqualTo(2));
    expect(sections.join('\n'), contains('First page content.'));
    final int page1 = sections.indexWhere((String s) => s.contains('[Page 1]'));
    final int page2 = sections.indexWhere((String s) => s.contains('[Page 2]'));
    final int page3 = sections.indexWhere((String s) => s.contains('[Page 3]'));
    final int page4 = sections.indexWhere((String s) => s.contains('[Page 4]'));
    expect(page1, greaterThanOrEqualTo(0));
    expect(page1, lessThanOrEqualTo(page2));
    expect(page2, lessThanOrEqualTo(page3));
    expect(page3, lessThanOrEqualTo(page4));
    for (final String section in sections) {
      expect(section.trim(), isNotEmpty);
    }
  });

  test('Fast splitter keeps paragraphs whole at natural boundaries', () {
    final String source = <String>[
      'Paragraph A first sentence.',
      'Paragraph B first sentence.',
      'Paragraph C first sentence.',
      'Paragraph D first sentence.',
      'Paragraph E first sentence.',
      'Paragraph F first sentence.',
    ].join('\n\n');
    final List<String> sections =
        const FastSourceSectionSplitter().split(source);
    expect(sections.length, greaterThanOrEqualTo(2));
    final Set<String> seen = <String>{};
    for (final String paragraph in <String>[
      'Paragraph A first sentence.',
      'Paragraph B first sentence.',
      'Paragraph C first sentence.',
      'Paragraph D first sentence.',
      'Paragraph E first sentence.',
      'Paragraph F first sentence.',
    ]) {
      final Iterable<String> matches =
          sections.where((String s) => s.contains(paragraph));
      expect(matches.length, 1, reason: paragraph);
      expect(seen.add(paragraph), isTrue);
    }
  });

  test('Generation slot ledger reserves, consumes and releases atomically', () {
    final GenerationSlotLedger ledger =
        GenerationSlotLedger(requested: 10, initialSaved: 2);
    expect(ledger.available, 8);
    final int first = ledger.reserve(6);
    expect(first, 6);
    expect(ledger.outstandingReserved, 6);
    expect(ledger.reserve(10), 2);
    expect(ledger.available, 0);
    expect(ledger.reserve(1), 0);
    ledger.release(3);
    expect(ledger.outstandingReserved, 5);
    expect(ledger.available, 3);
    expect(ledger.consumeReserved(), isTrue);
    expect(ledger.saved, 3);
    expect(ledger.outstandingReserved, 4);
    ledger.release(10);
    expect(ledger.outstandingReserved, 0);
    expect(ledger.saved, 3);
    expect(ledger.available, 7);
    expect(ledger.reserve(0), 0);
    expect(ledger.reserve(-2), 0);
  });

  test('ledger never allows saved plus reserved above requested', () {
    final GenerationSlotLedger ledger =
        GenerationSlotLedger(requested: 3, initialSaved: 9);
    expect(ledger.saved, 3);
    expect(ledger.available, 0);
    expect(ledger.reserve(1), 0);
    expect(ledger.consumeReserved(), isFalse);
  });

  test('direct PDF material prompt and parser accept wildcard source pages',
      () {
    final AiGenerationRequest request = MaterialImportPrompt.perPageRequest(
      materialId: 1,
      materialTitle: 'Biology',
      questionTypeName: 'multipleChoice',
      perPageCount: 3,
      outputLanguage: 'en',
      sourceKind: 'pdf',
    );
    final String prompt = MaterialImportPrompt.buildDirectPdf(
      baseRequest: request,
      fileName: 'book.pdf',
      detectedPageCount: 20,
    );
    expect(prompt, contains('ATTACHED PDF CONTEXT'));
    expect(prompt, contains('File: book.pdf'));
    expect(prompt, contains('Detected page count: 20'));
    expect(prompt, contains('source_page'));
    expect(MaterialImportPrompt.traceabilityAddendum, contains('source_page'));

    final String raw = jsonEncode(<String, Object?>{
      'questions': <Object?>[
        <String, Object?>{
          'question': 'What is the unit of life?',
          'options': <String>['Cell', 'Tissue', 'Organ', 'System'],
          'correct_answer': 'Cell',
          'explanation': 'The PDF names the cell as the basic unit.',
          'learning_objective': 'Identify the cell',
          'source_page': 4,
          'source_quote': 'the cell is the basic unit of life',
          'uncertain': false,
          'uncertainty_reason': '',
        },
      ],
    });
    final MaterialPageParseResult parsed =
        const MaterialImportParser().parsePage(
      raw: raw,
      request: request,
      pageNumber: 0,
      pageText: '',
    );
    expect(parsed.issues, isEmpty);
    expect(parsed.questions, hasLength(1));
    expect(parsed.questions.single.sourcePage, 4);
    expect(parsed.questions.single.sourceQuote,
        'the cell is the basic unit of life');

    final MaterialPageParseResult mismatchedQuote =
        const MaterialImportParser().parsePage(
      raw: raw,
      request: request,
      pageNumber: 4,
      pageText: 'Completely different page text without that quote.',
    );
    expect(mismatchedQuote.questions, isEmpty);
    expect(mismatchedQuote.issues.join(' '), contains('source_quote'));
  });

  test('definitions still require source text or quotes even for PDFs', () {
    const AiGeneratedQuestionsParser parser = AiGeneratedQuestionsParser();
    const AiGenerationRequest request = AiGenerationRequest(
      materialId: 1,
      materialTitle: 'Biology',
      questionType: AiQuestionType.definitions,
      questionCount: 1,
      difficulty: QuestionDifficulty.medium,
      outputLanguage: 'en',
      lectureTitle: 'Lecture',
      sourceKind: 'pdf',
      pipelineMode: 'fast',
    );
    final AiBatchParseResult parsed = parser.parse(
      raw: jsonEncode(<String, Object?>{
        'questions': <Object?>[
          <String, Object?>{
            'question': 'Define the cell.',
            'term': 'cell',
            'correct_answer': 'The basic unit of life.',
            'learning_objective': 'Define cell',
          },
        ],
      }),
      request: request,
    );
    expect(parsed.questions, isEmpty);
    expect(parsed.issues.join(' '), contains('source'));

    const AiGenerationRequest textRequest = AiGenerationRequest(
      materialId: 1,
      materialTitle: 'Biology',
      questionType: AiQuestionType.definitions,
      questionCount: 1,
      difficulty: QuestionDifficulty.medium,
      outputLanguage: 'en',
      lectureTitle: 'Lecture',
      sourceKind: 'text',
      sourceText: 'Nothing relevant here.',
      pipelineMode: 'fast',
    );
    final AiBatchParseResult rejected = parser.parse(
      raw: jsonEncode(<String, Object?>{
        'questions': <Object?>[
          <String, Object?>{
            'question': 'Define the cell.',
            'term': 'cell',
            'correct_answer': 'The basic unit of life.',
            'learning_objective': 'Define cell',
          },
        ],
      }),
      request: textRequest,
    );
    expect(rejected.questions, isEmpty);
    expect(rejected.issues.join(' '), contains('must be present'));
  });

  test('thinking choice normalization and nearest supported fallback', () {
    expect(normalizeThinkingLevel('AUTO'), 'auto');
    expect(normalizeThinkingLevel(' high '), 'high');
    expect(normalizeThinkingLevel('extreme'), 'auto');
    expect(normalizeThinkingLevel(null), 'auto');
    expect(kThinkingLevelChoices,
        <String>['auto', 'minimal', 'low', 'medium', 'high']);

    expect(
      AiService.resolveNearestThinkingLevelForModel(
          'gemini-3.8-flash', 'minimal'),
      'low',
    );
    expect(
      AiService.resolveNearestThinkingLevelForModel(
          'gemini-3.6-flash', 'minimal'),
      'minimal',
    );
    expect(
      AiService.resolveNearestThinkingLevelForModel(
          'gemini-3.5-flash-lite', 'high'),
      'high',
    );
    expect(
      AiService.resolveNearestThinkingLevelForModel(
          'gemini-3.8-flash', 'invalid'),
      isNull,
    );
  });
}
