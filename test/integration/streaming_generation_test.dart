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

int _batchSizeOf(String prompt) {
  final RegExpMatch? match = RegExp(
    r'Questions requested in this batch: (\d+)',
  ).firstMatch(prompt);
  if (match != null) return int.parse(match.group(1)!);
  final RegExpMatch? fallback =
      RegExp(r'Generate up to (\d+)').firstMatch(prompt);
  return int.parse(fallback?.group(1) ?? '1');
}

Map<String, Object?> _mcq(String label) => <String, Object?>{
      'question': 'Question $label?',
      'options': <String>[
        'Alpha $label',
        'Bravo $label',
        'Gamma $label',
        'Delta $label',
      ],
      'correct_answer': 'Alpha $label',
      'explanation': 'Explanation for $label.',
      'learning_objective': 'Objective $label',
    };

List<Map<String, Object?>> _rowsForCount(int count, String prefix) =>
    <Map<String, Object?>>[
      for (int i = 1; i <= count; i++) _mcq('$prefix-$i'),
    ];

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

http.StreamedResponse _sseResponse(String body, {int status = 200}) {
  return http.StreamedResponse(
    Stream<List<int>>.value(utf8.encode(body)),
    status,
    headers: <String, String>{'content-type': 'text/event-stream'},
  );
}

http.StreamedResponse _errorResponse(
  int status,
  Map<String, Object?> body, {
  Map<String, String>? headers,
}) {
  return http.StreamedResponse(
    Stream<List<int>>.value(utf8.encode(jsonEncode(body))),
    status,
    headers: <String, String>{
      'content-type': 'application/json; charset=utf-8',
      ...?headers,
    },
  );
}

Map<String, Object?> _quotaBody(String status, String quotaId) =>
    <String, Object?>{
      'error': <String, Object?>{
        'message': status,
        'status': status,
        'details': <Object?>[
          <String, Object?>{
            'violations': <Object?>[
              <String, Object?>{'quotaId': quotaId},
            ],
          },
        ],
      },
    };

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

