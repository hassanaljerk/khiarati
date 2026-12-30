import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:khiarati/data/services/ai_service.dart';
import 'package:khiarati/domain/entities/ai_config.dart';
import 'package:khiarati/domain/entities/ai_generated_question.dart';
import 'package:khiarati/domain/entities/ai_generation_request.dart';
import 'package:khiarati/domain/entities/ai_question_type.dart';
import 'package:khiarati/domain/entities/question_difficulty.dart';
import 'package:khiarati/domain/services/ai_generated_questions_parser.dart';
import 'package:khiarati/domain/services/ai_prompt_engine.dart';
import 'package:khiarati/domain/services/text_chunker.dart';

http.Response _okText(String text) => http.Response(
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
        'content-type': 'application/json; charset=utf-8'
      },
    );

void main() {
  const String key = 'test-key-123';
  const AiConfig config = AiConfig.gemini();

  test('transient 5xx uses exponential backoff with jitter up to max attempts',
      () async {
    int calls = 0;
    final List<Duration> delays = <Duration>[];
    final AiService service = AiService(
      retryDelay: const Duration(milliseconds: 100),
      maxAttempts: 4,
      random: Random(1),
      delayOverride: (Duration d) {
        delays.add(d);
        return Duration.zero;
      },
      client: MockClient((http.Request request) async {
        calls++;
        return http.Response('{"error":{"message":"high demand"}}', 503);
      }),
    );
    await expectLater(
      service.validateApiKey(config: config, apiKey: key),
      throwsA(isA<AiException>()
          .having((AiException e) => e.code, 'code', 'server')),
    );
    expect(calls, 4);
    expect(delays.length, 3);
    expect(delays[0].inMilliseconds, greaterThanOrEqualTo(100));
    expect(delays[1].inMilliseconds, greaterThanOrEqualTo(200));
    expect(delays[2].inMilliseconds, greaterThanOrEqualTo(400));
  });

  test('Retry-After is respected for temporary 503 responses', () async {
    int calls = 0;
    final List<Duration> delays = <Duration>[];
    final AiService service = AiService(
      retryDelay: const Duration(milliseconds: 10),
      delayOverride: (Duration d) {
        delays.add(d);
        return Duration.zero;
      },
      client: MockClient((http.Request request) async {
        calls++;
        if (calls == 1) {
          return http.Response(
            '{"error":{"message":"high demand"}}',
            503,
            headers: <String, String>{'retry-after': '7'},
          );
        }
        return http.Response('{"models":[]}', 200);
      }),
    );
    await service.validateApiKey(config: config, apiKey: key);
    expect(calls, 2);
    expect(delays.single, const Duration(seconds: 7));
  });

  test('429 is handled separately from server errors and honors Retry-After',
      () async {
    int calls = 0;
    final AiService noRetryAfter = AiService(
      retryDelay: Duration.zero,
      client: MockClient((http.Request request) async {
        calls++;
        return http.Response(
          '{"error":{"message":"Quota exceeded","status":"RESOURCE_EXHAUSTED"}}',
          429,
        );
      }),
    );
    await expectLater(
      noRetryAfter.validateApiKey(config: config, apiKey: key),
      throwsA(isA<AiException>()
          .having((AiException e) => e.code, 'code', 'quota')
          .having((AiException e) => e.isRateLimited, 'rateLimited', isTrue)),
    );
    expect(calls, 1);

    int shortCalls = 0;
    final List<Duration> delays = <Duration>[];
    final AiService shortRetry = AiService(
      retryDelay: Duration.zero,
      delayOverride: (Duration d) {
        delays.add(d);
        return Duration.zero;
      },
      client: MockClient((http.Request request) async {
        shortCalls++;
        if (shortCalls == 1) {
          return http.Response(
            '{"error":{"message":"Quota exceeded","status":"RESOURCE_EXHAUSTED"}}',
            429,
            headers: <String, String>{'retry-after': '2'},
          );
        }
        return http.Response('{"models":[]}', 200);
      }),
    );
    await shortRetry.validateApiKey(config: config, apiKey: key);
    expect(shortCalls, 2);
    expect(delays.single, const Duration(seconds: 2));
  });

  test('authentication and invalid request errors are never retried', () async {
    for (final int status in <int>[400, 401, 403, 404]) {
      int calls = 0;
      final AiService service = AiService(
        retryDelay: Duration.zero,
        client: MockClient((http.Request request) async {
          calls++;
          return http.Response('{"error":{"message":"bad"}}', status);
        }),
      );
      await expectLater(
        service.validateApiKey(config: config, apiKey: key),
        throwsA(isA<AiException>()),
      );
      expect(calls, 1, reason: 'status $status');
    }
  });

  test('verified fallback model is used only after primary server failure',
      () async {
    final List<String> paths = <String>[];
    final List<String?> models = <String?>[];
    final AiService service = AiService(
      retryDelay: Duration.zero,
      maxAttempts: 2,
      client: MockClient((http.Request request) async {
        paths.add(request.url.path);
        if (request.method == 'GET') {
          return http.Response(
            jsonEncode(<String, Object?>{
              'models': <Object?>[
                <String, Object?>{'name': 'models/gemini-3.8-flash'},
                <String, Object?>{'name': 'models/gemini-3.6-flash'},
              ],
            }),
            200,
          );
        }
        final String model = request.url.path.contains('gemini-3.6-flash')
            ? 'gemini-3.6-flash'
            : 'gemini-3.8-flash';
        models.add(model);
        if (model == 'gemini-3.8-flash') {
          return http.Response(
            '{"error":{"message":"This model is currently experiencing high demand.","status":"UNAVAILABLE"}}',
            503,
          );
        }
        return _okText('fallback ok');
      }),
    );
    final AiGenerationOutput output = await service.generateQuestionsDetailed(
      config: const AiConfig.gemini(
        model: 'gemini-3.8-flash',
        fallbackModel: 'gemini-3.6-flash',
      ),
      apiKey: key,
      prompt: 'generate',
    );
    expect(output.model, 'gemini-3.6-flash');
    expect(output.text, 'fallback ok');
    expect(models.where((String? m) => m == 'gemini-3.8-flash').length, 2);
    expect(models.where((String? m) => m == 'gemini-3.6-flash').length, 1);
    expect(paths.any((String p) => p == '/v1beta/models'), isTrue);
  });

  test('fallback is not used when it is not listed by GET /models', () async {
    int fallbackCalls = 0;
    final AiService service = AiService(
      retryDelay: Duration.zero,
      maxAttempts: 1,
      client: MockClient((http.Request request) async {
        if (request.method == 'GET') {
          return http.Response(
            '{"models":[{"name":"models/gemini-3.8-flash"}]}',
            200,
          );
        }
        if (request.url.path.contains('gemini-3.6-flash')) fallbackCalls++;
        return http.Response('{"error":{"message":"high demand"}}', 503);
      }),
    );
    await expectLater(
      service.generateQuestionsDetailed(
        config: const AiConfig.gemini(
          model: 'gemini-3.8-flash',
          fallbackModel: 'gemini-3.6-flash',
        ),
        apiKey: key,
        prompt: 'generate',
      ),
      throwsA(isA<AiException>()
          .having((AiException e) => e.code, 'code', 'server')),
    );
    expect(fallbackCalls, 0);
  });

  test('thinking level is resolved per model on primary and fallback',
      () async {
    final List<Map<String, Object?>> bodies = <Map<String, Object?>>[];
    final AiService service = AiService(
      retryDelay: Duration.zero,
      maxAttempts: 1,
      client: MockClient((http.Request request) async {
        if (request.method == 'GET') {
          return http.Response(
            jsonEncode(<String, Object?>{
              'models': <Object?>[
                <String, Object?>{'name': 'models/gemini-3.8-flash'},
                <String, Object?>{'name': 'models/gemini-3.6-flash'},
              ],
            }),
            200,
          );
        }
        bodies.add(
          (jsonDecode(utf8.decode(request.bodyBytes)) as Map)
              .cast<String, Object?>(),
        );
        if (request.url.path.contains('gemini-3.8-flash')) {
          return http.Response(
            '{"error":{"message":"high demand"}}',
            503,
          );
        }
        return _okText('fallback ok');
      }),
    );
    final AiGenerationOutput output = await service.generateQuestionsDetailed(
      config: const AiConfig.gemini(
        model: 'gemini-3.8-flash',
        fallbackModel: 'gemini-3.6-flash',
      ),
      apiKey: key,
      prompt: 'generate',
      thinkingLevel: 'minimal',
    );
    expect(output.model, 'gemini-3.6-flash');
    expect(bodies.length, 2);
    final Map<String, Object?> primaryGen =
        (bodies[0]['generationConfig']! as Map).cast<String, Object?>();
    expect(primaryGen.containsKey('thinkingConfig'), isFalse);
    final Map<String, Object?> fallbackGen =
        (bodies[1]['generationConfig']! as Map).cast<String, Object?>();
    expect(
      (fallbackGen['thinkingConfig']! as Map)['thinkingLevel'],
      'MINIMAL',
    );
  });

  test('large PDF upload request goes directly to Gemini Files API', () async {
    final Uint8List bytes = Uint8List.fromList(utf8.encode('%PDF fake large'));
    http.Request? captured;
    final AiService service = AiService(
      client: MockClient((http.Request request) async {
        captured = request;
        return http.Response(
          jsonEncode(<String, Object?>{
            'file': <String, Object?>{
              'name': 'files/abc',
              'uri':
                  'https://generativelanguage.googleapis.com/v1beta/files/abc',
              'state': 'ACTIVE',
            },
          }),
          200,
          headers: <String, String>{'content-type': 'application/json'},
        );
      }),
    );
    final String uri = await service.uploadPdfFile(
      config: config,
      apiKey: key,
      bytes: bytes,
      displayName: 'big.pdf',
    );
    expect(uri, contains('/v1beta/files/abc'));
    expect(captured, isNotNull);
    expect(captured!.url.host, 'generativelanguage.googleapis.com');
    expect(captured!.url.path, '/upload/v1beta/files');
    expect(captured!.headers['x-goog-api-key'], key);
    expect(utf8.decode(captured!.bodyBytes), contains('big.pdf'));
  });

  test('generate request references fileUri instead of inline PDF bytes', () {
    final AiRequestSpec spec = AiService.buildRequest(
      config: config,
      apiKey: key,
      prompt: 'generate',
      fileUri: 'https://generativelanguage.googleapis.com/v1beta/files/abc',
      fileMimeType: 'application/pdf',
    );
    final Map<String, Object?> content =
        ((spec.body['contents']! as List<Object?>).first! as Map)
            .cast<String, Object?>();
    final List<Object?> parts = content['parts']! as List<Object?>;
    final Map<String, Object?> part =
        (parts.first! as Map).cast<String, Object?>();
    expect(part.containsKey('fileData'), isTrue);
    expect(part.containsKey('inlineData'), isFalse);
    final Map<String, Object?> fileData =
        (part['fileData']! as Map).cast<String, Object?>();
    expect(fileData['mimeType'], 'application/pdf');
    expect(fileData['fileUri'], contains('/files/abc'));
    expect(((parts.last! as Map).cast<String, Object?>())['text'], 'generate');
  });

  test('text chunker splits long text with overlap without losing content', () {
    const TextChunker chunker = TextChunker(chunkChars: 500, overlapChars: 50);
    final String text = List<String>.generate(
      40,
      (int i) => 'Sentence number $i explains concept $i in detail.',
    ).join(' ');
    final List<String> chunks = chunker.split(text);
    expect(chunks.length, greaterThan(1));
    expect(chunks.every((String c) => c.isNotEmpty), isTrue);
    expect(chunks.first, contains('Sentence number 0'));
    expect(chunks.last, contains('Sentence number 39'));
    expect(chunks.first.length, lessThanOrEqualTo(500));
    // Adjacent chunks overlap by preserving trailing context.
    expect(
      chunks[0].substring(chunks[0].length - 50),
      chunks[1].substring(0, 50),
    );
  });

  test('flashcard prompt, schema and parser validate card batches', () {
    const AiPromptEngine engine = AiPromptEngine();
    const AiGenerationRequest request = AiGenerationRequest(
      materialId: 1,
      materialTitle: 'Biology',
      questionType: AiQuestionType.multipleChoice,
      questionCount: 5,
      difficulty: QuestionDifficulty.easy,
      outputLanguage: 'ar',
      lectureTitle: 'Cells',
      sourceKind: 'text',
      sourceText: 'The cell is the basic unit of life.',
      resourceKind: 'flashcards',
    );
    final String prompt = engine.buildFlashcardRequest(
      request: request,
      batchNumber: 1,
      batchCount: 1,
      batchSize: 5,
      alreadyTested: const <String>['Cell definition'],
    );
    expect(prompt, contains('FLASHCARDS'));
    expect(prompt, contains('"cards"'));
    expect(prompt, contains('Cell definition'));
    expect(prompt, contains('The cell is the basic unit of life.'));
    expect(engine.flashcardResponseSchema().toString(), contains('front'));

    const AiGeneratedQuestionsParser parser = AiGeneratedQuestionsParser();
    final AiFlashcardParseResult parsed = parser.parseFlashcards(
      jsonEncode(<String, Object?>{
        'cards': <Object?>[
          <String, Object?>{
            'front': 'What is the basic unit of life?',
            'back': 'The cell',
            'explanation': 'Stated in the source.',
            'learning_objective': 'Cell definition',
          },
          <String, Object?>{'front': 'Missing back'},
        ],
      }),
    );
    expect(parsed.cards.length, 1);
    expect(parsed.cards.single.back, 'The cell');
    expect(parsed.issues.single, contains('front and back'));

    final AiFlashcardParseResult invalid = parser.parseFlashcards('not json');
    expect(invalid.cards, isEmpty);
    expect(invalid.issues.single, contains('not valid JSON'));
  });

  test('network timeout is classified as retryable network error', () async {
    int calls = 0;
    final AiService service = AiService(
      retryDelay: Duration.zero,
      maxAttempts: 2,
      client: MockClient((http.Request request) async {
        calls++;
        throw TimeoutException('timeout');
      }),
    );
    await expectLater(
      service.validateApiKey(config: config, apiKey: key),
      throwsA(isA<AiException>()
          .having((AiException e) => e.code, 'code', 'network')),
    );
    expect(calls, 2);
  });
}
