import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:khiarati/data/database/app_database.dart';
import 'package:khiarati/data/repositories/bank_repository.dart';
import 'package:khiarati/data/repositories/curriculum_repository.dart';
import 'package:khiarati/data/repositories/learning_repository.dart';
import 'package:khiarati/data/repositories/question_repository.dart';
import 'package:khiarati/data/repositories/term_repository.dart';
import 'package:khiarati/data/services/ai_service.dart';
import 'package:khiarati/data/services/bank_transfer_service.dart';
import 'package:khiarati/data/services/material_import_service.dart';
import 'package:khiarati/data/services/source_text_extraction_service.dart';
import 'package:khiarati/domain/entities/ai_config.dart';
import 'package:khiarati/domain/entities/ai_generated_question.dart';
import 'package:khiarati/domain/entities/ai_question_type.dart';
import 'package:khiarati/domain/entities/material.dart';
import 'package:khiarati/domain/entities/question_bank.dart';
import 'package:khiarati/domain/entities/question_difficulty.dart';
import 'package:khiarati/domain/services/content_fingerprint.dart';
import 'package:khiarati/domain/services/material_import.dart';
import 'package:khiarati/domain/services/page_processing.dart';
import 'package:khiarati/domain/services/source_text_document.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const AiConfig _config = AiConfig.gemini();

http.Response _geminiJson(String text) => http.Response(
      jsonEncode(<String, Object?>{
        'candidates': <Object?>[
          <String, Object?>{
            'content': <String, Object?>{
              'parts': <Object?>[
                <String, Object?>{'text': text},
              ],
            },
            'finishReason': 'STOP',
          },
        ],
      }),
      200,
      headers: <String, String>{
        'content-type': 'application/json; charset=utf-8',
      },
    );

Map<String, Object?> _row(int page, int index) => <String, Object?>{
      'question': 'What is fact $page-$index?',
      'options': <String>[
        'Alpha $page-$index',
        'Bravo $page-$index',
        'Gamma $page-$index',
        'Delta $page-$index',
      ],
      'correct_answer': 'Alpha $page-$index',
      'explanation': 'Explanation for fact $page-$index.',
      'learning_objective': 'Objective $page-$index',
      'source_page': page,
      'source_quote': 'cell facts',
      'uncertain': false,
      'uncertainty_reason': '',
    };

String _batchText(int page, int count) => jsonEncode(<String, Object?>{
      'questions': <Object?>[
        for (int i = 1; i <= count; i++) _row(page, i),
      ],
    });

int _batchSizeOf(http.Request request) {
  final Map<String, Object?> body =
      (jsonDecode(utf8.decode(request.bodyBytes)) as Map)
          .cast<String, Object?>();
  final List<Object?> contents = body['contents']! as List<Object?>;
  final Map<String, Object?> content =
      (contents.first! as Map).cast<String, Object?>();
  final List<Object?> parts = content['parts']! as List<Object?>;
  String prompt = '';
  for (final Object? part in parts) {
    if (part is Map && part['text'] is String) prompt = part['text']! as String;
  }
  final RegExpMatch? match = RegExp(
    r'Questions requested in this batch: (\d+)',
  ).firstMatch(prompt);
  return int.parse(match?.group(1) ?? '1');
}

String _promptOf(http.Request request) {
  final Map<String, Object?> body =
      (jsonDecode(utf8.decode(request.bodyBytes)) as Map)
          .cast<String, Object?>();
  final List<Object?> contents = body['contents']! as List<Object?>;
  final Map<String, Object?> content =
      (contents.first! as Map).cast<String, Object?>();
  final List<Object?> parts = content['parts']! as List<Object?>;
  for (final Object? part in parts) {
    if (part is Map && part['text'] is String) return part['text']! as String;
  }
  return '';
}

String _quotaJson(String quotaId) => jsonEncode(<String, Object?>{
      'error': <String, Object?>{
        'message': 'Quota exceeded',
        'status': 'RESOURCE_EXHAUSTED',
        'details': <Object?>[
          <String, Object?>{
            'violations': <Object?>[
              <String, Object?>{'quotaId': quotaId},
            ],
          },
        ],
      },
    });

