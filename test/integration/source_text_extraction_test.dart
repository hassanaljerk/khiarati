import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:khiarati/data/database/app_database.dart';
import 'package:khiarati/data/repositories/bank_repository.dart';
import 'package:khiarati/data/services/ai_service.dart';
import 'package:khiarati/data/services/source_text_extraction_service.dart';
import 'package:khiarati/data/services/source_text_store.dart';
import 'package:khiarati/domain/entities/ai_config.dart';
import 'package:khiarati/domain/entities/material.dart';
import 'package:khiarati/domain/services/source_text_document.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const AiConfig _config = AiConfig.gemini();

http.Response _gemini(
  String text, {
  String finishReason = 'STOP',
}) =>
    http.Response(
      jsonEncode(<String, Object?>{
        'candidates': <Object?>[
          <String, Object?>{
            'content': <String, Object?>{
              'parts': <Object?>[
                <String, Object?>{'text': text},
              ],
            },
            'finishReason': finishReason,
          },
        ],
      }),
      200,
      headers: <String, String>{
        'content-type': 'application/json; charset=utf-8',
      },
    );

List<int> _rangeOf(http.Request request) {
  final Map<String, Object?> body =
      (jsonDecode(utf8.decode(request.bodyBytes)) as Map)
          .cast<String, Object?>();
  final List<Object?> contents = body['contents']! as List<Object?>;
  final Map<String, Object?> content =
      (contents.first! as Map).cast<String, Object?>();
  final List<Object?> parts = content['parts']! as List<Object?>;
  String prompt = '';
  for (final Object? part in parts) {
    if (part is Map && part['text'] is String) {
      prompt = part['text']! as String;
    }
  }
  final RegExpMatch? match =
      RegExp(r'pages (\d+) through (\d+)').firstMatch(prompt);
  expect(match, isNotNull, reason: 'prompt must contain the page range');
  return <int>[int.parse(match!.group(1)!), int.parse(match.group(2)!)];
}

String _rangeJson(int start, int end, int total) => jsonEncode(
      <String, Object?>{
        'totalPages': total,
        'pages': <Object?>[
          for (int page = start; page <= end; page++)
            <String, Object?>{
              'page': page,
              'text': 'Text for page $page',
            },
        ],
      },
    );

