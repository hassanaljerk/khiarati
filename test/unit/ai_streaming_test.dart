import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:khiarati/data/services/ai_service.dart';
import 'package:khiarati/domain/entities/ai_config.dart';

class _StreamingClient extends http.BaseClient {
  _StreamingClient(this.handler);

  final Future<http.StreamedResponse> Function(http.BaseRequest request)
      handler;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      handler(request);
}

Map<String, Object?> _event(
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

String _sse(List<Map<String, Object?>> events) => events
    .map((Map<String, Object?> event) => 'data: ${jsonEncode(event)}\n\n')
    .join();

void main() {
  const AiConfig config = AiConfig.gemini();

  test('buildRequest builds the streaming SSE endpoint', () {
    final AiRequestSpec spec = AiService.buildRequest(
      config: config,
      apiKey: 'test-key',
      prompt: 'Generate',
      stream: true,
    );
    expect(spec.uri.path, contains(':streamGenerateContent'));
    expect(spec.uri.queryParameters['alt'], 'sse');
    expect(spec.headers['x-goog-api-key'], 'test-key');
  });

  test('streams text deltas and aggregates final usage metadata', () async {
    final List<String> deltas = <String>[];
    final _StreamingClient client =
        _StreamingClient((http.BaseRequest req) async {
      expect(req.url.path, contains(':streamGenerateContent'));
      expect(req.url.queryParameters['alt'], 'sse');
      final String body = _sse(<Map<String, Object?>>[
        _event('{"questions":['),
        _event('{"itemId":"p1-i1","page":1}'),
        _event(
          ']}',
          finishReason: 'STOP',
          usage: <String, Object?>{
            'promptTokenCount': 11,
            'candidatesTokenCount': 7,
            'thoughtsTokenCount': 2,
            'cachedContentTokenCount': 3,
          },
        ),
      ]);
      return http.StreamedResponse(
        Stream<List<int>>.value(utf8.encode(body)),
        200,
        headers: <String, String>{'content-type': 'text/event-stream'},
      );
    });
    final AiService service =
        AiService(client: client, retryDelay: Duration.zero);
    final AiStreamOutput output = await service.generateQuestionsStreaming(
      config: config,
      apiKey: 'test-key',
      prompt: 'Generate',
      onText: deltas.add,
    );
    expect(deltas, <String>[
      '{"questions":[',
      '{"itemId":"p1-i1","page":1}',
      ']}',
    ]);
    expect(output.inputTokens, 11);
    expect(output.outputTokens, 7);
    expect(output.thinkingTokens, 2);
    expect(output.cachedTokens, 3);
    expect(output.finishReason, 'STOP');
    expect(output.cancelled, isFalse);
  });

  test('truncated stream throws incomplete after delivering partial text',
      () async {
    final List<String> deltas = <String>[];
    final _StreamingClient client =
        _StreamingClient((http.BaseRequest req) async {
      final String body = _sse(<Map<String, Object?>>[
        _event('{"questions":[{"itemId":"p1-i1"}'),
        _event('', finishReason: 'MAX_TOKENS'),
      ]);
      return http.StreamedResponse(
        Stream<List<int>>.value(utf8.encode(body)),
        200,
        headers: <String, String>{'content-type': 'text/event-stream'},
      );
    });
    final AiService service =
        AiService(client: client, retryDelay: Duration.zero);
    await expectLater(
      service.generateQuestionsStreaming(
        config: config,
        apiKey: 'test-key',
        prompt: 'Generate',
        onText: deltas.add,
      ),
      throwsA(
        isA<AiException>()
            .having((AiException e) => e.code, 'code', 'incomplete'),
      ),
    );
    expect(deltas, isNotEmpty);
  });

  test('429 surfaces quota with Retry-After without hidden retries', () async {
    int calls = 0;
    final _StreamingClient client =
        _StreamingClient((http.BaseRequest req) async {
      calls++;
      return http.StreamedResponse(
        Stream<List<int>>.value(utf8.encode('rate limited')),
        429,
        headers: <String, String>{'retry-after': '2'},
      );
    });
    final AiService service =
        AiService(client: client, retryDelay: Duration.zero);
    await expectLater(
      service.generateQuestionsStreaming(
        config: config,
        apiKey: 'test-key',
        prompt: 'Generate',
        onText: (_) {},
      ),
      throwsA(
        isA<AiException>()
            .having((AiException e) => e.code, 'code', 'quota')
            .having((AiException e) => e.retryAfter, 'retryAfter',
                const Duration(seconds: 2)),
      ),
    );
    expect(calls, 1);
  });
}
