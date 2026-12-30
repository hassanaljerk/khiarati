import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:khiarati/core/utils/api_key_mask.dart';
import 'package:khiarati/data/repositories/ai_settings_repository.dart';
import 'package:khiarati/data/services/ai_service.dart';
import 'package:khiarati/domain/entities/ai_config.dart';
import 'package:khiarati/domain/entities/ai_question_type.dart';
import 'package:khiarati/domain/entities/question.dart';
import 'package:khiarati/domain/services/ai_educational_prompts.dart';
import 'package:khiarati/domain/services/generated_questions_parser.dart';
import 'package:khiarati/domain/services/import_models.dart';
import 'package:khiarati/domain/services/lecture_generation_prompt.dart';
import 'package:shared_preferences/shared_preferences.dart';

http.Response _geminiResponse(
  String text, {
  String finishReason = 'STOP',
  bool includeThoughtPart = false,
  Map<String, Object?>? usageMetadata,
}) {
  return http.Response(
    jsonEncode(<String, Object?>{
      if (usageMetadata != null) 'usageMetadata': usageMetadata,
      'candidates': <Object?>[
        <String, Object?>{
          'content': <String, Object?>{
            'parts': <Object?>[
              if (includeThoughtPart)
                <String, Object?>{
                  'text': 'internal reasoning',
                  'thought': true
                },
              <String, Object?>{'text': text},
            ],
          },
          'finishReason': finishReason,
        },
      ],
    }),
    200,
    headers: <String, String>{
      'content-type': 'application/json; charset=utf-8'
    },
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const String secret = 'test-secret-key-123456';
  final Uint8List pdf = Uint8List.fromList(utf8.encode('%PDF-1.4 fake'));

  test('maskApiKey never exposes the full key', () {
    expect(maskApiKey(null), '');
    expect(maskApiKey(''), '');
    expect(maskApiKey('abc'), '••••••••');
    expect(maskApiKey('1234567890'), '••••••••7890');
    expect(maskApiKey('1234567890'), isNot(contains('123456')));
  });

  test('Gemini request is direct, header-authenticated and structured', () {
    final AiRequestSpec spec = AiService.buildRequest(
      config: const AiConfig.gemini(),
      apiKey: secret,
      prompt: 'Generate questions',
      pdfBytes: pdf,
      pdfFilename: 'lecture.pdf',
    );
    expect(
      spec.uri.host,
      'generativelanguage.googleapis.com',
    );
    expect(spec.method, 'POST');
    expect(
      spec.uri.path,
      '/v1beta/models/$kDefaultGeminiModel:generateContent',
    );
    expect(spec.uri.toString(), isNot(contains(secret)));
    expect(spec.headers['x-goog-api-key'], secret);
    expect(spec.headers['Content-Type'], contains('charset=utf-8'));
    expect(jsonEncode(spec.body), isNot(contains(secret)));
    final List<Object?> contents = spec.body['contents']! as List<Object?>;
    final Map<String, Object?> content =
        (contents.first! as Map).cast<String, Object?>();
    final List<Object?> parts = content['parts']! as List<Object?>;
    expect(parts.length, 2);
    // File/media parts precede instruction text for implicit caching.
    final Map<String, Object?> inline = ((parts.first! as Map)
        .cast<String, Object?>())['inlineData']! as Map<String, Object?>;
    expect(inline['mimeType'], 'application/pdf');
    expect(inline['data'], base64Encode(pdf));
    expect(inline['displayName'], 'lecture.pdf');
    expect(
      ((parts.last! as Map).cast<String, Object?>())['text'],
      'Generate questions',
    );
    final Map<String, Object?> gen =
        (spec.body['generationConfig']! as Map).cast<String, Object?>();
    expect(gen['responseMimeType'], 'application/json');
    expect(gen['responseJsonSchema'], isA<Map>());
    // temperature is not supported on newer Gemini 3.6+ models and is omitted.
    expect(gen.containsKey('temperature'), isFalse);
  });

  test('plain-text Gemini requests omit generationConfig', () {
    final AiRequestSpec spec = AiService.buildRequest(
      config: const AiConfig.gemini(),
      apiKey: secret,
      prompt: 'Explain this',
      jsonResponse: false,
    );
    expect(spec.body.containsKey('generationConfig'), isFalse);
  });

  test('thinking level is selected per task and only sent when supported', () {
    expect(
        AiService.thinkingLevelForTask(AiQuestionType.multipleChoice), 'low');
    expect(AiService.thinkingLevelForTask(AiQuestionType.trueFalse), 'low');
    expect(AiService.thinkingLevelForTask(AiQuestionType.fillBlank), 'low');
    expect(
      AiService.thinkingLevelForTask(AiQuestionType.translationWriting),
      'low',
    );
    expect(AiService.thinkingLevelForTask(AiQuestionType.definitions), 'low');
    expect(
      AiService.thinkingLevelForTask(
        AiQuestionType.multipleChoice,
        flashcards: true,
      ),
      'low',
    );
    expect(AiService.thinkingLevelForTask(AiQuestionType.questionAnswer),
        'medium');
    expect(
      AiService.thinkingLevelForTask(AiQuestionType.understandingAnalysis),
      'medium',
    );

    final AiRequestSpec low = AiService.buildRequest(
      config: const AiConfig.gemini(model: 'gemini-3.8-flash'),
      apiKey: secret,
      prompt: 'x',
      thinkingLevel: 'low',
    );
    final Map<String, Object?> lowGen =
        (low.body['generationConfig']! as Map).cast<String, Object?>();
    expect(
      (lowGen['thinkingConfig']! as Map)['thinkingLevel'],
      'LOW',
    );

    final AiRequestSpec unsupported = AiService.buildRequest(
      config: const AiConfig.gemini(model: 'gemini-3.8-flash'),
      apiKey: secret,
      prompt: 'x',
      thinkingLevel: 'minimal',
    );
    final Map<String, Object?> unsupportedGen =
        (unsupported.body['generationConfig']! as Map).cast<String, Object?>();
    expect(unsupportedGen.containsKey('thinkingConfig'), isFalse);
    expect(
      AiService.resolveThinkingLevelForModel('gemini-3.8-flash', 'minimal'),
      isNull,
    );
    expect(
      AiService.resolveThinkingLevelForModel('gemini-3.6-flash', 'minimal'),
      'minimal',
    );

    final AiRequestSpec supportedMinimal = AiService.buildRequest(
      config: const AiConfig.gemini(model: 'gemini-3.6-flash'),
      apiKey: secret,
      prompt: 'x',
      thinkingLevel: 'minimal',
    );
    final Map<String, Object?> minimalGen =
        (supportedMinimal.body['generationConfig']! as Map)
            .cast<String, Object?>();
    expect(
      (minimalGen['thinkingConfig']! as Map)['thinkingLevel'],
      'MINIMAL',
    );
  });

  test('parses usageMetadata token counts from Gemini responses', () {
    final AiResponseInfo info = AiService.parseResponse(<String, Object?>{
      'usageMetadata': <String, Object?>{
        'promptTokenCount': 120,
        'candidatesTokenCount': 30,
        'thoughtsTokenCount': 12,
        'cachedContentTokenCount': 45,
      },
      'candidates': <Object?>[
        <String, Object?>{
          'content': <String, Object?>{
            'parts': <Object?>[
              <String, Object?>{'text': '{"ok":true}'},
            ],
          },
          'finishReason': 'STOP',
        },
      ],
    });
    expect(info.inputTokens, 120);
    expect(info.outputTokens, 30);
    expect(info.thinkingTokens, 12);
    expect(info.cachedTokens, 45);
  });

  test('removed/unsupported model identifiers are rejected, not substituted',
      () {
    for (final String model in <String>[
      'gemini-2.5-flash',
      'gemini-4-carbon',
      'gemini-4-neon',
      'gemini-helium',
      'not-a-model',
    ]) {
      expect(
        () => AiService.buildRequest(
          config: AiConfig.gemini(model: model),
          apiKey: secret,
          prompt: 'x',
        ),
        throwsA(
          isA<AiException>()
              .having((AiException e) => e.code, 'code', 'unsupportedModel'),
        ),
      );
    }
    // Verified stable Flash models are accepted with the exact model in URL.
    for (final String model in kSupportedGeminiModels) {
      final AiRequestSpec spec = AiService.buildRequest(
        config: AiConfig.gemini(model: model),
        apiKey: secret,
        prompt: 'x',
      );
      expect(spec.uri.path, '/v1beta/models/$model:generateContent');
    }
  });

  test('extracts only final text and ignores thought parts', () {
    final AiResponseInfo info = AiService.parseResponse(<String, Object?>{
      'candidates': <Object?>[
        <String, Object?>{
          'content': <String, Object?>{
            'parts': <Object?>[
              <String, Object?>{'text': 'hidden thought', 'thought': true},
              <String, Object?>{'text': '{"f":"KQ2"'},
              <String, Object?>{'text': ',"q":[]}'},
            ],
          },
          'finishReason': 'STOP',
        },
      ],
    });
    expect(info.text, '{"f":"KQ2","q":[]}');
    expect(info.finishReason, 'STOP');
    expect(AiService.extractText(AiProviderKind.gemini, 'bad'), '');
  });

  test('Arabic prompt is encoded as real UTF-8 in the request bytes', () async {
    late http.Request captured;
    final AiService service = AiService(
      retryDelay: Duration.zero,
      client: MockClient((http.Request request) async {
        captured = request;
        return _geminiResponse('إجابة صحيحة', includeThoughtPart: true);
      }),
    );
    const String arabicPrompt = 'ولّد أسئلة عن الخلية النباتية';
    final String result = await service.generateText(
      config: const AiConfig.gemini(),
      apiKey: secret,
      prompt: arabicPrompt,
    );
    expect(result, 'إجابة صحيحة');
    final String decodedBody = utf8.decode(captured.bodyBytes);
    expect(decodedBody, contains(arabicPrompt));
    expect(jsonDecode(decodedBody)['contents'][0]['parts'][0]['text'],
        arabicPrompt);
  });

  test('API key validation uses GET /models independently of any model',
      () async {
    final List<http.Request> requests = <http.Request>[];
    final AiService service = AiService(
      retryDelay: Duration.zero,
      client: MockClient((http.Request request) async {
        requests.add(request);
        return http.Response(
          jsonEncode(<String, Object?>{
            'models': <Object?>[
              <String, Object?>{'name': 'models/gemini-3.8-flash'},
            ],
          }),
          200,
          headers: <String, String>{'content-type': 'application/json'},
        );
      }),
    );
    await service.validateApiKey(
      config: const AiConfig.gemini(model: 'gemini-helium'),
      apiKey: secret,
    );
    expect(requests, hasLength(1));
    expect(requests.single.method, 'GET');
    expect(requests.single.url.path, '/v1beta/models');
    expect(requests.single.url.toString(), isNot(contains(secret)));
    expect(requests.single.headers['x-goog-api-key'], secret);
  });

  test('API key validation classifies auth and API errors with detail',
      () async {
    Future<AiException> failWith(int status, Map<String, Object?> body) async {
      final AiService service = AiService(
        retryDelay: Duration.zero,
        client: MockClient((http.Request request) async =>
            http.Response(jsonEncode(body), status)),
      );
      try {
        await service.validateApiKey(
          config: const AiConfig.gemini(),
          apiKey: secret,
        );
        fail('expected AiException');
      } on AiException catch (error) {
        return error;
      }
    }

    final AiException invalid = await failWith(400, <String, Object?>{
      'error': <String, Object?>{
        'code': 400,
        'message': 'API key not valid. Please pass a valid API key.',
        'status': 'INVALID_ARGUMENT',
        'details': <Object?>[
          <String, Object?>{'reason': 'API_KEY_INVALID'},
        ],
      },
    });
    expect(invalid.code, 'invalidKey');
    expect(invalid.detail, contains('API key not valid'));
    expect(invalid.detail, isNot(contains(secret)));

    final AiException disabled = await failWith(403, <String, Object?>{
      'error': <String, Object?>{
        'message':
            'Generative Language API has not been used in project 123 or it is disabled.',
        'status': 'PERMISSION_DENIED',
        'details': <Object?>[
          <String, Object?>{'reason': 'SERVICE_DISABLED'},
        ],
      },
    });
    expect(disabled.code, 'permissionDenied');
    expect(disabled.detail, contains('disabled'));

    final AiException notFound = await failWith(404, <String, Object?>{
      'error': <String, Object?>{
        'message': 'models/unknown is not found for API version v1beta',
        'status': 'NOT_FOUND',
      },
    });
    expect(notFound.code, 'modelNotFound');

    final AiException quota = await failWith(429, <String, Object?>{
      'error': <String, Object?>{
        'message': 'Quota exceeded',
        'status': 'RESOURCE_EXHAUSTED',
      },
    });
    expect(quota.code, 'quota');
  });

  test('transient server errors retry once, auth errors do not', () async {
    int calls = 0;
    final AiService retrying = AiService(
      retryDelay: Duration.zero,
      client: MockClient((http.Request request) async {
        calls++;
        if (calls == 1) {
          return http.Response('{"error":{"message":"temporary"}}', 500);
        }
        return http.Response('{"models":[]}', 200);
      }),
    );
    await retrying.validateApiKey(
      config: const AiConfig.gemini(),
      apiKey: secret,
    );
    expect(calls, 2);

    int authCalls = 0;
    final AiService noRetry = AiService(
      retryDelay: Duration.zero,
      client: MockClient((http.Request request) async {
        authCalls++;
        return http.Response(
          '{"error":{"message":"API key not valid","status":"INVALID_ARGUMENT"}}',
          400,
        );
      }),
    );
    await expectLater(
      noRetry.validateApiKey(
        config: const AiConfig.gemini(),
        apiKey: secret,
      ),
      throwsA(isA<AiException>()),
    );
    expect(authCalls, 1);
  });

  test('model generation test uses the exact selected model and needs text',
      () async {
    late http.Request captured;
    final AiService service = AiService(
      retryDelay: Duration.zero,
      client: MockClient((http.Request request) async {
        captured = request;
        return _geminiResponse('OK');
      }),
    );
    final String reply = await service.testModelGeneration(
      config: const AiConfig.gemini(model: 'gemini-3.6-flash'),
      apiKey: secret,
    );
    expect(reply, 'OK');
    expect(
        captured.url.path, '/v1beta/models/gemini-3.6-flash:generateContent');
    final Map<String, Object?> body =
        (jsonDecode(utf8.decode(captured.bodyBytes)) as Map)
            .cast<String, Object?>();
    expect(body.containsKey('generationConfig'), isFalse);
  });

  test('connection/model test fails on empty, blocked and malformed replies',
      () async {
    Future<AiException> failure(http.Response response) async {
      final AiService service = AiService(
        retryDelay: Duration.zero,
        client: MockClient((http.Request request) async => response),
      );
      try {
        await service.testModelGeneration(
          config: const AiConfig.gemini(),
          apiKey: secret,
        );
        fail('expected AiException');
      } on AiException catch (error) {
        return error;
      }
    }

    expect(
      (await failure(_geminiResponse('   '))).code,
      'empty',
    );
    expect(
      (await failure(_geminiResponse('', finishReason: 'SAFETY'))).code,
      'blocked',
    );
    expect(
      (await failure(
              _geminiResponse('{"partial":', finishReason: 'MAX_TOKENS')))
          .code,
      'incomplete',
    );
    expect(
      (await failure(http.Response('<html>oops</html>', 200))).code,
      'malformed',
    );
    expect(
      (await failure(http.Response(
        '{"error":{"message":"models/x is not found","status":"NOT_FOUND"}}',
        404,
      )))
          .code,
      'modelNotFound',
    );
  });

  test('unsupported model is rejected before any network call', () async {
    int calls = 0;
    final AiService service = AiService(
      retryDelay: Duration.zero,
      client: MockClient((http.Request request) async {
        calls++;
        return _geminiResponse('OK');
      }),
    );
    await expectLater(
      service.testModelGeneration(
        config: const AiConfig.gemini(model: 'gemini-helium'),
        apiKey: secret,
      ),
      throwsA(
        isA<AiException>().having(
          (AiException e) => e.code,
          'code',
          'unsupportedModel',
        ),
      ),
    );
    expect(calls, 0);
  });

  test('generated questions parser extracts JSON from prose/fences', () {
    const String raw = '''
Here is the quiz:
```json
{
  "f": "KQ2",
  "n": "الخلية",
  "l": "ar",
  "q": [
    {"i":"1","t":"ما وحدة بناء الكائن الحي؟","o":["الخلية","النسيج","العضو","الجهاز"],"a":"الخلية","e":"الخلية هي أصغر وحدة بناء."}
  ]
}
```
Done.''';
    const GeneratedQuestionsParser parser = GeneratedQuestionsParser();
    final ImportPreview preview = parser.parse(raw);
    expect(preview.canImport, isTrue);
    expect(preview.title, 'الخلية');
    expect(preview.validCount, 1);
    expect(preview.validQuestions.single.text, 'ما وحدة بناء الكائن الحي؟');
    expect(preview.validQuestions.single.correctAnswerIndex, 0);
    expect(preview.validQuestions.single.explanation, contains('الخلية'));
  });

  test('lecture generation prompt asks for KQ2 with count and difficulty', () {
    final String prompt =
        LectureGenerationPrompt.build(questionCount: 15, difficulty: 'hard');
    expect(prompt, contains('exactly 15'));
    expect(prompt, contains('"hard"'));
    expect(prompt, contains('"f": "KQ2"'));
    expect(prompt, contains('Every question MUST include'));
    expect(prompt, isNot(contains('KHIARATI_MCQ_V1')));
  });

  test('explanation prompt includes question, options and selection', () {
    const Question question = Question(
      id: 1,
      bankId: 1,
      externalId: 'q1',
      text: 'Which charge does a proton carry?',
      options: <QuestionOption>[
        QuestionOption(position: 0, text: 'Positive'),
        QuestionOption(position: 1, text: 'Negative'),
      ],
      correctAnswerIndex: 0,
      explanation: 'Protons are positive.',
    );
    final String prompt = AiEducationalPrompts.explainQuestion(
      question: question,
      selectedIndex: 1,
    );
    expect(prompt, contains('Which charge does a proton carry?'));
    expect(prompt, contains('Positive'));
    expect(prompt, contains('(correct answer)'));
    expect(prompt, contains('The student chose: Negative'));
    expect(prompt, contains('Protons are positive.'));
    expect(prompt, contains('same language as the question'));
  });

  test('AI config persists non-secret provider settings', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AiSettingsRepository repo = AiSettingsRepository();
    final AiConfig defaults = await repo.loadConfig();
    expect(defaults.provider, AiProviderKind.gemini);
    expect(defaults.model, kDefaultGeminiModel);
    expect(
        defaults.baseUrl, 'https://generativelanguage.googleapis.com/v1beta');

    await repo
        .saveConfig(const AiConfig.gemini(model: 'gemini-3.5-flash-lite'));
    final AiConfig loaded = await repo.loadConfig();
    expect(loaded.provider, AiProviderKind.gemini);
    expect(loaded.model, 'gemini-3.5-flash-lite');

    // A previously stored but unsupported model is preserved for transparent
    // rejection, not silently redirected.
    await repo.saveConfig(const AiConfig.gemini(model: 'gemini-helium'));
    final AiConfig legacy = await repo.loadConfig();
    expect(legacy.model, 'gemini-helium');
    expect(geminiModelSpec(legacy.model), isNull);
  });

  test('network failures map to the network category', () async {
    final AiService service = AiService(
      retryDelay: Duration.zero,
      client: MockClient((http.Request request) async {
        throw const SocketException('offline');
      }),
    );
    await expectLater(
      service.validateApiKey(
        config: const AiConfig.gemini(),
        apiKey: secret,
      ),
      throwsA(
        isA<AiException>().having((AiException e) => e.code, 'code', 'network'),
      ),
    );
  });
}