void main() {
  sqfliteFfiInit();

  late Directory dir;
  late AppDatabase database;
  late BankRepository banks;
  late SubjectSource source;
  late Uint8List pdfBytes;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('khiarati_source_text');
    database = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: p.join(dir.path, 'source.db'),
    );
    banks = BankRepository(database);
    final int materialId = await banks.createMaterial(
      const StudyMaterial(title: 'Biology'),
    );
    pdfBytes = Uint8List.fromList(utf8.encode('%PDF-1.4 biology sample'));
    final int sourceId = await banks.addSource(
      SubjectSource(
        materialId: materialId,
        title: 'biology.pdf',
        kind: 'pdf',
        fileName: 'biology.pdf',
        filePath: p.join(dir.path, 'biology.pdf'),
      ),
    );
    source = (await banks.sourceById(sourceId))!;
  });

  tearDown(() async {
    await database.close();
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  SourceTextExtractionService serviceWith(http.Client client) {
    return SourceTextExtractionService(
      ai: AiService(
        client: client,
        retryDelay: Duration.zero,
        maxAttempts: 1,
      ),
      store: SourceTextStore(directory: p.join(dir.path, 'text_store')),
      banks: banks,
    );
  }

  test(
      'extracts in 10-page ranges, splits truncated ranges and saves ready '
      'fingerprint-bound text', () async {
    final List<String> ranges = <String>[];
    bool truncatedOnce = false;
    final SourceTextExtractionService service =
        serviceWith(MockClient((http.Request request) async {
      final List<int> range = _rangeOf(request);
      ranges.add('${range[0]}-${range[1]}');
      if (!truncatedOnce && range[0] == 1 && range[1] == 10) {
        truncatedOnce = true;
        return _gemini('{"totalPages":12,"pages":[',
            finishReason: 'MAX_TOKENS');
      }
      return _gemini(_rangeJson(range[0], range[1], 12));
    }));

    final SourceTextDocument? document = await service.ensureExtracted(
      source: source,
      pdfBytes: pdfBytes,
      config: _config,
      apiKey: 'key',
    );
    expect(document, isNotNull);
    expect(document!.totalPages, 12);
    expect(document.pages.first, 'Text for page 1');
    expect(document.pages.last, 'Text for page 12');
    expect(ranges, <String>['1-10', '1-5', '6-10', '11-12']);
    expect(
      service.progressFor(source.materialId, pdfBytes)?.isComplete,
      isTrue,
    );

    final SubjectSource stored = (await banks.sourceById(source.id!))!;
    expect(stored.isPdf, isTrue);
    expect(stored.filePath, source.filePath);
    final SourceTextDocument? ready = service.readyDocument(
      stored,
      pdfBytes,
    );
    expect(ready, isNotNull);
    expect(ready!.totalPages, 12);
    expect(ready.renderedText, contains('[Page 12]'));
    expect(stored.text.contains('\u000c'), isFalse);
    expect(
      service.readyDocument(
        stored,
        Uint8List.fromList(utf8.encode('%PDF-1.4 replaced')),
      ),
      isNull,
    );
  });

  test(
      'resumes partial ranges after failure without repeating completed '
      'pages', () async {
    final List<String> firstRanges = <String>[];
    final SourceTextExtractionService first =
        serviceWith(MockClient((http.Request request) async {
      final List<int> range = _rangeOf(request);
      firstRanges.add('${range[0]}-${range[1]}');
      if (range[0] == 1) {
        return _gemini(_rangeJson(1, 10, 12));
      }
      return http.Response('{"error":{"message":"server down"}}', 503);
    }));
    await expectLater(
      first.ensureExtracted(
        source: source,
        pdfBytes: pdfBytes,
        config: _config,
        apiKey: 'key',
      ),
      throwsA(isA<SourceTextExtractionException>()),
    );
    expect(firstRanges, <String>['1-10', '11-12']);
    final SubjectSource partial = (await banks.sourceById(source.id!))!;
    expect(partial.text, isEmpty);

    final List<String> resumedRanges = <String>[];
    final SourceTextExtractionService resumed =
        serviceWith(MockClient((http.Request request) async {
      final List<int> range = _rangeOf(request);
      resumedRanges.add('${range[0]}-${range[1]}');
      return _gemini(_rangeJson(range[0], range[1], 12));
    }));
    final SourceTextDocument? document = await resumed.ensureExtracted(
      source: partial,
      pdfBytes: pdfBytes,
      config: _config,
      apiKey: 'key',
    );
    expect(document, isNotNull);
    expect(document!.totalPages, 12);
    expect(resumedRanges, <String>['11-12']);
    final SubjectSource stored = (await banks.sourceById(source.id!))!;
    final SourceTextDocument? ready = resumed.readyDocument(stored, pdfBytes);
    expect(ready, isNotNull);
    expect(ready!.pages[9], 'Text for page 10');
    expect(ready.pages[11], 'Text for page 12');
  });

  test('concurrent calls share one background extraction', () async {
    final Completer<http.Response> gate = Completer<http.Response>();
    int calls = 0;
    final SourceTextExtractionService service =
        serviceWith(MockClient((http.Request request) async {
      calls++;
      return gate.future;
    }));
    final Future<SourceTextDocument?> a = service.ensureExtracted(
      source: source,
      pdfBytes: pdfBytes,
      config: _config,
      apiKey: 'key',
    );
    final Future<SourceTextDocument?> b = service.ensureExtracted(
      source: source,
      pdfBytes: pdfBytes,
      config: _config,
      apiKey: 'key',
    );
    expect(identical(a, b), isTrue);
    gate.complete(_gemini(_rangeJson(1, 1, 1)));
    final List<SourceTextDocument?> documents = await Future.wait(
      <Future<SourceTextDocument?>>[a, b],
    );
    expect(calls, 1);
    expect(documents[0]!.totalPages, 1);
    expect(documents[1]!.totalPages, 1);
  });

  test('invalid single-page response fails honestly without saving text',
      () async {
    int calls = 0;
    final SourceTextExtractionService service =
        serviceWith(MockClient((http.Request request) async {
      calls++;
      return _gemini('not json');
    }));
    await expectLater(
      service.ensureExtracted(
        source: source,
        pdfBytes: pdfBytes,
        config: _config,
        apiKey: 'key',
      ),
      throwsA(isA<SourceTextExtractionException>()),
    );
    expect(calls, 1);
    expect(
      service.progressFor(source.materialId, pdfBytes)?.state,
      SourceTextExtractionState.failed,
    );
    final SubjectSource stored = (await banks.sourceById(source.id!))!;
    expect(stored.text, isEmpty);
  });
}
