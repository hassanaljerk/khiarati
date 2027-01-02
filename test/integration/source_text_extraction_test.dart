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
import 'package:khiarati/data/services/source_revision_tracker.dart';
import 'package:khiarati/data/services/source_text_store.dart';
import 'package:khiarati/domain/entities/ai_config.dart';
import 'package:khiarati/domain/entities/material.dart';
import 'package:khiarati/domain/services/content_fingerprint.dart';
import 'package:khiarati/domain/services/source_text_document.dart';
import 'package:khiarati/domain/services/source_text_prompt.dart';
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

  SourceTextExtractionService serviceWith(
    http.Client client, {
    Future<void> Function()? beforeFinalizeWrite,
    Future<void> Function()? afterFinalizeUpdate,
    Future<void> Function()? afterInMemoryFingerprint,
    Future<void> Function()? afterSourceStillCurrent,
    SourceTextStore? store,
  }) {
    return SourceTextExtractionService(
      ai: AiService(
        client: client,
        retryDelay: Duration.zero,
        maxAttempts: 1,
      ),
      store:
          store ?? SourceTextStore(directory: p.join(dir.path, 'text_store')),
      banks: banks,
      beforeFinalizeWrite: beforeFinalizeWrite,
      afterFinalizeUpdate: afterFinalizeUpdate,
      afterInMemoryFingerprint: afterInMemoryFingerprint,
      afterSourceStillCurrent: afterSourceStillCurrent,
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

  test('SHA-256 fingerprint is deterministic and rejects legacy stale text',
      () async {
    final Uint8List first =
        Uint8List.fromList(utf8.encode('%PDF-1.4 content same length A'));
    final Uint8List second =
        Uint8List.fromList(utf8.encode('%PDF-1.4 content same length B'));
    expect(first.length, second.length);
    expect(
      SourceTextExtractionService.fingerprintFor(first),
      ContentFingerprint.forPdfBytes(first),
    );
    expect(
      SourceTextExtractionService.fingerprintFor(first),
      isNot(SourceTextExtractionService.fingerprintFor(second)),
    );
    expect(
      ContentFingerprint.sha256Hex(first),
      hasLength(64),
    );
    final File firstFile = File(p.join(dir.path, 'compare-first.pdf'));
    await firstFile.writeAsBytes(first, flush: true);
    expect(
      await SourceTextExtractionService.hasIdenticalContent(
        firstFile.path,
        Uint8List.fromList(first),
      ),
      isTrue,
    );
    expect(
      await SourceTextExtractionService.hasIdenticalContent(
        firstFile.path,
        Uint8List.fromList(second),
      ),
      isFalse,
    );

    // Precomputed historical FNV-1a fingerprint of the fixed bytes above;
    // production code computes only the shared SHA-256 fingerprint.
    final String legacy = SourceTextDocument.encode(
      fingerprint: 'pdf:30:b8cf6a0e',
      pages: const <String>['Legacy stale extracted page.'],
    );
    await banks.updateSource(source.copyWith(text: legacy));
    final SubjectSource legacySource = (await banks.sourceById(source.id!))!;
    final SourceTextExtractionService service =
        serviceWith(MockClient((http.Request request) async {
      return _gemini(_rangeJson(1, 1, 1));
    }));
    expect(service.readyDocument(legacySource, first), isNull);
    final SourceTextDocument? refreshed = await service.ensureExtracted(
      source: legacySource,
      pdfBytes: first,
      config: _config,
      apiKey: 'key',
    );
    expect(refreshed, isNotNull);
    expect(refreshed!.pages.single, 'Text for page 1');
    final SubjectSource stored = (await banks.sourceById(source.id!))!;
    expect(
      stored.text,
      contains(ContentFingerprint.forPdfBytes(first)),
    );
    expect(service.readyDocument(stored, first), isNotNull);
    expect(service.readyDocument(stored, second), isNull);
  });

  test('missing pages in valid JSON split the range and recover in order',
      () async {
    final List<String> ranges = <String>[];
    final SourceTextExtractionService service =
        serviceWith(MockClient((http.Request request) async {
      final List<int> range = _rangeOf(request);
      ranges.add('${range[0]}-${range[1]}');
      final int width = range[1] - range[0] + 1;
      if (width > 2) {
        final int lastPage = range[1] > 4 ? 4 : range[1];
        return _gemini(jsonEncode(<String, Object?>{
          'totalPages': 4,
          'pages': <Object?>[
            for (int page = range[0]; page < lastPage; page++)
              <String, Object?>{
                'page': page,
                'text': 'Text for page $page',
              },
          ],
        }));
      }
      return _gemini(_rangeJson(range[0], range[1], 4));
    }));
    final SourceTextDocument? document = await service.ensureExtracted(
      source: source,
      pdfBytes: pdfBytes,
      config: _config,
      apiKey: 'key',
    );
    expect(document, isNotNull);
    expect(document!.totalPages, 4);
    expect(document.pages, <String>[
      'Text for page 1',
      'Text for page 2',
      'Text for page 3',
      'Text for page 4',
    ]);
    expect(ranges, <String>['1-10', '1-5', '1-2', '3-4']);
    expect(
      service.progressFor(source.materialId, pdfBytes)?.isComplete,
      isTrue,
    );
  });

  test('duplicate pages in valid JSON split safely and never mark incomplete',
      () async {
    final List<String> ranges = <String>[];
    final SourceTextExtractionService service =
        serviceWith(MockClient((http.Request request) async {
      final List<int> range = _rangeOf(request);
      ranges.add('${range[0]}-${range[1]}');
      final int width = range[1] - range[0] + 1;
      if (width > 1) {
        return _gemini(jsonEncode(<String, Object?>{
          'totalPages': 4,
          'pages': <Object?>[
            <String, Object?>{
              'page': range[0],
              'text': 'Text for page ${range[0]}',
            },
            <String, Object?>{
              'page': range[0],
              'text': 'Duplicate page ${range[0]}',
            },
          ],
        }));
      }
      return _gemini(_rangeJson(range[0], range[1], 4));
    }));
    final SourceTextDocument? document = await service.ensureExtracted(
      source: source,
      pdfBytes: pdfBytes,
      config: _config,
      apiKey: 'key',
    );
    expect(document, isNotNull);
    expect(document!.totalPages, 4);
    expect(document.pages, <String>[
      'Text for page 1',
      'Text for page 2',
      'Text for page 3',
      'Text for page 4',
    ]);
    expect(ranges, <String>['1-10', '1-5', '1-2', '1-1', '2-2', '3-3', '4-4']);
    expect(
      service.progressFor(source.materialId, pdfBytes)?.isComplete,
      isTrue,
    );
  });

  test('incomplete single-page coverage fails clearly without infinite retry',
      () async {
    int calls = 0;
    final SourceTextExtractionService service =
        serviceWith(MockClient((http.Request request) async {
      calls++;
      return _gemini(jsonEncode(<String, Object?>{
        'totalPages': 1,
        'pages': <Object?>[],
      }));
    }));
    await expectLater(
      service.ensureExtracted(
        source: source,
        pdfBytes: pdfBytes,
        config: _config,
        apiKey: 'key',
      ),
      throwsA(isA<SourceTextExtractionException>().having(
        (SourceTextExtractionException e) => e.code,
        'code',
        'sourceTextIncomplete',
      )),
    );
    expect(calls, 4);
    expect(
      service.progressFor(source.materialId, pdfBytes)?.state,
      SourceTextExtractionState.failed,
    );
    expect(
      service.progressFor(source.materialId, pdfBytes)?.errorCode,
      'sourceTextIncomplete',
    );
    final SubjectSource stored = (await banks.sourceById(source.id!))!;
    expect(stored.text, isEmpty);
  });

  test('malformed page entries split ranges and recover malformed coverage',
      () async {
    final List<String> ranges = <String>[];
    final SourceTextExtractionService service =
        serviceWith(MockClient((http.Request request) async {
      final List<int> range = _rangeOf(request);
      ranges.add('${range[0]}-${range[1]}');
      final int width = range[1] - range[0] + 1;
      if (width > 1) {
        // Both expected pages are present, so only the non-object page entry
        // makes this response incomplete/retryable.
        return _gemini(jsonEncode(<String, Object?>{
          'totalPages': 2,
          'pages': <Object?>[
            <String, Object?>{'page': 1, 'text': 'Recovered page 1'},
            <String, Object?>{'page': 2, 'text': 'Recovered page 2'},
            'malformed-page-entry',
          ],
        }));
      }
      return _gemini(jsonEncode(<String, Object?>{
        'totalPages': 2,
        'pages': <Object?>[
          <String, Object?>{
            'page': range[0],
            'text': 'Recovered page ${range[0]}',
          },
        ],
      }));
    }));
    final SourceTextDocument? document = await service.ensureExtracted(
      source: source,
      pdfBytes: pdfBytes,
      config: _config,
      apiKey: 'key',
    );
    expect(document, isNotNull);
    expect(document!.totalPages, 2);
    expect(document.pages, <String>[
      'Recovered page 1',
      'Recovered page 2',
    ]);
    expect(ranges, <String>['1-10', '1-5', '1-2', '1-1', '2-2']);
    expect(
      service.progressFor(source.materialId, pdfBytes)?.isComplete,
      isTrue,
    );
  });

  test('overlapping cached page identity is preserved by splitting the range',
      () async {
    final SourceTextStore store =
        SourceTextStore(directory: p.join(dir.path, 'text_store'));
    await store.save(
      ownerId: source.materialId,
      fingerprint: SourceTextExtractionService.fingerprintFor(pdfBytes),
      promptVersion: SourceTextPrompt.version,
      totalPages: 4,
      pages: const <int, String>{
        1: 'Cached page 1',
        3: 'Original cached page 3',
      },
      complete: false,
    );
    final List<String> ranges = <String>[];
    final SourceTextExtractionService service =
        serviceWith(MockClient((http.Request request) async {
      final List<int> range = _rangeOf(request);
      ranges.add('${range[0]}-${range[1]}');
      final int width = range[1] - range[0] + 1;
      if (width > 1) {
        return _gemini(jsonEncode(<String, Object?>{
          'totalPages': 4,
          'pages': <Object?>[
            for (int page = range[0]; page <= range[1]; page++)
              <String, Object?>{
                'page': page,
                'text': page == 3
                    ? 'Wrong overwritten page 3'
                    : 'Recovered page $page',
              },
          ],
        }));
      }
      return _gemini(jsonEncode(<String, Object?>{
        'totalPages': 4,
        'pages': <Object?>[
          <String, Object?>{
            'page': range[0],
            'text': 'Recovered page ${range[0]}',
          },
        ],
      }));
    }));
    final SourceTextDocument? document = await service.ensureExtracted(
      source: source,
      pdfBytes: pdfBytes,
      config: _config,
      apiKey: 'key',
    );
    expect(document, isNotNull);
    expect(document!.pages, <String>[
      'Cached page 1',
      'Recovered page 2',
      'Original cached page 3',
      'Recovered page 4',
    ]);
    expect(ranges, <String>['2-4', '2-2', '4-4']);
    expect(
      service.progressFor(source.materialId, pdfBytes)?.isComplete,
      isTrue,
    );
  });

  test('stale extraction does not overwrite a PDF replaced while in flight',
      () async {
    final Completer<http.Response> gate = Completer<http.Response>();
    final SourceTextExtractionService service =
        serviceWith(MockClient((http.Request request) async => gate.future));
    final Future<SourceTextDocument?> oldExtraction = service.ensureExtracted(
      source: source,
      pdfBytes: pdfBytes,
      config: _config,
      apiKey: 'key',
    );
    final String replacementPath = p.join(dir.path, 'replacement.pdf');
    await banks.updateSource(
      source.copyWith(
        text: '',
        fileName: 'replacement.pdf',
        filePath: replacementPath,
      ),
    );
    gate.complete(_gemini(_rangeJson(1, 1, 1)));
    await expectLater(
      oldExtraction,
      throwsA(isA<SourceTextExtractionException>().having(
        (SourceTextExtractionException e) => e.code,
        'code',
        'cancelled',
      )),
    );
    final SubjectSource stored = (await banks.sourceById(source.id!))!;
    expect(stored.fileName, 'replacement.pdf');
    expect(stored.filePath, replacementPath);
    expect(stored.text, isEmpty);
    expect(service.readyDocument(stored, pdfBytes), isNull);
  });

  test('identical PDF content under a different filename reuses ready cache',
      () async {
    final Uint8List content =
        Uint8List.fromList(utf8.encode('%PDF-1.4 identical cache content'));
    final String encoded = SourceTextDocument.encode(
      fingerprint: SourceTextExtractionService.fingerprintFor(content),
      pages: const <String>['Cached extraction page.'],
    );
    final SubjectSource renamed = source.copyWith(
      title: 'Renamed PDF',
      text: encoded,
      fileName: 'completely-different-name.pdf',
      filePath: p.join(dir.path, 'different-location.pdf'),
    );
    await banks.updateSource(renamed);
    final SubjectSource stored = (await banks.sourceById(source.id!))!;
    int calls = 0;
    final SourceTextExtractionService service =
        serviceWith(MockClient((http.Request request) async {
      calls++;
      return _gemini(_rangeJson(1, 1, 1));
    }));
    final File contentFile = File(p.join(dir.path, 'identical-content.pdf'));
    await contentFile.writeAsBytes(content, flush: true);
    expect(
      await SourceTextExtractionService.hasIdenticalContent(
        contentFile.path,
        Uint8List.fromList(content),
      ),
      isTrue,
    );
    expect(service.readyDocument(stored, content), isNotNull);
    final SourceTextDocument? document = await service.ensureExtracted(
      source: stored,
      pdfBytes: content,
      config: _config,
      apiKey: 'key',
    );
    expect(document, isNotNull);
    expect(document!.pages.single, 'Cached extraction page.');
    expect(calls, 0);
  });

  test(
      'finalize race hook proves conditional update is stale after PDF '
      'replacement', () async {
    await File(source.filePath).writeAsBytes(pdfBytes, flush: true);
    final Uint8List replacementBytes =
        Uint8List.fromList(utf8.encode('%PDF-1.4 different replacement'));
    final String replacementPath =
        p.join(dir.path, 'material_replacement_timestamp.pdf');
    await File(replacementPath).writeAsBytes(replacementBytes, flush: true);
    final DateTime replacementTime = DateTime(2027, 1, 2, 3, 4, 5, 678);
    final SourceTextStore store =
        SourceTextStore(directory: p.join(dir.path, 'text_store'));
    bool hookCalled = false;
    late DateTime materialUpdatedAfterReplacement;
    final SourceTextExtractionService service = serviceWith(
      MockClient((http.Request request) async {
        return _gemini(_rangeJson(1, 1, 1));
      }),
      store: store,
      beforeFinalizeWrite: () async {
        hookCalled = true;
        final SubjectSource replacement = source.copyWith(
          text: 'replacement row text must remain unchanged',
          fileName: 'material_replacement_timestamp.pdf',
          filePath: replacementPath,
        );
        await banks.updateSource(replacement, now: replacementTime);
        materialUpdatedAfterReplacement =
            (await banks.materialById(source.materialId))!.updatedAt!;
      },
    );

    await expectLater(
      service.ensureExtracted(
        source: source,
        pdfBytes: pdfBytes,
        config: _config,
        apiKey: 'key',
      ),
      throwsA(isA<SourceTextExtractionException>().having(
        (SourceTextExtractionException e) => e.code,
        'code',
        'cancelled',
      )),
    );
    expect(hookCalled, isTrue);
    final SubjectSource stored = (await banks.sourceById(source.id!))!;
    expect(stored.filePath, replacementPath);
    expect(stored.filePath, isNot(source.filePath));
    expect(stored.fileName, 'material_replacement_timestamp.pdf');
    expect(stored.text, 'replacement row text must remain unchanged');
    expect(
      stored.updatedAt!.millisecondsSinceEpoch,
      replacementTime.millisecondsSinceEpoch,
    );
    final StudyMaterial material =
        (await banks.materialById(source.materialId))!;
    expect(
      material.updatedAt!.millisecondsSinceEpoch,
      materialUpdatedAfterReplacement.millisecondsSinceEpoch,
    );
    final SourceTextCacheEntry? cached = await store.load(
      ownerId: source.materialId,
      fingerprint: SourceTextExtractionService.fingerprintFor(pdfBytes),
      promptVersion: SourceTextPrompt.version,
    );
    expect(cached, isNull);
    expect(
      service.progressFor(source.materialId, pdfBytes)?.isComplete ?? false,
      isFalse,
    );
  });

  test(
      'conditional source text update writes only on original path and touches '
      'material only when changed', () async {
    final DateTime initialTime = DateTime(2027, 1, 2, 4, 5, 6, 700);
    await banks.updateSource(source, now: initialTime);
    final SubjectSource before = (await banks.sourceById(source.id!))!;
    final StudyMaterial materialBefore =
        (await banks.materialById(source.materialId))!;
    final int stale = await banks.updateSourceTextIfPath(
      id: source.id!,
      expectedFilePath: '${source.filePath}.different-path',
      text: 'stale text should not be written',
      now: DateTime(2027, 2, 1),
    );
    expect(stale, 0);
    final SubjectSource afterStale = (await banks.sourceById(source.id!))!;
    expect(afterStale.text, before.text);
    expect(
      afterStale.updatedAt!.millisecondsSinceEpoch,
      before.updatedAt!.millisecondsSinceEpoch,
    );
    final StudyMaterial materialAfterStale =
        (await banks.materialById(source.materialId))!;
    expect(
      materialAfterStale.updatedAt!.millisecondsSinceEpoch,
      materialBefore.updatedAt!.millisecondsSinceEpoch,
    );

    final int updated = await banks.updateSourceTextIfPath(
      id: source.id!,
      expectedFilePath: source.filePath,
      text: 'new valid extracted text',
      now: DateTime(2027, 3, 1),
    );
    expect(updated, 1);
    final SubjectSource afterUpdate = (await banks.sourceById(source.id!))!;
    expect(afterUpdate.text, 'new valid extracted text');
    expect(afterUpdate.title, before.title);
    expect(afterUpdate.fileName, before.fileName);
    expect(afterUpdate.filePath, before.filePath);
    expect(afterUpdate.kind, before.kind);
    expect(
      afterUpdate.updatedAt!.millisecondsSinceEpoch,
      DateTime(2027, 3, 1).millisecondsSinceEpoch,
    );
    final StudyMaterial materialAfterUpdate =
        (await banks.materialById(source.materialId))!;
    expect(
      materialAfterUpdate.updatedAt!.millisecondsSinceEpoch,
      DateTime(2027, 3, 1).millisecondsSinceEpoch,
    );
  });

  test(
      'replacement immediately after conditional update cannot save complete '
      'cache or emit Ready', () async {
    await File(source.filePath).writeAsBytes(pdfBytes, flush: true);
    final Uint8List replacementBytes =
        Uint8List.fromList(utf8.encode('%PDF-1.4 replacement after update'));
    final String replacementPath =
        p.join(dir.path, 'material_after_update_timestamp.pdf');
    await File(replacementPath).writeAsBytes(replacementBytes, flush: true);
    final DateTime replacementTime = DateTime(2027, 1, 3, 4, 5, 6, 789);
    final SourceTextStore store =
        SourceTextStore(directory: p.join(dir.path, 'text_store'));
    bool hookCalled = false;
    late DateTime materialUpdatedAfterReplacement;
    final SourceTextExtractionService service = serviceWith(
      MockClient((http.Request request) async {
        return _gemini(_rangeJson(1, 1, 1));
      }),
      store: store,
      afterFinalizeUpdate: () async {
        hookCalled = true;
        final SubjectSource replacement = source.copyWith(
          text: 'replacement after update text must remain',
          fileName: 'material_after_update_timestamp.pdf',
          filePath: replacementPath,
        );
        await banks.updateSource(replacement, now: replacementTime);
        materialUpdatedAfterReplacement =
            (await banks.materialById(source.materialId))!.updatedAt!;
      },
    );
    await expectLater(
      service.ensureExtracted(
        source: source,
        pdfBytes: pdfBytes,
        config: _config,
        apiKey: 'key',
      ),
      throwsA(isA<SourceTextExtractionException>().having(
        (SourceTextExtractionException e) => e.code,
        'code',
        'cancelled',
      )),
    );
    expect(hookCalled, isTrue);
    final SubjectSource stored = (await banks.sourceById(source.id!))!;
    expect(stored.filePath, replacementPath);
    expect(stored.fileName, 'material_after_update_timestamp.pdf');
    expect(stored.text, 'replacement after update text must remain');
    expect(
      stored.updatedAt!.millisecondsSinceEpoch,
      replacementTime.millisecondsSinceEpoch,
    );
    final StudyMaterial material =
        (await banks.materialById(source.materialId))!;
    expect(
      material.updatedAt!.millisecondsSinceEpoch,
      materialUpdatedAfterReplacement.millisecondsSinceEpoch,
    );
    final SourceTextCacheEntry? cached = await store.load(
      ownerId: source.materialId,
      fingerprint: SourceTextExtractionService.fingerprintFor(pdfBytes),
      promptVersion: SourceTextPrompt.version,
    );
    expect(cached?.complete ?? false, isFalse);
    expect(
      service.progressFor(source.materialId, pdfBytes)?.isComplete ?? false,
      isFalse,
    );
  });

  test('ensureExtracted yields to event-loop work during in-memory hashing',
      () async {
    final Uint8List bigBytes = Uint8List(256 * 1024);
    for (int i = 0; i < bigBytes.length; i++) {
      bigBytes[i] = i & 0xff;
    }
    bool timerRan = false;
    bool timerRanWhenAiCalled = false;
    final SourceTextExtractionService service =
        serviceWith(MockClient((http.Request request) async {
      timerRanWhenAiCalled = timerRan;
      return _gemini(_rangeJson(1, 1, 1));
    }));
    final Future<SourceTextDocument?> future = service.ensureExtracted(
      source: source,
      pdfBytes: bigBytes,
      config: _config,
      apiKey: 'key',
    );
    Timer.run(() => timerRan = true);
    final SourceTextDocument? document = await future;
    expect(document, isNotNull);
    expect(timerRan, isTrue);
    expect(timerRanWhenAiCalled, isTrue);
  });

  test('cancellation after async in-memory hashing prevents extraction start',
      () async {
    bool cancelled = false;
    int calls = 0;
    final Uint8List bigBytes = Uint8List(256 * 1024);
    final SourceTextExtractionService service = serviceWith(
      MockClient((http.Request request) async {
        calls++;
        return _gemini(_rangeJson(1, 1, 1));
      }),
      afterInMemoryFingerprint: () async {
        cancelled = true;
      },
    );
    await expectLater(
      service.ensureExtracted(
        source: source,
        pdfBytes: bigBytes,
        config: _config,
        apiKey: 'key',
        isCancelled: () => cancelled,
      ),
      throwsA(isA<SourceTextExtractionException>().having(
        (SourceTextExtractionException e) => e.code,
        'code',
        'cancelled',
      )),
    );
    expect(calls, 0);
  });

  test('source replacement during async in-memory hashing is treated stale',
      () async {
    final Uint8List bigBytes = Uint8List(256 * 1024);
    int calls = 0;
    final String replacementPath =
        p.join(dir.path, 'replaced_during_hash_timestamp.pdf');
    final SourceTextExtractionService service = serviceWith(
      MockClient((http.Request request) async {
        calls++;
        return _gemini(_rangeJson(1, 1, 1));
      }),
      afterInMemoryFingerprint: () async {
        await banks.updateSource(
          source.copyWith(
            text: 'replacement during hash text',
            fileName: 'replaced_during_hash_timestamp.pdf',
            filePath: replacementPath,
          ),
          now: DateTime(2027, 1, 4),
        );
      },
    );
    await expectLater(
      service.ensureExtracted(
        source: source,
        pdfBytes: bigBytes,
        config: _config,
        apiKey: 'key',
      ),
      throwsA(isA<SourceTextExtractionException>().having(
        (SourceTextExtractionException e) => e.code,
        'code',
        'cancelled',
      )),
    );
    expect(calls, 0);
    final SubjectSource stored = (await banks.sourceById(source.id!))!;
    expect(stored.filePath, replacementPath);
    expect(stored.text, 'replacement during hash text');
  });

  test('repository source additions and replacements advance revision tracker',
      () async {
    final int originalRevision = SourceRevisionTracker.revisionOf(source.id!);
    await banks.updateSource(
      source.copyWith(
          fileName: 'renamed-identity.pdf', filePath: '${source.filePath}.new'),
    );
    expect(SourceRevisionTracker.revisionOf(source.id!),
        greaterThan(originalRevision));
    final int addedId = await banks.addSource(
      SubjectSource(
        materialId: source.materialId,
        title: 'Another PDF',
        kind: 'pdf',
        fileName: 'another.pdf',
        filePath: p.join(dir.path, 'another.pdf'),
      ),
    );
    expect(SourceRevisionTracker.revisionOf(addedId), greaterThan(0));
  });

  test(
      'source replacement after _sourceStillCurrent is rejected before Ready '
      'emission for ready cached text', () async {
    final Uint8List bytes =
        Uint8List.fromList(utf8.encode('%PDF-1.4 ready cached content'));
    final String encodedReady = SourceTextDocument.encode(
      fingerprint: SourceTextExtractionService.fingerprintFor(bytes),
      pages: const <String>['Cached ready preview text'],
    );
    final String originalPath = p.join(dir.path, 'ready_original.pdf');
    await File(originalPath).writeAsBytes(bytes, flush: true);
    await banks.updateSource(
      source.copyWith(
        text: encodedReady,
        fileName: 'ready_original.pdf',
        filePath: originalPath,
      ),
    );
    final SubjectSource readySource = (await banks.sourceById(source.id!))!;
    final String replacementPath =
        p.join(dir.path, 'replacement_after_source_current.pdf');
    bool hookCalled = false;
    int aiCalls = 0;
    final SourceTextExtractionService service = serviceWith(
      MockClient((http.Request request) async {
        aiCalls++;
        return _gemini(_rangeJson(1, 1, 1));
      }),
      afterSourceStillCurrent: () async {
        hookCalled = true;
        await banks.updateSource(
          readySource.copyWith(
            text: 'replacement after source-current text must stay',
            fileName: 'replacement_after_source_current.pdf',
            filePath: replacementPath,
          ),
          now: DateTime(2027, 1, 5),
        );
      },
    );
    await expectLater(
      service.ensureExtracted(
        source: readySource,
        pdfBytes: bytes,
        config: _config,
        apiKey: 'key',
      ),
      throwsA(isA<SourceTextExtractionException>().having(
        (SourceTextExtractionException e) => e.code,
        'code',
        'cancelled',
      )),
    );
    expect(hookCalled, isTrue);
    expect(aiCalls, 0);
    final SubjectSource stored = (await banks.sourceById(source.id!))!;
    expect(stored.filePath, replacementPath);
    expect(stored.text, 'replacement after source-current text must stay');
    expect(
      service.progressFor(source.materialId, bytes)?.isComplete ?? false,
      isFalse,
    );
  });
}