String _longSource(int paragraphs) {
  final StringBuffer out = StringBuffer();
  for (int i = 1; i <= paragraphs; i++) {
    if (i > 1) out.write('\n\n');
    out.write('Section $i unique topic. ');
    for (int j = 0; j < 12; j++) {
      out.write('Detailed explanation sentence about topic $i. ');
    }
  }
  return out.toString();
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
      pipelineMode: 'fast',
    );
  }

  test(
      'PDF Fast sends the PDF directly and saves each streamed row immediately',
      () async {
    final List<Map<String, Object?>> bodies = <Map<String, Object?>>[];
    final Completer<void> started = Completer<void>();
    StreamController<List<int>>? controller;
    final Uint8List pdfBytes = Uint8List.fromList(
      utf8.encode('%PDF-1.4 SECRET_FULL_PDF_SOURCE_TEXT'),
    );
    final _StreamingClient client =
        _StreamingClient((http.BaseRequest req) async {
      bodies.add(_bodyOf(req));
      controller = StreamController<List<int>>();
      if (!started.isCompleted) started.complete();
      return http.StreamedResponse(
        controller!.stream,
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
        pdfFilename: 'lecture.pdf',
      ),
      config: config,
    );
    final List<int> savedCounts = <int>[];
    bool runFinished = false;
    final Future<AiGenerationOperation> future = service
        .run(
          operation: prepared,
          config: config,
          apiKey: 'test-key',
          onUpdate: (AiGenerationOperation op) {
            if (op.generatedCount > 0) savedCounts.add(op.generatedCount);
          },
        )
        .whenComplete(() => runFinished = true);
    await started.future;
    controller!.add(utf8.encode(_sseBody(<Map<String, Object?>>[
      _sseEvent('{"questions":[${jsonEncode(_mcq('pdf-1'))},'),
    ])));
    await _waitFor(
      () async =>
          (await questions.getByBank(prepared.bankId!)).length == 1 &&
          savedCounts.contains(1),
    );
    expect(runFinished, isFalse);
    controller!.add(utf8.encode(_sseBody(<Map<String, Object?>>[
      _sseEvent(
        '${jsonEncode(_mcq('pdf-2'))}]}',
        finishReason: 'STOP',
      ),
    ])));
    await controller!.close();
    final AiGenerationOperation done = await future;
    expect(done.status, AiGenerationStatus.completed);
    expect(done.generatedCount, 2);
    expect(savedCounts, containsAllInOrder(<int>[1, 2]));
    expect(await questions.getByBank(prepared.bankId!), hasLength(2));
    expect(bodies, hasLength(1));
    expect(bodies.single.containsKey('generationConfig'), isTrue);
    final List<Object?> parts =
        (((bodies.single['contents']! as List<Object?>).first! as Map)['parts']!
            as List<Object?>);
    expect(
      parts
          .any((Object? part) => part is Map && part.containsKey('inlineData')),
      isTrue,
    );
    expect(_promptOfCache(bodies.single), isNot(contains('SECRET_FULL_PDF')));
  });

  test('Fast runs at most three parallel requests and never exceeds requested',
      () async {
    int active = 0;
    int maxActive = 0;
    int requests = 0;
    int counter = 0;
    final List<String> prompts = <String>[];
    final _StreamingClient client =
        _StreamingClient((http.BaseRequest req) async {
      final String prompt = _promptOf(req);
      prompts.add(prompt);
      final int size = _batchSizeOf(prompt);
      requests++;
      active++;
      if (active > maxActive) maxActive = active;
      await Future<void>.delayed(const Duration(milliseconds: 30));
      active--;
      final List<Map<String, Object?>> rows = <Map<String, Object?>>[
        for (int i = 0; i < size; i++) _mcq('parallel-${++counter}'),
      ];
      return _sseResponse(_sseForRows(rows));
    });
    final AiGenerationService service = serviceWith(client);
    final AiGenerationOperation prepared = await service.prepare(
      request(count: 25, sourceText: _longSource(8)),
      config: config,
    );
    final AiGenerationOperation done = await service.run(
      operation: prepared,
      config: config,
      apiKey: 'test-key',
    );
    final List<Question> stored = await questions.getByBank(prepared.bankId!);
    expect(done.status, AiGenerationStatus.completed);
    expect(done.generatedCount, 25);
    expect(stored, hasLength(25));
    expect(stored.map((Question q) => q.text).toSet(), hasLength(25));
    expect(maxActive, lessThanOrEqualTo(3));
    expect(maxActive, 3);
    expect(requests, 3);
    expect(prompts, hasLength(3));
    expect(
      prompts.map(_batchSizeOf).fold<int>(0, (int sum, int n) => sum + n),
      25,
    );
  });

  test(
      'Fast deduplicates across parallel streams, saves out of order, and tops up',
      () async {
    final Completer<void> bothStarted = Completer<void>();
    int calls = 0;
    final List<String> prompts = <String>[];
    final _StreamingClient client =
        _StreamingClient((http.BaseRequest req) async {
      final String prompt = _promptOf(req);
      prompts.add(prompt);
      final int call = ++calls;
      if (call <= 2) {
        if (call == 2) bothStarted.complete();
        await bothStarted.future;
      }
      if (call == 1) {
        await Future<void>.delayed(const Duration(milliseconds: 60));
        return _sseResponse(_sseForRows(<Map<String, Object?>>[
          _mcq('shared'),
          for (int i = 1; i <= 9; i++) _mcq('call1-$i'),
        ]));
      }
      if (call == 2) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
        return _sseResponse(_sseForRows(<Map<String, Object?>>[
          _mcq('shared'),
          for (int i = 1; i <= 9; i++) _mcq('call2-$i'),
        ]));
      }
      final int size = _batchSizeOf(prompt);
      return _sseResponse(_sseForRows(<Map<String, Object?>>[
        for (int i = 1; i <= size; i++) _mcq('topup-$i'),
      ]));
    });
    final AiGenerationService service = serviceWith(client);
    final AiGenerationOperation prepared = await service.prepare(
      request(count: 20, sourceText: _longSource(2)),
      config: config,
    );
    final AiGenerationOperation done = await service.run(
      operation: prepared,
      config: config,
      apiKey: 'test-key',
    );
    final List<Question> stored = await questions.getByBank(prepared.bankId!);
    expect(done.status, AiGenerationStatus.completed);
    expect(done.generatedCount, 20);
    expect(done.rejectedDuplicates, 1);
    expect(done.rejectedReasons['duplicate'], 1);
    expect(stored, hasLength(20));
    expect(stored.map((Question q) => q.text).toSet(), hasLength(20));
    expect(stored.first.text, 'Question shared?');
    expect(stored[1].text, 'Question call2-1?');
    expect(calls, 3);
    expect(prompts.first, isNot(equals(prompts[1])));
  });

  test(
      'Fast stop cancels active streams, ignores late rows and resumes cleanly',
      () async {
    int calls = 0;
    final List<Question> savedRows = <Question>[];
    StreamController<List<int>>? firstController;
    final _StreamingClient client =
        _StreamingClient((http.BaseRequest req) async {
      final int call = ++calls;
      final int size = _batchSizeOf(_promptOf(req));
      if (call > 1) {
        return _sseResponse(_sseForRows(_rowsForCount(size, 'resume$call')));
      }
      final StreamController<List<int>> controller =
          StreamController<List<int>>();
      Future<void>.microtask(() async {
        controller.add(utf8.encode(_sseBody(<Map<String, Object?>>[
          _sseEvent('{"questions":[${jsonEncode(_mcq('stop-1'))},'),
        ])));
        await Future<void>.delayed(const Duration(milliseconds: 20));
        controller.add(utf8.encode(_sseBody(<Map<String, Object?>>[
          _sseEvent('${jsonEncode(_mcq('stop-2'))},'),
        ])));
      });
      firstController = controller;
      return http.StreamedResponse(
        controller.stream,
        200,
        headers: <String, String>{'content-type': 'text/event-stream'},
      );
    });
    final AiGenerationService service = serviceWith(client);
    final AiGenerationOperation prepared = await service.prepare(
      request(count: 5, sourceText: 'Only one short section.'),
      config: config,
    );
    final AiGenerationOperation paused = await service.run(
      operation: prepared,
      config: config,
      apiKey: 'test-key',
      onUpdate: (AiGenerationOperation op) {
        if (op.generatedCount >= 2 && op.status == AiGenerationStatus.running) {
          service.requestStop(op.id);
        }
      },
    );
    expect(paused.status, AiGenerationStatus.paused);
    expect(paused.generatedCount, 2);
    savedRows.addAll(await questions.getByBank(prepared.bankId!));
    expect(savedRows, hasLength(2));
    firstController!.add(utf8.encode(_sseBody(<Map<String, Object?>>[
      _sseEvent(
        '${jsonEncode(_mcq('late-ignored'))}]}',
        finishReason: 'STOP',
      ),
    ])));
    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(await questions.getByBank(prepared.bankId!), hasLength(2));

    final AiGenerationOperation resumed = await service.resume(
      operationId: paused.id,
      config: config,
      apiKey: 'test-key',
    );
    final List<Question> after = await questions.getByBank(prepared.bankId!);
    expect(resumed.status, AiGenerationStatus.completed);
    expect(resumed.generatedCount, 5);
    expect(after, hasLength(5));
    expect(after.map((Question q) => q.text).toSet(), hasLength(5));
    expect(calls, 2);
    await firstController!.close();
  });

  test('Fast 429 drops concurrency to one and honours Retry-After', () async {
    int active = 0;
    int calls = 0;
    int retryActive = 0;
    final List<Duration> delays = <Duration>[];
    final _StreamingClient client =
        _StreamingClient((http.BaseRequest req) async {
      final String prompt = _promptOf(req);
      final int size = _batchSizeOf(prompt);
      final int call = ++calls;
      active++;
      if (call == 1) {
        active--;
        return _errorResponse(
          429,
          _quotaBody('RESOURCE_EXHAUSTED', 'GenerateContentPerMinute'),
          headers: <String, String>{'retry-after': '7'},
        );
      }
      if (call >= 4) {
        retryActive = active;
        await Future<void>.delayed(const Duration(milliseconds: 15));
      }
      await Future<void>.delayed(const Duration(milliseconds: 25));
      active--;
      return _sseResponse(_sseForRows(_rowsForCount(size, 'quota$call')));
    });
    final AiGenerationService service = serviceWith(
      client,
      delayOverride: (Duration d) async => delays.add(d),
    );
    final AiGenerationOperation prepared = await service.prepare(
      request(count: 25, sourceText: _longSource(6)),
      config: config,
    );
    final AiGenerationOperation done = await service.run(
      operation: prepared,
      config: config,
      apiKey: 'test-key',
    );
    expect(done.status, AiGenerationStatus.completed);
    expect(done.generatedCount, 25);
    expect(delays, contains(const Duration(seconds: 7)));
    expect(retryActive, 1);
    expect(await questions.getByBank(prepared.bankId!), hasLength(25));
  });

  test('Fast daily quota stops without retrying and keeps saved questions',
      () async {
    int calls = 0;
    final _StreamingClient client =
        _StreamingClient((http.BaseRequest req) async {
      final int call = ++calls;
      if (call == 1) {
        final int size = _batchSizeOf(_promptOf(req));
        expect(size, 2);
        return _sseResponse(_sseForRows(_rowsForCount(1, 'kept')));
      }
      return _errorResponse(
        429,
        _quotaBody('RESOURCE_EXHAUSTED', 'GenerateContentPerDay'),
        headers: <String, String>{'retry-after': '60'},
      );
    });
    final AiGenerationService service = serviceWith(client);
    final AiGenerationOperation prepared = await service.prepare(
      request(count: 2, sourceText: 'Short single source text.'),
      config: config,
    );
    final AiGenerationOperation failed = await service.run(
      operation: prepared,
      config: config,
      apiKey: 'test-key',
    );
    expect(failed.status, AiGenerationStatus.failed);
    expect(failed.errorCode, 'dailyQuota');
    expect(failed.generatedCount, 1);
    expect(calls, 2);
    expect(await questions.getByBank(prepared.bankId!), hasLength(1));
  });

  test('Fast streaming falls back to the verified fallback model on server 503',
      () async {
    final List<String> paths = <String>[];
    int streamCalls = 0;
    final _StreamingClient client =
        _StreamingClient((http.BaseRequest req) async {
      final String path = req.url.path;
      paths.add(path);
      if (req.method == 'GET' && path.endsWith('/models')) {
        return http.StreamedResponse(
          Stream<List<int>>.value(utf8.encode(jsonEncode(<String, Object?>{
            'models': <Object?>[
              <String, Object?>{'name': 'models/gemini-3.6-flash'},
            ],
          }))),
          200,
          headers: <String, String>{
            'content-type': 'application/json; charset=utf-8',
          },
        );
      }
      streamCalls++;
      if (path.contains('gemini-3.8-flash')) {
        return _errorResponse(
          503,
          <String, Object?>{
            'error': <String, Object?>{'message': 'unavailable'},
          },
        );
      }
      final int size = _batchSizeOf(_promptOf(req));
      return _sseResponse(_sseForRows(_rowsForCount(size, 'fallback')));
    });
    final AiGenerationService service = serviceWith(client);
    final AiGenerationOperation prepared = await service.prepare(
      request(count: 2, sourceText: 'Short single source text.'),
      config: config,
    );
    final AiGenerationOperation done = await service.run(
      operation: prepared,
      config: config,
      apiKey: 'test-key',
    );
    expect(done.status, AiGenerationStatus.completed);
    expect(done.generatedCount, 2);
    expect(done.model, 'gemini-3.6-flash');
    expect(streamCalls, 2);
    expect(paths.any((String path) => path.endsWith('/models')), isTrue);
  });

  test('Fast stops when the source is exhausted and reports the shortfall',
      () async {
    int calls = 0;
    final _StreamingClient client =
        _StreamingClient((http.BaseRequest req) async {
      calls++;
      return _sseResponse(_sseForRows(const <Map<String, Object?>>[]));
    });
    final AiGenerationService service = serviceWith(client);
    final AiGenerationOperation prepared = await service.prepare(
      request(count: 50, sourceText: 'One small source with no support.'),
      config: config,
    );
    final AiGenerationOperation done = await service.run(
      operation: prepared,
      config: config,
      apiKey: 'test-key',
    );
    expect(done.status, AiGenerationStatus.completed);
    expect(done.generatedCount, 0);
    expect(done.errorDetail, contains('supported 0 of 50'));
    expect(calls, 1);
    expect(await questions.getByBank(prepared.bankId!), isEmpty);
  });

  test('Fast rejects multi-sentence explanations and tops up with a valid row',
      () async {
    int calls = 0;
    final _StreamingClient client =
        _StreamingClient((http.BaseRequest req) async {
      final int call = ++calls;
      if (call == 1) {
        return _sseResponse(_sseForRows(<Map<String, Object?>>[
          <String, Object?>{
            ..._mcq('long-explanation'),
            'explanation': 'First sentence. Second sentence.',
          },
        ]));
      }
      return _sseResponse(_sseForRows(_rowsForCount(1, 'valid')));
    });
    final AiGenerationService service = serviceWith(client);
    final AiGenerationOperation prepared = await service.prepare(
      request(count: 1, sourceText: 'One short source.'),
      config: config,
    );
    final AiGenerationOperation done = await service.run(
      operation: prepared,
      config: config,
      apiKey: 'test-key',
    );
    final List<Question> stored = await questions.getByBank(prepared.bankId!);
    expect(done.status, AiGenerationStatus.completed);
    expect(done.generatedCount, 1);
    expect(done.rejectedReasons['invalid'], 1);
    expect(calls, 2);
    expect(stored, hasLength(1));
    expect(stored.single.explanation, 'Explanation for valid-1.');
  });
  test('Fast term generation saves fewer available terms with a partial note',
      () async {
    int calls = 0;
    final _StreamingClient client =
        _StreamingClient((http.BaseRequest req) async {
      calls++;
      if (calls == 1) {
        return _sseResponse(_sseForRows(<Map<String, Object?>>[
          <String, Object?>{
            'question': 'ما المصطلح الإنجليزي للغشاء الخلوي؟',
            'source_language': 'ar',
            'target_language': 'en',
            'correct_answer': 'Cell Membrane',
            'accepted_answers': <String>['Cell Membrane'],
            'learning_objective': 'Extract cell membrane',
          },
        ]));
      }
      return _sseResponse(_sseForRows(const <Map<String, Object?>>[]));
    });
    final AiGenerationService service = serviceWith(client);
    final AiGenerationOperation prepared = await service.prepare(
      const AiGenerationRequest(
        materialId: null,
        materialTitle: 'Biology',
        questionType: AiQuestionType.translationWriting,
        questionCount: 3,
        difficulty: QuestionDifficulty.medium,
        outputLanguage: 'ar',
        lectureTitle: 'Cells',
        sourceKind: 'text',
        sourceText: 'تستخدم الخلية Cell Membrane في تنظيم الدخول.',
        sourceLanguage: 'ar',
        targetLanguage: 'en',
        pipelineMode: 'fast',
      ),
      config: config,
    );
    final AiGenerationOperation done = await service.run(
      operation: prepared,
      config: config,
      apiKey: 'test-key',
    );
    expect(done.status, AiGenerationStatus.completed);
    expect(done.errorCode, isEmpty);
    expect(done.generatedCount, 1);
    expect(done.errorDetail, contains('supported 1 of 3'));
    expect(calls, 2);
    expect(await questions.getByBank(prepared.bankId!), hasLength(1));
  });

  test(
      'Fast accepts True/False items with a concise multi-sentence explanation',
      () async {
    int calls = 0;
    final _StreamingClient client =
        _StreamingClient((http.BaseRequest req) async {
      calls++;
      return _sseResponse(_sseForRows(<Map<String, Object?>>[
        <String, Object?>{
          'question': 'Plants have no cell wall.',
          'correct_answer': 'False',
          'explanation': 'The statement is false. Plants have cell walls.',
          'learning_objective': 'Plant cell structure',
        },
      ]));
    });
    final AiGenerationService service = serviceWith(client);
    final AiGenerationOperation prepared = await service.prepare(
      const AiGenerationRequest(
        materialId: null,
        materialTitle: 'Biology',
        questionType: AiQuestionType.trueFalse,
        questionCount: 1,
        difficulty: QuestionDifficulty.medium,
        outputLanguage: 'en',
        lectureTitle: 'Plant cells',
        sourceKind: 'text',
        sourceText: 'Plants have cell walls and no statement should deny it.',
        pipelineMode: 'fast',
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
    expect(done.rejectedReasons['invalid'], isNull);
    expect(calls, 1);
    expect(await questions.getByBank(prepared.bankId!), hasLength(1));
  });

  test('Fast ignores malformed trailing stream data after valid saved rows',
      () async {
    int calls = 0;
    final _StreamingClient client =
        _StreamingClient((http.BaseRequest req) async {
      calls++;
      final String malformed = _sseBody(<Map<String, Object?>>[
        _sseEvent(
          '{"questions":[${jsonEncode(_mcq('valid-before-error'))}, broken]}',
          finishReason: 'STOP',
        ),
      ]);
      return _sseResponse(malformed);
    });
    final AiGenerationService service = serviceWith(client);
    final AiGenerationOperation prepared = await service.prepare(
      request(count: 1, sourceText: 'One short source.'),
      config: config,
    );
    final AiGenerationOperation done = await service.run(
      operation: prepared,
      config: config,
      apiKey: 'test-key',
    );
    expect(done.status, AiGenerationStatus.completed);
    expect(done.generatedCount, 1);
    expect(calls, 1);
    expect(await questions.getByBank(prepared.bankId!), hasLength(1));
  });
}

String _promptOfCache(Map<String, Object?> body) {
  final List<Object?> contents = body['contents']! as List<Object?>;
  final Map<String, Object?> content =
      (contents.first! as Map).cast<String, Object?>();
  final List<Object?> parts = content['parts']! as List<Object?>;
  for (final Object? part in parts) {
    if (part is Map && part['text'] is String) return part['text']! as String;
  }
  return '';
}
