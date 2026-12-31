import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:khiarati/data/services/ai_service.dart';
import 'package:khiarati/data/services/knowledge_map_service.dart';
import 'package:khiarati/data/services/knowledge_map_store.dart';
import 'package:khiarati/domain/entities/ai_config.dart';
import 'package:khiarati/domain/entities/knowledge_map.dart';
import 'package:khiarati/domain/services/knowledge_map_prompt.dart';
import 'package:path/path.dart' as p;

http.Response _gemini(
  String text, {
  String finishReason = 'STOP',
}) {
  return http.Response(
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

Map<String, Object?> _page(
  int number, {
  String status = 'ok',
  String reason = '',
  List<Object?>? items,
}) =>
    <String, Object?>{
      'page': number,
      'status': status,
      'reason': reason,
      'items': items ??
          <Object?>[
            <String, Object?>{
              'id': 'p$number-i1',
              'kind': 'concept',
              'statement': 'Statement $number',
              'quote': 'Quote $number',
              'importance': 4,
            },
          ],
    };

String _mapJson(int totalPages, List<Object?> pages) =>
    jsonEncode(<String, Object?>{'totalPages': totalPages, 'pages': pages});

void main() {
  late Directory dir;
  const AiConfig config = AiConfig.gemini();
  final Uint8List pdfBytes = Uint8List.fromList(
    utf8.encode('%PDF-1.4\n1 0 obj << /Type /Page >> endobj\n'),
  );

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('khiarati_map');
  });

  tearDown(() async {
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  KnowledgeMapService serviceWith(
    MockClient client, {
    int rangeSize = 10,
    String promptVersion = KnowledgeMapPrompt.version,
  }) {
    return KnowledgeMapService(
      ai: AiService(client: client, retryDelay: Duration.zero),
      store: KnowledgeMapStore(directory: p.join(dir.path, 'maps')),
      rangeSize: rangeSize,
      promptVersion: promptVersion,
    );
  }

  test('PDF extraction sends the PDF file and caches across calls', () async {
    final List<Map<String, Object?>> bodies = <Map<String, Object?>>[];
    final List<String> prompts = <String>[];
    final MockClient client = MockClient((http.Request req) async {
      final Map<String, Object?> body =
          (jsonDecode(utf8.decode(req.bodyBytes)) as Map)
              .cast<String, Object?>();
      bodies.add(body);
      prompts.add(_promptOf(req));
      return _gemini(_mapJson(1, <Object?>[_page(1)]));
    });
    final KnowledgeMapService service = serviceWith(client);
    final KnowledgeMapExtractionResult first = await service.extract(
      ownerId: 7,
      sourceKind: 'pdf',
      pdfBytes: pdfBytes,
      sourceTitle: 'book.pdf',
      config: config,
      apiKey: 'test-key',
    );
    expect(first.fromCache, isFalse);
    expect(first.map.totalPages, 1);
    expect(first.map.quotes, <String>['Quote 1']);
    expect(bodies, hasLength(1));
    expect(prompts.single, contains('attached PDF'));
    final List<Object?> contents = bodies.single['contents']! as List<Object?>;
    final List<Object?> parts = ((contents.first! as Map)
        .cast<String, Object?>())['parts']! as List<Object?>;
    expect(
      parts.any((Object? part) =>
          part is Map &&
          part['inlineData'] is Map &&
          (part['inlineData']! as Map)['mimeType'] == 'application/pdf'),
      isTrue,
    );
    expect(
      prompts.single,
      isNot(contains('Alpha source content')),
    );

    // Same owner/source/prompt/model is served from cache with no request.
    final KnowledgeMapExtractionResult second = await service.extract(
      ownerId: 7,
      sourceKind: 'pdf',
      pdfBytes: pdfBytes,
      sourceTitle: 'book.pdf',
      config: config,
      apiKey: 'test-key',
    );
    expect(second.fromCache, isTrue);
    expect(bodies, hasLength(1));
  });

  test('cache invalidates on changed source, model or prompt version',
      () async {
    int calls = 0;
    final MockClient client = MockClient((http.Request req) async {
      calls++;
      return _gemini(_mapJson(1, <Object?>[_page(1)]));
    });
    final KnowledgeMapService service = serviceWith(client);
    await service.extract(
      ownerId: 3,
      sourceKind: 'text',
      sourceText: 'Page one source.',
      config: config,
      apiKey: 'test-key',
    );
    expect(calls, 1);

    await service.extract(
      ownerId: 3,
      sourceKind: 'text',
      sourceText: 'Changed source.',
      config: config,
      apiKey: 'test-key',
    );
    expect(calls, 2);

    await service.extract(
      ownerId: 3,
      sourceKind: 'text',
      sourceText: 'Changed source.',
      config: config.copyWith(model: 'gemini-3.6-flash'),
      apiKey: 'test-key',
    );
    expect(calls, 3);

    await serviceWith(client, promptVersion: 'knowledge-map-v2').extract(
      ownerId: 3,
      sourceKind: 'text',
      sourceText: 'Changed source.',
      config: config.copyWith(model: 'gemini-3.6-flash'),
      apiKey: 'test-key',
    );
    expect(calls, 4);
  });

  test('truncated range response is retried with a smaller range', () async {
    final List<String> prompts = <String>[];
    int calls = 0;
    final MockClient client = MockClient((http.Request req) async {
      final String prompt = _promptOf(req);
      prompts.add(prompt);
      calls++;
      if (calls == 1) {
        return _gemini(
          _mapJson(8, <Object?>[_page(1)]),
          finishReason: 'MAX_TOKENS',
        );
      }
      if (prompt.contains('Start page: 1') && prompt.contains('End page: 5')) {
        return _gemini(
          _mapJson(
              8, <Object?>[_page(1), _page(2), _page(3), _page(4), _page(5)]),
        );
      }
      if (prompt.contains('Start page: 6') && prompt.contains('End page: 8')) {
        return _gemini(
          _mapJson(8, <Object?>[_page(6), _page(7), _page(8)]),
        );
      }
      return http.Response('unexpected range: $prompt', 500);
    });
    final KnowledgeMapService service = serviceWith(client);
    final KnowledgeMapExtractionResult result = await service.extract(
      ownerId: 1,
      sourceKind: 'text',
      sourceText: List<String>.filled(8, 'page text').join('\f'),
      config: config,
      apiKey: 'test-key',
    );
    expect(result.map.totalPages, 8);
    expect(result.map.pages, hasLength(8));
    expect(prompts, hasLength(3));
    expect(prompts[0], contains('End page: 10'));
    expect(prompts[1], contains('Start page: 1'));
    expect(prompts[1], contains('End page: 5'));
    expect(prompts[2], contains('Start page: 6'));
    expect(prompts[2], contains('End page: 8'));
  });

  test('missing page fails with a real error instead of inventing it',
      () async {
    final MockClient client = MockClient((http.Request req) async {
      return _gemini(_mapJson(2, <Object?>[_page(1)]));
    });
    final KnowledgeMapService service = serviceWith(client, rangeSize: 1);
    await expectLater(
      service.extract(
        ownerId: 1,
        sourceKind: 'text',
        sourceText: 'Page one.\fPage two.',
        config: config,
        apiKey: 'test-key',
      ),
      throwsA(
        isA<KnowledgeMapException>().having(
          (KnowledgeMapException e) => e.code,
          'code',
          'knowledgeMapFailed',
        ),
      ),
    );
  });

  test('stop during extraction resumes from the persisted partial map',
      () async {
    bool cancelled = false;
    final List<String> prompts = <String>[];
    final MockClient client = MockClient((http.Request req) async {
      final String prompt = _promptOf(req);
      prompts.add(prompt);
      if (prompt.contains('Start page: 1')) {
        cancelled = true;
        return _gemini(_mapJson(4, <Object?>[_page(1), _page(2)]));
      }
      if (prompt.contains('Start page: 3')) {
        return _gemini(_mapJson(4, <Object?>[_page(3), _page(4)]));
      }
      return http.Response('unexpected range', 500);
    });
    final KnowledgeMapService service = serviceWith(client, rangeSize: 2);
    await expectLater(
      service.extract(
        ownerId: 2,
        sourceKind: 'text',
        sourceText: 'One.\fTwo.\fThree.\fFour.',
        config: config,
        apiKey: 'test-key',
        isCancelled: () => cancelled,
      ),
      throwsA(
        isA<KnowledgeMapException>().having(
          (KnowledgeMapException e) => e.code,
          'code',
          'paused',
        ),
      ),
    );
    expect(prompts, hasLength(1));
    expect(prompts.single, contains('Start page: 1'));
    cancelled = false;
    final KnowledgeMapExtractionResult resumed = await service.extract(
      ownerId: 2,
      sourceKind: 'text',
      sourceText: 'One.\fTwo.\fThree.\fFour.',
      config: config,
      apiKey: 'test-key',
      isCancelled: () => cancelled,
    );
    expect(resumed.fromCache, isFalse);
    expect(resumed.map.pages, hasLength(4));
    expect(prompts, hasLength(2));
    expect(prompts.last, contains('Start page: 3'));
    expect(prompts.last, contains('End page: 4'));
  });
}