void main() {
  sqfliteFfiInit();

  late Directory dir;
  late AppDatabase database;
  late BankRepository banks;
  late QuestionRepository questions;
  late BankTransferService transfer;
  late int materialId;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('khiarati_material_stage_c');
    database = await AppDatabase.open(
      factory: databaseFactoryFfiNoIsolate,
      path: p.join(dir.path, 'material.db'),
    );
    banks = BankRepository(database);
    questions = QuestionRepository(database);
    final LearningRepository learning = LearningRepository(database);
    final CurriculumRepository curriculum =
        CurriculumRepository(database, questions, learning);
    final TermRepository terms = TermRepository(database);
    transfer = BankTransferService(
      banks: banks,
      questions: questions,
      curriculum: curriculum,
      terms: terms,
    );
    materialId = await banks.createMaterial(
      const StudyMaterial(
        title: 'Biology',
        sourceKind: 'text',
        sourceText:
            'Page one cell facts.\fPage two cell facts.\fPage three cell facts.',
      ),
    );
  });

  tearDown(() async {
    await database.close();
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  MaterialImportService serviceWith(http.Client client) =>
      MaterialImportService(
        ai: AiService(
          client: client,
          retryDelay: Duration.zero,
          maxAttempts: 1,
        ),
        transfer: transfer,
      );

  StudyMaterial material() => StudyMaterial(
        id: materialId,
        title: 'Biology',
        sourceKind: 'text',
        sourceText:
            'Page one cell facts.\fPage two cell facts.\fPage three cell facts.',
      );

  test('material import respects total count and distributes across pages',
      () async {
    int calls = 0;
    final MaterialImportService service =
        serviceWith(MockClient((http.Request request) async {
      calls++;
      final int count = _batchSizeOf(request);
      return _geminiJson(_batchText(calls, count));
    }));
    final MaterialImportResult result = await service.generate(
      material: material(),
      config: _config,
      apiKey: 'key',
      questionType: AiQuestionType.multipleChoice,
      totalCount: 5,
    );
    expect(calls, 3);
    expect(result.questionType, AiQuestionType.multipleChoice);
    expect(result.questions, hasLength(5));
    expect(result.completedPageCount, 3);
    expect(result.cancelled, isFalse);
    expect(result.fatalErrorCode, isEmpty);
    final Map<String, Object?> portable = (jsonDecode(service.buildPortableJson(
      materialId: materialId,
      bankTitle: 'Biology Import',
      questionType: AiQuestionType.multipleChoice,
      language: 'en',
      result: result,
    )) as Map)
        .cast<String, Object?>();
    final List<Object?> portableQuestions =
        (portable['questions']! as List<Object?>);
    expect(portableQuestions, hasLength(5));
    for (final Object? raw in portableQuestions) {
      final String externalId = ((raw! as Map)['externalId']! as String);
      expect(RegExp(r'-[0-9a-f]{64}$').hasMatch(externalId), isTrue,
          reason: externalId);
      expect(externalId.contains('ai-m$materialId-'), isTrue);
    }
  });

  test('material import stop keeps completed pages and reports cancelled',
      () async {
    final Completer<void> secondStarted = Completer<void>();
    final Completer<void> releaseSecond = Completer<void>();
    int calls = 0;
    final MaterialImportService service =
        serviceWith(MockClient((http.Request request) async {
      calls++;
      final int count = _batchSizeOf(request);
      if (calls == 1) return _geminiJson(_batchText(1, count));
      if (!secondStarted.isCompleted) secondStarted.complete();
      await releaseSecond.future;
      return _geminiJson(_batchText(2, count));
    }));
    final MaterialImportCancellation cancellation =
        MaterialImportCancellation();
    final Future<MaterialImportResult> pending = service.generate(
      material: material(),
      config: _config,
      apiKey: 'key',
      questionType: AiQuestionType.multipleChoice,
      totalCount: 4,
      cancellation: cancellation,
    );
    await secondStarted.future;
    cancellation.cancel();
    final MaterialImportResult result = await pending;
    expect(result.cancelled, isTrue);
    expect(result.questions, hasLength(2));
    expect(calls, 2);
    releaseSecond.complete();
  });

  test('material import stops on fatal daily quota and keeps earlier results',
      () async {
    int calls = 0;
    final MaterialImportService service =
        serviceWith(MockClient((http.Request request) async {
      calls++;
      if (calls == 1) return _geminiJson(_batchText(1, 1));
      return http.Response(
        _quotaJson('GenerateContentPerDay'),
        429,
        headers: <String, String>{
          'content-type': 'application/json; charset=utf-8',
        },
      );
    }));
    final MaterialImportResult result = await service.generate(
      material: material(),
      config: _config,
      apiKey: 'key',
      questionType: AiQuestionType.multipleChoice,
      totalCount: 9,
    );
    expect(result.fatalErrorCode, 'dailyQuota');
    expect(result.questions, hasLength(1));
    expect(calls, 2);
    expect(result.failedPageCount, 1);
  });

  test('material import uses ready PDF text and locks question type on save',
      () async {
    final Uint8List pdfBytes = Uint8List.fromList(
      utf8.encode('%PDF-1.4\n1 0 obj << /Type /Page >> endobj\n'),
    );
    final String pdfPath = p.join(dir.path, 'ready.pdf');
    await File(pdfPath).writeAsBytes(pdfBytes, flush: true);
    final String encoded = SourceTextDocument.encode(
      fingerprint: SourceTextExtractionService.fingerprintFor(pdfBytes),
      pages: const <String>['Page one cell facts.'],
    );
    final bool inlinePdf = await () async {
      bool sentPdf = false;
      final MaterialImportService service =
          serviceWith(MockClient((http.Request request) async {
        final Map<String, Object?> body =
            (jsonDecode(utf8.decode(request.bodyBytes)) as Map)
                .cast<String, Object?>();
        final List<Object?> contents = body['contents']! as List<Object?>;
        for (final Object? content in contents) {
          final List<Object?> parts =
              ((content! as Map)['parts']! as List<Object?>);
          if (parts.any((Object? part) =>
              part is Map && part.containsKey('inlineData'))) {
            sentPdf = true;
          }
        }
        return _geminiJson(_batchText(1, 1));
      }));

      final MaterialImportResult result = await service.generate(
        material: const StudyMaterial(id: 7, title: 'Ready PDF'),
        source: SubjectSource(
          materialId: materialId,
          title: 'Ready',
          kind: 'pdf',
          fileName: 'ready.pdf',
          filePath: pdfPath,
          text: encoded,
        ),
        config: _config,
        apiKey: 'key',
        questionType: AiQuestionType.multipleChoice,
        totalCount: 1,
      );
      expect(result.questions, hasLength(1));
      await expectLater(
        service.save(
          materialId: materialId,
          bankTitle: 'Locked',
          questionType: AiQuestionType.trueFalse,
          language: 'en',
          result: result,
        ),
        throwsA(isA<MaterialImportException>().having(
            (MaterialImportException e) => e.code, 'code', 'typeLocked')),
      );
      await service.save(
        materialId: materialId,
        bankTitle: 'AI Import Bank',
        questionType: AiQuestionType.multipleChoice,
        language: 'en',
        result: result,
      );
      final QuestionBank? savedBank = await banks.findByTitle('AI Import Bank');
      expect(savedBank, isNotNull);
      return sentPdf;
    }();
    expect(inlinePdf, isFalse);
  });

  test('material import falls back to attaching a non-ready PDF directly',
      () async {
    final Uint8List pdfBytes = Uint8List.fromList(
      utf8.encode(
        '%PDF-1.4\n1 0 obj << /Type /Page /Contents 2 0 R >> endobj\n'
        '2 0 obj << /Length 22 >> stream\nBT (cell facts) Tj ET\nendstream endobj\ntrailer\n',
      ),
    );
    final String pdfPath = p.join(dir.path, 'direct.pdf');
    await File(pdfPath).writeAsBytes(pdfBytes, flush: true);
    bool sawInlinePdf = false;
    bool sawDirectPrompt = false;
    final MaterialImportService service =
        serviceWith(MockClient((http.Request request) async {
      final Map<String, Object?> body =
          (jsonDecode(utf8.decode(request.bodyBytes)) as Map)
              .cast<String, Object?>();
      final List<Object?> contents = body['contents']! as List<Object?>;
      for (final Object? content in contents) {
        final List<Object?> parts =
            ((content! as Map)['parts']! as List<Object?>);
        if (parts.any(
            (Object? part) => part is Map && part.containsKey('inlineData'))) {
          sawInlinePdf = true;
        }
      }
      final String prompt = _promptOf(request);
      if (prompt.contains('ATTACHED PDF CONTEXT') &&
          prompt.contains(
              'MATERIAL IMPORT TRACEABILITY ADDENDUM (ATTACHED PDF)')) {
        sawDirectPrompt = true;
      }
      final String rows = jsonEncode(<String, Object?>{
        'questions': <Object?>[_row(2, 1), _row(2, 2)],
      });
      return _geminiJson(rows);
    }));
    final MaterialImportResult result = await service.generate(
      material: StudyMaterial(
        id: materialId,
        title: 'Direct PDF',
        sourceKind: 'pdf',
        sourceFileName: 'direct.pdf',
        sourceFilePath: pdfPath,
      ),
      config: _config,
      apiKey: 'key',
      questionType: AiQuestionType.multipleChoice,
      totalCount: 1,
    );
    expect(sawInlinePdf, isTrue);
    expect(sawDirectPrompt, isTrue);
    expect(result.questions, hasLength(1));
    expect(result.questions.single.sourcePage, 2);
  });

  test('material import rejects stale ready text for same-size different PDF',
      () async {
    final Uint8List first =
        Uint8List.fromList(utf8.encode('%PDF-1.4 ready content A'));
    final Uint8List second =
        Uint8List.fromList(utf8.encode('%PDF-1.4 ready content B'));
    expect(first.length, second.length);
    final String pdfPath = p.join(dir.path, 'replaced-same-size.pdf');
    await File(pdfPath).writeAsBytes(second, flush: true);
    final String staleEncoded = SourceTextDocument.encode(
      fingerprint: ContentFingerprint.forPdfBytes(first),
      pages: const <String>['Old ready page from first PDF.'],
    );
    final MaterialImportService service =
        serviceWith(MockClient((http.Request request) async {
      return _geminiJson(_batchText(1, 1));
    }));
    final PageExtractionResult extraction = await service.extractPages(
      material: const StudyMaterial(id: 7, title: 'Replaced PDF'),
      source: SubjectSource(
        materialId: materialId,
        title: 'Replaced',
        kind: 'pdf',
        fileName: 'same-name.pdf',
        filePath: pdfPath,
        text: staleEncoded,
      ),
    );
    expect(
      extraction.extractionVersion,
      isNot(SourceTextDocument.markerVersion),
    );
    expect(
        extraction.sourceFingerprint, ContentFingerprint.forPdfBytes(second));
    expect(
      extraction.sourceFingerprint,
      isNot(ContentFingerprint.forPdfBytes(first)),
    );
    expect(
      extraction.pages.map((SourcePage page) => page.text).join(' '),
      isNot(contains('Old ready page')),
    );
    expect(extraction.extractionVersion, SourcePageExtractor.extractionVersion);
  });

  test('material import external IDs use deterministic SHA-256 identity', () {
    final MaterialImportService service =
        serviceWith(MockClient((http.Request request) async {
      return _geminiJson(_batchText(1, 1));
    }));
    MaterialImportResult resultFor(String questionText) {
      return MaterialImportResult(
        questionType: AiQuestionType.multipleChoice,
        pages: <MaterialImportPageResult>[
          MaterialImportPageResult(
            pageNumber: 1,
            status: MaterialImportPageStatus.completed,
            questions: <MaterialImportQuestion>[
              MaterialImportQuestion(
                question: AiGeneratedQuestion(
                  question: questionText,
                  correctAnswer: 'Alpha',
                  options: const <String>['Alpha', 'Bravo', 'Gamma', 'Delta'],
                  explanation: 'One sentence.',
                  learningObjective: 'Objective',
                  questionType: AiQuestionType.multipleChoice,
                  difficulty: QuestionDifficulty.medium,
                ),
                sourcePage: 1,
                sourceQuote: 'cell facts',
                uncertain: false,
                uncertaintyReason: '',
              ),
            ],
          ),
        ],
      );
    }

    String idFor(String questionText) {
      final Map<String, Object?> json = (jsonDecode(service.buildPortableJson(
        materialId: materialId,
        bankTitle: 'Identity Bank',
        questionType: AiQuestionType.multipleChoice,
        language: 'en',
        result: resultFor(questionText),
      )) as Map)
          .cast<String, Object?>();
      final Map<Object?, Object?> first =
          ((json['questions']! as List<Object?>).first! as Map)
              .cast<Object?, Object?>();
      return first['externalId']! as String;
    }

    final String sameA = idFor('What is the cell?');
    final String sameB = idFor('What is the cell?');
    final String changed = idFor('What is the organelle?');
    expect(sameA, sameB);
    expect(sameA, isNot(changed));
    expect(RegExp(r'-[0-9a-f]{64}$').hasMatch(sameA), isTrue);
    expect(RegExp(r'-[0-9a-f]{64}$').hasMatch(changed), isTrue);
  });
}
