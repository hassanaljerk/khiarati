import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:khiarati/data/database/app_database.dart';
import 'package:khiarati/data/repositories/ai_generation_operation_repository.dart';
import 'package:khiarati/data/repositories/bank_repository.dart';
import 'package:khiarati/data/repositories/question_repository.dart';
import 'package:khiarati/data/services/ai_generation_service.dart';
import 'package:khiarati/data/services/ai_service.dart';
import 'package:khiarati/domain/entities/ai_config.dart';
import 'package:khiarati/domain/entities/ai_generation_operation.dart';
import 'package:khiarati/domain/entities/ai_generation_request.dart';
import 'package:khiarati/domain/entities/ai_question_type.dart';
import 'package:khiarati/domain/entities/question.dart';
import 'package:khiarati/domain/entities/question_difficulty.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _StreamingClient extends http.BaseClient {
  _StreamingClient(this.handler);

  final Future<http.StreamedResponse> Function(http.BaseRequest request)
      handler;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      handler(request);
}

String _bodyText(http.BaseRequest request) {
  if (request is http.Request) {
    return utf8.decode(request.bodyBytes);
  }
  return '';
}

Map<String, Object?> _bodyOf(http.BaseRequest request) =>
    (jsonDecode(_bodyText(request)) as Map).cast<String, Object?>();

