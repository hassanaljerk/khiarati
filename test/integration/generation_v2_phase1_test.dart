import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:khiarati/data/database/app_database.dart';
import 'package:khiarati/data/repositories/ai_generation_operation_repository.dart';
import 'package:khiarati/data/repositories/bank_repository.dart';
import 'package:khiarati/data/repositories/question_repository.dart';
import 'package:khiarati/data/services/ai_generation_service.dart';
import 'package:khiarati/data/services/ai_service.dart';
import 'package:khiarati/domain/entities/ai_config.dart';
import 'package:khiarati/domain/entities/ai_generation_operation.dart';
import 'package:khiarati/domain/entities/ai_generation_progress.dart';
import 'package:khiarati/domain/entities/ai_generation_request.dart';
import 'package:khiarati/domain/entities/ai_question_type.dart';
import 'package:khiarati/domain/entities/material.dart';
import 'package:khiarati/domain/entities/question.dart';
import 'package:khiarati/domain/entities/question_difficulty.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

http.Response _gemini(String text) => http.Response(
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

Map<String, Object?> _bodyOf(http.Request request) =>
    (jsonDecode(utf8.decode(request.bodyBytes)) as Map).cast<String, Object?>();

String _promptOf(http.Request request) {
  final Map<String, Object?> body = _bodyOf(request);
  final List<Object?> contents = body['contents']! as List<Object?>;
  final Map<String, Object?> content =
      (contents.first! as Map).cast<String, Object?>();
  final List<Object?> parts = content['parts']! as List<Object?>;
  for (final Object? part in parts) {
    if (part is Map && part['text'] is String) return part['text']! as String;
  }
  return '';
}

int _batchSizeOf(String prompt) {
  final RegExpMatch? match =
      RegExp(r'Questions requested in this batch: (\d+)').firstMatch(prompt);
  return int.parse(match?.group(1) ?? '1');
}

Map<String, Object?> _mcq(int index) => <String, Object?>{
      'question': 'Explain concept$index within system$index?',
      'options': <String>[
        'Alpha $index',
        'Bravo $index',
        'Gamma $index',
        'Delta $index',
      ],
      'correct_answer': 'Alpha $index',
      'explanation': 'Explanation for concept $index.',
      'learning_objective': 'Objective $index',
    };

Map<String, Object?> _qa(int index) => <String, Object?>{
      'question': 'What is concept$index?',
      'correct_answer': 'Answer $index',
      'learning_objective': 'Objective $index',
    };

String _batchJson(List<Map<String, Object?>> questions) =>
    jsonEncode(<String, Object?>{'questions': questions});

void main() {
  sqfliteFfiInit();

  late Directory dir;
  late AppDatabase database;
  late BankRepository banks;
  late QuestionRepository questions;
  late AiGenerationOperationRepository operations;
  const AiConfig config = AiConfig.gemini();

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('khiarati_gen_v2_p1');
    database = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: p.join(dir.path, 'gen_v2_p1.db'),
    );
    banks = BankRepository(database);
    questions = QuestionRepository(database);
    operations = AiGenerationOperationRepository(database);
  });

  tearDown(() async {
    await database.close();
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  AiGenerationService serviceWith(MockClient client) {
    return AiGenerationService(
      database: database,
      banks: banks,
      questions: questions,
      operations: operations,
      ai: AiService(client: client, retryDelay: Duration.zero),
      sourceDirectory: p.join(dir.path, 'sources'),
    );
  }

  AiGenerationRequest request({
    required String source,
    AiQuestionType type = AiQuestionType.multipleChoice,
    int count = 2,
    String sourceKind = 'text',
    Uint8List? pdfBytes,
    String pdfFilename = '',
  }) {
    return AiGenerationRequest(
      materialId: null,
      materialTitle: 'Biology',
      questionType: type,
      questionCount: count,
      difficulty: QuestionDifficulty.medium,
      outputLanguage: 'en',
      lectureTitle: 'Lecture 1',
      sourceKind: sourceKind,
      sourceText: source,
      pdfBytes: pdfBytes,
      pdfFilename: pdfFilename,
      pipelineMode: 'batch',
    );
  }

  test('D1: a PDF request contains the PDF file, not extractor text', () async {
    const String pdfText = '''%PDF-1.4
1 0 obj << /Type /Page /Contents 2 0 R >> endobj
2 0 obj << /Length 25 >> stream
BT (Alpha source content) Tj ET
endstream endobj
''';
    final Uint8List pdfBytes = Uint8List.fromList(utf8.encode(pdfText));
    final List<Map<String, Object?>> bodies = <Map<String, Object?>>[];
    final List<String> prompts = <String>[];
    final AiGenerationService service = serviceWith(
      MockClient((http.Request req) async {
        bodies.add(_bodyOf(req));
        prompts.add(_promptOf(req));
        return _gemini(
          _batchJson(<Map<String, Object?>>[_mcq(1)]),
        );
      }),
    );
    final AiGenerationOperation prepared = await service.prepare(
      request(
        source: '',
        sourceKind: 'pdf',
        pdfBytes: pdfBytes,
        pdfFilename: 'lecture.pdf',
        count: 1,
      ),
      config: config,
    );
    final AiGenerationOperation done = await service.run(
      operation: prepared,
      config: config,
      apiKey: 'test-key',
    );
    expect(done.status, AiGenerationStatus.completed);
    expect(bodies, isNotEmpty);
    final Map<String, Object?> content =
        ((bodies.first['contents']! as List<Object?>).first! as Map)
            .cast<String, Object?>();
    final List<Object?> parts = content['parts']! as List<Object?>;
    final bool hasInlinePdf = parts.any((Object? part) {
      if (part is! Map) return false;
      final Object? inline = part['inlineData'];
      return inline is Map &&
          inline['mimeType'] == 'application/pdf' &&
          inline['data'] == base64Encode(pdfBytes);
    });
    expect(hasInlinePdf, isTrue);
    expect(
        prompts.any((String p) => p.contains('Alpha source content')), isFalse);
  });

  test('D1: a large PDF request uses fileUri instead of inlineData', () async {
    final Uint8List largePdf = Uint8List(8 * 1024 * 1024 + 1);
    largePdf.setRange(0, 5, utf8.encode('%PDF-'));
    final List<Map<String, Object?>> generateBodies = <Map<String, Object?>>[];
    final AiGenerationService service = serviceWith(
      MockClient((http.Request req) async {
        if (req.url.path.contains('/upload/')) {
          return http.Response(
            jsonEncode(<String, Object?>{
              'file': <String, Object?>{
                'name': 'files/large',
                'uri':
                    'https://generativelanguage.googleapis.com/v1beta/files/large',
                'state': 'ACTIVE',
              },
            }),
            200,
            headers: <String, String>{
              'content-type': 'application/json; charset=utf-8',
            },
          );
        }
        generateBodies.add(_bodyOf(req));
        return _gemini(
          _batchJson(<Map<String, Object?>>[_mcq(1)]),
        );
      }),
    );
    final AiGenerationOperation prepared = await service.prepare(
      request(
        source: '',
        sourceKind: 'pdf',
        pdfBytes: largePdf,
        pdfFilename: 'large.pdf',
        count: 1,
      ),
      config: config,
    );
    final AiGenerationOperation done = await service.run(
      operation: prepared,
      config: config,
      apiKey: 'test-key',
    );
    expect(done.status, AiGenerationStatus.completed);
    expect(generateBodies, isNotEmpty);
    final Map<String, Object?> content =
        ((generateBodies.first['contents']! as List<Object?>).first! as Map)
            .cast<String, Object?>();
    final List<Object?> parts = content['parts']! as List<Object?>;
    expect(
      parts.any((Object? part) =>
          part is Map &&
          part['fileData'] is Map &&
          (part['fileData']! as Map)['fileUri'] ==
              'https://generativelanguage.googleapis.com/v1beta/files/large'),
      isTrue,
    );
    expect(
      parts
          .any((Object? part) => part is Map && part.containsKey('inlineData')),
      isFalse,
    );
  });

  test('D6 regression: native PDF Definitions request is accepted', () async {
    const String pdfText = '''%PDF-1.4
1 0 obj << /Type /Page /Contents 2 0 R >> endobj
2 0 obj << /Length 25 >> stream
BT (Alpha source content) Tj ET
endstream endobj
''';
    final Uint8List pdfBytes = Uint8List.fromList(utf8.encode(pdfText));
    final List<Map<String, Object?>> bodies = <Map<String, Object?>>[];
    final AiGenerationService service = serviceWith(
      MockClient((http.Request req) async {
        final String prompt = _promptOf(req);
        if (prompt.contains('KNOWLEDGE MAP EXTRACTION')) {
          return _gemini(
            jsonEncode(<String, Object?>{
              'totalPages': 1,
              'pages': <Object?>[
                <String, Object?>{
                  'page': 1,
                  'status': 'ok',
                  'reason': '',
                  'items': <Object?>[
                    <String, Object?>{
                      'id': 'p1-i1',
                      'kind': 'definition',
                      'statement': 'Alpha source content defines Cell.',
                      'quote': 'Alpha source content defines Cell.',
                      'importance': 4,
                    },
                  ],
                },
              ],
            }),
          );
        }
        bodies.add(_bodyOf(req));
        return _gemini(
          _batchJson(<Map<String, Object?>>[
            <String, Object?>{
              'question': 'Define the following term: cell',
              'term': 'Cell',
              'correct_answer': 'The basic structural unit of life.',
              'learning_objective': 'Cell definition',
            },
          ]),
        );
      }),
    );
    final AiGenerationOperation prepared = await service.prepare(
      request(
        source: '',
        sourceKind: 'pdf',
        pdfBytes: pdfBytes,
        pdfFilename: 'definitions.pdf',
        type: AiQuestionType.definitions,
        count: 1,
      ),
      config: config,
    );
    final AiGenerationOperation done = await service.run(
      operation: prepared,
      config: config,
      apiKey: 'test-key',
    );
    expect(done.status, AiGenerationStatus.completed);
    expect(done.generatedCount, 1);
    expect(bodies, isNotEmpty);
    final List<Question> stored = await questions.getByBank(done.bankId!);
    expect(stored.length, 1);
    expect(stored.single.answerText, 'The basic structural unit of life.');
  });

  test('D6 regression: native PDF English terminology request is accepted',
      () async {
    const String pdfText = '''%PDF-1.4
1 0 obj << /Type /Page /Contents 2 0 R >> endobj
2 0 obj << /Length 25 >> stream
BT (Alpha source content) Tj ET
endstream endobj
''';
    final Uint8List pdfBytes = Uint8List.fromList(utf8.encode(pdfText));
    final List<Map<String, Object?>> bodies = <Map<String, Object?>>[];
    final AiGenerationService service = serviceWith(
      MockClient((http.Request req) async {
        final String prompt = _promptOf(req);
        if (prompt.contains('KNOWLEDGE MAP EXTRACTION')) {
          return _gemini(
            jsonEncode(<String, Object?>{
              'totalPages': 1,
              'pages': <Object?>[
                <String, Object?>{
                  'page': 1,
                  'status': 'ok',
                  'reason': '',
                  'items': <Object?>[
                    <String, Object?>{
                      'id': 'p1-i1',
                      'kind': 'term',
                      'statement': 'Alpha source content Cell Membrane',
                      'quote': 'Alpha source content Cell Membrane',
                      'importance': 4,
                    },
                  ],
                },
              ],
            }),
          );
        }
        bodies.add(_bodyOf(req));
        return _gemini(
          _batchJson(<Map<String, Object?>>[
            <String, Object?>{
              'question': 'ما المصطلح الإنجليزي؟',
              'source_language': 'ar',
              'target_language': 'en',
              'correct_answer': 'Cell Membrane',
              'accepted_answers': <String>[],
              'learning_objective': 'Extract literal term',
            },
          ]),
        );
      }),
    );
    final AiGenerationOperation prepared = await service.prepare(
      request(
        source: '',
        sourceKind: 'pdf',
        pdfBytes: pdfBytes,
        pdfFilename: 'terminology.pdf',
        type: AiQuestionType.translationWriting,
        count: 1,
      ),
      config: config,
    );
    final AiGenerationOperation done = await service.run(
      operation: prepared,
      config: config,
      apiKey: 'test-key',
    );
    expect(done.status, AiGenerationStatus.completed);
    expect(done.generatedCount, 1);
    expect(bodies, isNotEmpty);
    final List<Question> stored = await questions.getByBank(done.bankId!);
    expect(stored.length, 1);
    expect(stored.single.answerText, 'Cell Membrane');
  });

  test('D2: two consecutive generations from one source both produce questions',
      () async {
    int counter = 0;
    final AiGenerationService service = serviceWith(
      MockClient((http.Request req) async {
        final int size = _batchSizeOf(_promptOf(req));
        return _gemini(
          _batchJson(<Map<String, Object?>>[
            for (int i = 0; i < size; i++) _mcq(++counter),
          ]),
        );
      }),
    );
    const String source = 'Page one source.\fPage two source.';
    final AiGenerationOperation first = await service.prepare(
      request(source: source, count: 2),
      config: config,
    );
    final AiGenerationOperation firstDone = await service.run(
      operation: first,
      config: config,
      apiKey: 'test-key',
    );
    expect(firstDone.status, AiGenerationStatus.completed);
    expect(firstDone.generatedCount, 2);

    final AiGenerationOperation second = await service.prepare(
      AiGenerationRequest(
        materialId: firstDone.materialId,
        materialTitle: 'Biology',
        questionType: AiQuestionType.multipleChoice,
        questionCount: 2,
        difficulty: QuestionDifficulty.medium,
        outputLanguage: 'en',
        lectureTitle: 'Lecture 2',
        sourceKind: 'text',
        sourceText: source,
        pipelineMode: 'batch',
      ),
      config: config,
    );
    final AiGenerationOperation secondDone = await service.run(
      operation: second,
      config: config,
      apiKey: 'test-key',
    );
    expect(secondDone.status, AiGenerationStatus.completed);
    expect(secondDone.generatedCount, 2);
  });

  test('D2: a second question type from the same source also works', () async {
    int counter = 0;
    final AiGenerationService service = serviceWith(
      MockClient((http.Request req) async {
        final String prompt = _promptOf(req);
        if (prompt.contains('Question type: questionAnswer') ||
            prompt.contains('Open-ended Questions and Answers')) {
          return _gemini(
            _batchJson(<Map<String, Object?>>[_qa(++counter)]),
          );
        }
        final int size = _batchSizeOf(prompt);
        return _gemini(
          _batchJson(<Map<String, Object?>>[
            for (int i = 0; i < size; i++) _mcq(++counter),
          ]),
        );
      }),
    );
    const String source = 'Page one source.\fPage two source.';
    final AiGenerationOperation first = await service.prepare(
      request(source: source, count: 2),
      config: config,
    );
    final AiGenerationOperation firstDone = await service.run(
      operation: first,
      config: config,
      apiKey: 'test-key',
    );
    expect(firstDone.generatedCount, 2);

    final AiGenerationOperation second = await service.prepare(
      AiGenerationRequest(
        materialId: firstDone.materialId,
        materialTitle: 'Biology',
        questionType: AiQuestionType.questionAnswer,
        questionCount: 2,
        difficulty: QuestionDifficulty.medium,
        outputLanguage: 'en',
        lectureTitle: 'Lecture 2',
        sourceKind: 'text',
        sourceText: source,
        pipelineMode: 'batch',
      ),
      config: config,
    );
    final AiGenerationOperation secondDone = await service.run(
      operation: second,
      config: config,
      apiKey: 'test-key',
    );
    expect(secondDone.status, AiGenerationStatus.completed);
    expect(secondDone.generatedCount, greaterThan(0));
  });

  test('D3: requested questions are spread across all pages', () async {
    int counter = 0;
    final List<String> prompts = <String>[];
    final AiGenerationService service = serviceWith(
      MockClient((http.Request req) async {
        final String prompt = _promptOf(req);
        prompts.add(prompt);
        final int size = _batchSizeOf(prompt);
        return _gemini(
          _batchJson(<Map<String, Object?>>[
            for (int i = 0; i < size; i++) _mcq(++counter),
          ]),
        );
      }),
    );
    final AiGenerationOperation prepared = await service.prepare(
      request(
        source: 'Alpha page one.\fBeta page two.\fGamma page three.',
        count: 6,
      ),
      config: config,
    );
    final AiGenerationOperation done = await service.run(
      operation: prepared,
      config: config,
      apiKey: 'test-key',
    );
    expect(done.status, AiGenerationStatus.completed);
    expect(done.generatedCount, 6);
    expect(prompts.any((String p) => p.contains('Alpha page one.')), isTrue);
    expect(prompts.any((String p) => p.contains('Beta page two.')), isTrue);
    expect(prompts.any((String p) => p.contains('Gamma page three.')), isTrue);
    final List<Question> stored = await questions.getByBank(done.bankId!);
    expect(stored.length, 6);
    expect(
      stored
          .map((Question q) => q.externalId)
          .where((String id) => id.contains('-p1-'))
          .length,
      lessThan(6),
    );
  });

  test('D5: an invalid key stops immediately with the real error code',
      () async {
    final List<String> prompts = <String>[];
    final AiGenerationService service = serviceWith(
      MockClient((http.Request req) async {
        prompts.add(_promptOf(req));
        return http.Response(
          '{"error":{"message":"API key not valid","status":"INVALID_ARGUMENT"}}',
          401,
        );
      }),
    );
    final AiGenerationOperation prepared = await service.prepare(
      request(
        source: 'Alpha page one.\fBeta page two.\fGamma page three.',
        count: 3,
      ),
      config: config,
    );
    final AiGenerationOperation failed = await service.run(
      operation: prepared,
      config: config,
      apiKey: 'test-key',
    );
    expect(failed.status, AiGenerationStatus.failed);
    expect(failed.errorCode, 'invalidKey');
    expect(prompts.length, 1);
  });

  test('D5: quota exhaustion stops immediately with the real error code',
      () async {
    final List<String> prompts = <String>[];
    final AiGenerationService service = serviceWith(
      MockClient((http.Request req) async {
        prompts.add(_promptOf(req));
        return http.Response(
          '{"error":{"message":"Quota exceeded","status":"RESOURCE_EXHAUSTED"}}',
          429,
        );
      }),
    );
    final AiGenerationOperation prepared = await service.prepare(
      request(
        source: 'Alpha page one.\fBeta page two.',
        count: 2,
      ),
      config: config,
    );
    final AiGenerationOperation failed = await service.run(
      operation: prepared,
      config: config,
      apiKey: 'test-key',
    );
    expect(failed.status, AiGenerationStatus.failed);
    expect(failed.errorCode, 'quota');
    expect(prompts.length, 1);
  });

  test('D7: operation progress sidecar prunes old entries', () async {
    final int materialId = await banks.createMaterial(
      const StudyMaterial(title: 'Biology'),
    );
    final DateTime now = DateTime(2026, 12, 29, 10);
    for (int i = 0; i < 55; i++) {
      await operations.insert(
        AiGenerationOperation(
          id: 'op-$i',
          materialId: materialId,
          materialTitle: 'Biology',
          questionType: AiQuestionType.multipleChoice,
          difficulty: QuestionDifficulty.medium,
          outputLanguage: 'en',
          requestedCount: 2,
          generatedCount: 0,
          completedBatches: 0,
          rejectedDuplicates: 0,
          status: AiGenerationStatus.completed,
          stage: AiGenerationStage.completed,
          model: 'gemini-3.8-flash',
          sourceKind: 'text',
          sourceTitle: 'Lecture',
          sourceText: 'Page one.\fPage two.',
          sourceFilePath: '',
          sourceLanguage: 'ar',
          targetLanguage: 'en',
          errorCode: '',
          errorDetail: '',
          totalPages: 2,
          completedPages: 2,
          createdAt: now,
          updatedAt: now,
          startedAt: now,
          finishedAt: now,
        ),
      );
    }
    final File sidecar = File(p.join(dir.path, 'ai_operation_progress.json'));
    expect(sidecar.existsSync(), isTrue);
    final Map<String, Object?> entries =
        (jsonDecode(sidecar.readAsStringSync()) as Map).cast<String, Object?>();
    expect(entries.length, lessThanOrEqualTo(50));
  });
}