String _promptOf(http.BaseRequest request) {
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

Map<String, Object?> _mapItem(
  int page,
  int index, {
  int importance = 3,
}) {
  final String id = 'p$page-i$index';
  return <String, Object?>{
    'id': id,
    'kind': 'concept',
    'statement': 'Statement for $id',
    'quote': 'Quote for $id',
    'importance': importance,
  };
}

String _mapJson(int totalPages, int itemsPerPage) {
  final List<Object?> pages = <Object?>[];
  for (int page = 1; page <= totalPages; page++) {
    pages.add(<String, Object?>{
      'page': page,
      'status': 'ok',
      'reason': '',
      'items': <Object?>[
        for (int i = 1; i <= itemsPerPage; i++)
          _mapItem(page, i, importance: 5 - (i % 4)),
      ],
    });
  }
  return jsonEncode(
      <String, Object?>{'totalPages': totalPages, 'pages': pages});
}

http.StreamedResponse _jsonResponse(String text, {int status = 200}) {
  return http.StreamedResponse(
    Stream<List<int>>.value(
      utf8.encode(jsonEncode(<String, Object?>{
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
      })),
    ),
    status,
    headers: <String, String>{
      'content-type': 'application/json; charset=utf-8',
    },
  );
}

http.StreamedResponse _errorResponse(
  int status,
  String message, {
  Map<String, String>? headers,
}) {
  return http.StreamedResponse(
    Stream<List<int>>.value(
      utf8.encode(jsonEncode(<String, Object?>{
        'error': <String, Object?>{'message': message, 'status': 'ERROR'},
      })),
    ),
    status,
    headers: <String, String>{
      'content-type': 'application/json; charset=utf-8',
      ...?headers,
    },
  );
}

Map<String, Object?> _sseEvent(
  String text, {
  String? finishReason,
  Map<String, Object?>? usage,
}) =>
    <String, Object?>{
      'candidates': <Object?>[
        <String, Object?>{
          'content': <String, Object?>{
            'parts': <Object?>[
              <String, Object?>{'text': text},
            ],
          },
          if (finishReason != null) 'finishReason': finishReason,
        },
      ],
      if (usage != null) 'usageMetadata': usage,
    };

String _sseBody(List<Map<String, Object?>> events) => events
    .map((Map<String, Object?> event) => 'data: ${jsonEncode(event)}\n\n')
    .join();

http.StreamedResponse _sseResponseFromText(
  String text, {
  String finishReason = 'STOP',
  int chunkSize = 37,
}) {
  final List<Map<String, Object?>> events = <Map<String, Object?>>[];
  for (int i = 0; i < text.length; i += chunkSize) {
    final int end = i + chunkSize > text.length ? text.length : i + chunkSize;
    final bool last = end == text.length;
    events.add(
      _sseEvent(
        text.substring(i, end),
        finishReason: last ? finishReason : null,
        usage: last
            ? <String, Object?>{
                'promptTokenCount': 10,
                'candidatesTokenCount': 5,
              }
            : null,
      ),
    );
  }
  return http.StreamedResponse(
    Stream<List<int>>.value(utf8.encode(_sseBody(events))),
    200,
    headers: <String, String>{'content-type': 'text/event-stream'},
  );
}

List<Map<String, Object?>> _rowsForPrompt(String prompt) {
  final List<Map<String, Object?>> rows = <Map<String, Object?>>[];
  final RegExp pattern = RegExp(r'- itemId: (\S+) \| page: (\d+)');
  for (final RegExpMatch match in pattern.allMatches(prompt)) {
    final String id = match.group(1)!;
    final int page = int.parse(match.group(2)!);
    rows.add(<String, Object?>{
      'itemId': id,
      'page': page,
      'question': 'What is concept $id?',
      'options': <String>[
        'Alpha $id',
        'Bravo $id',
        'Gamma $id',
        'Delta $id',
      ],
      'correct_answer': 'Alpha $id',
      'explanation':
          'Alpha $id is correct; Bravo $id is the strongest distractor.',
      'learning_objective': 'Objective $id',
    });
  }
  return rows;
}

String _sseForRows(List<Map<String, Object?>> rows) => _sseBody(
      <Map<String, Object?>>[
        _sseEvent(
          jsonEncode(<String, Object?>{'questions': rows}),
          finishReason: 'STOP',
          usage: <String, Object?>{
            'promptTokenCount': 10,
            'candidatesTokenCount': 5,
          },
        ),
      ],
    );

Future<void> _waitFor(
  Future<bool> Function() condition, {
  Duration timeout = const Duration(seconds: 5),
}) async {
  final DateTime deadline = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(deadline)) {
    if (await condition()) return;
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  throw TimeoutException('condition not met within $timeout');
}

void main() {
  sqfliteFfiInit();

  late Directory dir;
  late AppDatabase database;
  late BankRepository banks;
  late QuestionRepository questions;
  late AiGenerationOperationRepository operations;
  const AiConfig config = AiConfig.gemini();

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('khiarati_streaming');
    database = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: p.join(dir.path, 'streaming.db'),
    );
    banks = BankRepository(database);
    questions = QuestionRepository(database);
    operations = AiGenerationOperationRepository(database);
  });

  tearDown(() async {
    await database.close();
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  AiGenerationService serviceWith(
    http.BaseClient client, {
    Future<void> Function(Duration)? delayOverride,
  }) {
    return AiGenerationService(
      database: database,
      banks: banks,
      questions: questions,
      operations: operations,
      ai: AiService(client: client, retryDelay: Duration.zero),
      sourceDirectory: p.join(dir.path, 'sources'),
      delayOverride: delayOverride,
    );
  }

  AiGenerationRequest request({
    required int count,
    String sourceKind = 'text',
    String sourceText = 'Cell biology source text.',
    Uint8List? pdfBytes,
    String pdfFilename = '',
    String pipelineMode = 'fast',
  }) {
    return AiGenerationRequest(
      materialId: null,
      materialTitle: 'Biology',
      questionType: AiQuestionType.multipleChoice,
      questionCount: count,
      difficulty: QuestionDifficulty.medium,
      outputLanguage: 'en',
      lectureTitle: 'Lecture 1',
      sourceKind: sourceKind,
      sourceText: sourceText,
      pdfBytes: pdfBytes,
      pdfFilename: pdfFilename,
      pipelineMode: pipelineMode,
    );
  }

  test(
      'PDF items are generated from items only and saved as each question completes',
      () async {
    final List<Map<String, Object?>> mapBodies = <Map<String, Object?>>[];
    final List<Map<String, Object?>> streamBodies = <Map<String, Object?>>[];
    final List<String> streamPrompts = <String>[];
    final Completer<void> streamStarted = Completer<void>();
    StreamController<List<int>>? streamController;
    final Uint8List pdfBytes = Uint8List.fromList(
      utf8.encode('%PDF-1.4 SECRET_FULL_PDF_SOURCE_TEXT'),
    );
    final _StreamingClient client =
        _StreamingClient((http.BaseRequest req) async {
      final String prompt = _promptOf(req);
      if (prompt.contains('KNOWLEDGE MAP EXTRACTION')) {
        mapBodies.add(_bodyOf(req));
        return _jsonResponse(_mapJson(1, 2));
      }
      expect(req.url.path, contains(':streamGenerateContent'));
      streamBodies.add(_bodyOf(req));
      streamPrompts.add(prompt);
      final StreamController<List<int>> controller =
          StreamController<List<int>>();
      streamController = controller;
      if (!streamStarted.isCompleted) streamStarted.complete();
      return http.StreamedResponse(
        controller.stream,
        200,
        headers: <String, String>{'content-type': 'text/event-stream'},
      );
    });
    final AiGenerationService service = serviceWith(client);
    final AiGenerationOperation prepared = await service.prepare(
      request(
        count: 2,
        sourceKind: 'pdf',
        sourceText: '',
        pdfBytes: pdfBytes,
        pdfFilename: 'biology.pdf',
      ),
      config: config,
    );
    final List<int> updateCounts = <int>[];
    bool runCompleted = false;
    final Future<AiGenerationOperation> runFuture = service
        .run(
      operation: prepared,
      config: config,
      apiKey: 'test-key',
      onUpdate: (AiGenerationOperation op) {
        if (op.generatedCount > 0) updateCounts.add(op.generatedCount);
      },
    )
        .then((AiGenerationOperation value) {
      runCompleted = true;
      return value;
    });
    await streamStarted.future;
    final List<Map<String, Object?>> rows =
        _rowsForPrompt(streamPrompts.single);
    expect(rows, hasLength(2));
    streamController!.add(
      utf8.encode(
        'data: ${jsonEncode(_sseEvent('{"questions":[${jsonEncode(rows.first)},'))}\n\n',
      ),
    );
    await _waitFor(
        () async => (await questions.getByBank(prepared.bankId!)).length == 1);
    expect(runCompleted, isFalse);
    expect(updateCounts, contains(1));
    streamController!.add(
      utf8.encode(
        'data: ${jsonEncode(_sseEvent('${jsonEncode(rows.last)}]}', finishReason: 'STOP'))}\n\n',
      ),
    );
    await streamController!.close();
    final AiGenerationOperation done = await runFuture;
    expect(done.status, AiGenerationStatus.completed);
    expect(done.generatedCount, 2);
    expect(updateCounts, containsAll(<int>[1, 2]));
    final List<Question> stored = await questions.getByBank(prepared.bankId!);
    expect(stored, hasLength(2));
    expect(stored.first.externalId, contains('p1-i'));
    expect(stored.last.externalId, contains('p1-i'));

    // Map extraction sends the PDF file itself; generation requests carry only
    // assigned items, never the PDF or the whole source.
    expect(mapBodies, hasLength(1));
    final List<Object?> mapParts =
        (((mapBodies.single['contents']! as List<Object?>).first! as Map)
            .cast<String, Object?>())['parts']! as List<Object?>;
    expect(
      mapParts.any((Object? part) =>
          part is Map &&
          part['inlineData'] is Map &&
          (part['inlineData']! as Map)['mimeType'] == 'application/pdf'),
      isTrue,
    );
    expect(streamBodies, hasLength(1));
    final List<Object?> streamParts =
        (((streamBodies.single['contents']! as List<Object?>).first! as Map)
            .cast<String, Object?>())['parts']! as List<Object?>;
    expect(
      streamParts
          .any((Object? part) => part is Map && part.containsKey('inlineData')),
      isFalse,
    );
    expect(streamPrompts.single, contains('itemId: p1-i1'));
    expect(
        streamPrompts.single, isNot(contains('SECRET_FULL_PDF_SOURCE_TEXT')));
  });

  test('at most three streaming requests run in parallel', () async {
    int active = 0;
    int maxActive = 0;
    final Completer<void> threeStarted = Completer<void>();
    final List<String> streamPrompts = <String>[];
    final _StreamingClient client =
        _StreamingClient((http.BaseRequest req) async {
      final String prompt = _promptOf(req);
      if (prompt.contains('KNOWLEDGE MAP EXTRACTION')) {
        return _jsonResponse(_mapJson(3, 10));
      }
      streamPrompts.add(prompt);
      active++;
      if (active > maxActive) maxActive = active;
      if (active == 3 && !threeStarted.isCompleted) threeStarted.complete();
      final List<Map<String, Object?>> rows = _rowsForPrompt(prompt);
      final StreamController<List<int>> controller =
          StreamController<List<int>>();
      unawaited(() async {
        try {
          await threeStarted.future.timeout(const Duration(seconds: 3));
          controller.add(utf8.encode(_sseForRows(rows)));
          await controller.close();
        } catch (error) {
          controller.addError(error);
          await controller.close();
        } finally {
          active--;
        }
      }());
      return http.StreamedResponse(
        controller.stream,
        200,
        headers: <String, String>{'content-type': 'text/event-stream'},
      );
    });
    final AiGenerationService service = serviceWith(client);
    final AiGenerationOperation prepared =
        await service.prepare(request(count: 25), config: config);
    final AiGenerationOperation done = await service.run(
      operation: prepared,
      config: config,
      apiKey: 'test-key',
    );
    expect(done.status, AiGenerationStatus.completed);
    expect(done.generatedCount, 25);
    expect(maxActive, 3);
    expect(streamPrompts, hasLength(3));
    final List<String> allPromptItemIds = <String>[
      for (final String prompt in streamPrompts)
        ...RegExp(r'- itemId: (\S+) \| page: (\d+)')
            .allMatches(prompt)
            .map((RegExpMatch m) => m.group(1)!),
    ];
    expect(allPromptItemIds.toSet().length, 25);
    expect(allPromptItemIds.length, 25);
    expect((await questions.getByBank(done.bankId!)).length, 25);
  });

  test('429 drops concurrency and honors Retry-After', () async {
    int streamCalls = 0;
    int active = 0;
    int maxActive = 0;
    final List<Duration> delays = <Duration>[];
    final _StreamingClient client =
        _StreamingClient((http.BaseRequest req) async {
      final String prompt = _promptOf(req);
      if (prompt.contains('KNOWLEDGE MAP EXTRACTION')) {
        return _jsonResponse(_mapJson(3, 10));
      }
      streamCalls++;
      active++;
      if (active > maxActive) maxActive = active;
      try {
        if (streamCalls == 1) {
          return _errorResponse(
            429,
            'Resource exhausted',
            headers: <String, String>{'retry-after': '1'},
          );
        }
        final List<Map<String, Object?>> rows = _rowsForPrompt(prompt);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        return http.StreamedResponse(
          Stream<List<int>>.value(utf8.encode(_sseForRows(rows))),
          200,
          headers: <String, String>{'content-type': 'text/event-stream'},
        );
      } finally {
        // Active count is released after response stream consumption below;
        // approximate in-flight request count for this concurrency test.
        await Future<void>.delayed(const Duration(milliseconds: 30));
        active--;
      }
    });
    final AiGenerationService service = serviceWith(
      client,
      delayOverride: (Duration duration) async => delays.add(duration),
    );
    final AiGenerationOperation prepared =
        await service.prepare(request(count: 25), config: config);
    final AiGenerationOperation done = await service.run(
      operation: prepared,
      config: config,
      apiKey: 'test-key',
    );
    expect(done.status, AiGenerationStatus.completed);
    expect(done.generatedCount, 25);
    expect(delays, contains(const Duration(seconds: 1)));
    expect(maxActive, lessThanOrEqualTo(3));
    expect(streamCalls, 4);
  });

  test('fatal auth failure stops after one stream request', () async {
    int streamCalls = 0;
    final _StreamingClient client =
        _StreamingClient((http.BaseRequest req) async {
      final String prompt = _promptOf(req);
      if (prompt.contains('KNOWLEDGE MAP EXTRACTION')) {
        return _jsonResponse(_mapJson(1, 2));
      }
      streamCalls++;
      return _errorResponse(401, 'API key not valid');
    });
    final AiGenerationService service = serviceWith(client);
    final AiGenerationOperation prepared =
        await service.prepare(request(count: 2), config: config);
    final AiGenerationOperation failed = await service.run(
      operation: prepared,
      config: config,
      apiKey: 'test-key',
    );
    expect(failed.status, AiGenerationStatus.failed);
    expect(failed.errorCode, 'invalidKey');
    expect(failed.generatedCount, 0);
    expect(streamCalls, 1);
    expect((await questions.getByBank(prepared.bankId!)).isEmpty, isTrue);
  });

  test('broken stream keeps completed question and resume continues remaining',
      () async {
    int streamCalls = 0;
    final List<String> prompts = <String>[];
    final _StreamingClient client =
        _StreamingClient((http.BaseRequest req) async {
      final String prompt = _promptOf(req);
      if (prompt.contains('KNOWLEDGE MAP EXTRACTION')) {
        return _jsonResponse(_mapJson(1, 2));
      }
      streamCalls++;
      prompts.add(prompt);
      final List<Map<String, Object?>> rows = _rowsForPrompt(prompt);
      if (streamCalls == 1) {
        final StreamController<List<int>> controller =
            StreamController<List<int>>();
        unawaited(() async {
          controller.add(
            utf8.encode(
              'data: ${jsonEncode(_sseEvent('{"questions":[${jsonEncode(rows.first)},'))}\n\n',
            ),
          );
          await Future<void>.delayed(const Duration(milliseconds: 10));
          controller.addError(http.ClientException('broken stream'));
          await controller.close();
        }());
        return http.StreamedResponse(
          controller.stream,
          200,
          headers: <String, String>{'content-type': 'text/event-stream'},
        );
      }
      return http.StreamedResponse(
        Stream<List<int>>.value(utf8.encode(_sseForRows(rows))),
        200,
        headers: <String, String>{'content-type': 'text/event-stream'},
      );
    });
    final AiGenerationService service = serviceWith(client);
    final AiGenerationOperation prepared =
        await service.prepare(request(count: 2), config: config);
    final AiGenerationOperation failed = await service.run(
      operation: prepared,
      config: config,
      apiKey: 'test-key',
    );
    expect(failed.status, AiGenerationStatus.failed);
    expect(failed.errorCode, 'network');
    expect(failed.generatedCount, 1);
    expect((await questions.getByBank(prepared.bankId!)).length, 1);

    final AiGenerationOperation resumed = await service.resume(
      operationId: failed.id,
      config: config,
      apiKey: 'test-key',
    );
    expect(resumed.status, AiGenerationStatus.completed);
    expect(resumed.generatedCount, 2);
    expect((await questions.getByBank(prepared.bankId!)).length, 2);
    expect(prompts, hasLength(2));
    final String firstPrompt = prompts.first;
    final String secondPrompt = prompts.last;
    final Set<String> firstIds = RegExp(r'- itemId: (\S+) \| page: \d+')
        .allMatches(firstPrompt)
        .map((RegExpMatch m) => m.group(1)!)
        .toSet();
    final Set<String> secondIds = RegExp(r'- itemId: (\S+) \| page: \d+')
        .allMatches(secondPrompt)
        .map((RegExpMatch m) => m.group(1)!)
        .toSet();
    expect(firstIds.length, 2);
    expect(secondIds.length, 1);
    expect(firstIds.intersection(secondIds), isEmpty);
  });

  test('truncated stream keeps completed question and resume continues',
      () async {
    int streamCalls = 0;
    final _StreamingClient client =
        _StreamingClient((http.BaseRequest req) async {
      final String prompt = _promptOf(req);
      if (prompt.contains('KNOWLEDGE MAP EXTRACTION')) {
        return _jsonResponse(_mapJson(1, 2));
      }
      streamCalls++;
      final List<Map<String, Object?>> rows = _rowsForPrompt(prompt);
      if (streamCalls == 1) {
        final List<Map<String, Object?>> events = <Map<String, Object?>>[
          _sseEvent('{"questions":[${jsonEncode(rows.first)},'),
          _sseEvent('', finishReason: 'MAX_TOKENS'),
        ];
        return http.StreamedResponse(
          Stream<List<int>>.value(utf8.encode(_sseBody(events))),
          200,
          headers: <String, String>{'content-type': 'text/event-stream'},
        );
      }
      return http.StreamedResponse(
        Stream<List<int>>.value(utf8.encode(_sseForRows(rows))),
        200,
        headers: <String, String>{'content-type': 'text/event-stream'},
      );
    });
    final AiGenerationService service = serviceWith(client);
    final AiGenerationOperation prepared =
        await service.prepare(request(count: 2), config: config);
    final AiGenerationOperation failed = await service.run(
      operation: prepared,
      config: config,
      apiKey: 'test-key',
    );
    expect(failed.status, AiGenerationStatus.failed);
    expect(failed.errorCode, 'incomplete');
    expect(failed.generatedCount, 1);
    final AiGenerationOperation resumed = await service.resume(
      operationId: failed.id,
      config: config,
      apiKey: 'test-key',
    );
    expect(resumed.status, AiGenerationStatus.completed);
    expect(resumed.generatedCount, 2);
    expect((await questions.getByBank(prepared.bankId!)).length, 2);
  });

  test('stop and resume keep the persisted allocation without duplicates',
      () async {
    final List<String> prompts = <String>[];
    bool stopSent = false;
    final _StreamingClient client =
        _StreamingClient((http.BaseRequest req) async {
      final String prompt = _promptOf(req);
      if (prompt.contains('KNOWLEDGE MAP EXTRACTION')) {
        return _jsonResponse(_mapJson(2, 10));
      }
      prompts.add(prompt);
      final List<Map<String, Object?>> rows = _rowsForPrompt(prompt);
      return http.StreamedResponse(
        Stream<List<int>>.value(utf8.encode(_sseForRows(rows))),
        200,
        headers: <String, String>{'content-type': 'text/event-stream'},
      );
    });
    final AiGenerationService service = serviceWith(client);
    final AiGenerationOperation prepared =
        await service.prepare(request(count: 20), config: config);
    final AiGenerationOperation paused = await service.run(
      operation: prepared,
      config: config,
      apiKey: 'test-key',
      onUpdate: (AiGenerationOperation op) {
        if (!stopSent && op.generatedCount >= 2) {
          stopSent = true;
          service.requestStop(op.id);
        }
      },
    );
    expect(paused.status, AiGenerationStatus.paused);
    expect(paused.generatedCount, 2);
    final List<Question> pausedQuestions =
        await questions.getByBank(prepared.bankId!);
    expect(pausedQuestions, hasLength(2));
    final List<String> firstRunPrompts = List<String>.of(prompts);
    expect(firstRunPrompts, isNotEmpty);

    final AiGenerationOperation resumed = await service.resume(
      operationId: paused.id,
      config: config,
      apiKey: 'test-key',
    );
    expect(resumed.status, AiGenerationStatus.completed);
    expect(resumed.generatedCount, 20);
    final List<Question> stored = await questions.getByBank(prepared.bankId!);
    expect(stored, hasLength(20));
    expect(stored.map((Question q) => q.externalId).toSet().length, 20);
    expect(stored.map((Question q) => q.text).toSet().length, 20);

    final List<String> resumePrompts = prompts.sublist(firstRunPrompts.length);
    final Set<String> doneIds = pausedQuestions
        .map((Question q) {
          final RegExpMatch? match =
              RegExp(r'-(p\d+-i\d+)$').firstMatch(q.externalId);
          return match?.group(1) ?? '';
        })
        .where((String id) => id.isNotEmpty)
        .toSet();
    expect(doneIds.length, 2);
    final List<String> resumeIds = <String>[
      for (final String prompt in resumePrompts)
        ...RegExp(r'- itemId: (\S+) \| page: \d+')
            .allMatches(prompt)
            .map((RegExpMatch m) => m.group(1)!),
    ];
    expect(resumeIds.toSet().intersection(doneIds), isEmpty);
    expect(resumeIds.toSet().length, 18);
  });
}
