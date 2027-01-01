import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:khiarati/data/services/ai_service.dart';
import 'package:khiarati/domain/entities/ai_config.dart';
import 'package:khiarati/domain/entities/ai_question_type.dart';

const String _key = 'test-key';
const AiConfig _config = AiConfig.gemini();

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
        'content-type': 'application/json; charset=utf-8',
      },
    );

http.Response _quotaResponse(String quotaId, {String? retryAfter}) =>
    http.Response(
      jsonEncode(<String, Object?>{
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
      }),
      429,
      headers: <String, String>{
        'content-type': 'application/json; charset=utf-8',
        if (retryAfter != null) 'retry-after': retryAfter,
      },
    );

void main() {
  test(
      'thinking level persists and supports only choices with nearest fallback',
      () {
    expect(kThinkingLevelChoices,
        <String>['auto', 'minimal', 'low', 'medium', 'high']);
    expect(normalizeThinkingLevel('auto'), 'auto');
    expect(normalizeThinkingLevel('MINIMAL'), 'minimal');
    expect(normalizeThinkingLevel('nonsense'), 'auto');
    expect(normalizeThinkingLevel(''), 'auto');

    expect(
        AiService.resolveNearestThinkingLevelForModel(
            'gemini-3.8-flash', 'minimal'),
        'low');
    expect(
        AiService.resolveNearestThinkingLevelForModel(
            'gemini-3.8-flash', 'high'),
        'high');
    expect(
        AiService.resolveNearestThinkingLevelForModel(
            'gemini-3.6-flash', 'minimal'),
        'minimal');
    expect(
        AiService.resolveNearestThinkingLevelForModel(
            'gemini-3.8-flash', 'invalid'),
        isNull);
    expect(AiService.resolveNearestThinkingLevelForModel('unknown', 'low'),
        isNull);
    expect(
        AiService.resolveThinkingLevelForModel('gemini-3.8-flash', 'minimal'),
        isNull);
  });

  test('Auto is lowest supported in Fast and task-mapped elsewhere', () {
    const AiConfig auto = AiConfig.gemini(thinkingLevel: 'auto');
    expect(
      AiService.resolveConfiguredThinkingLevel(
        config: auto,
        type: AiQuestionType.questionAnswer,
        fast: true,
      ),
      'low',
    );
    expect(
      AiService.resolveConfiguredThinkingLevel(
        config: const AiConfig.gemini(
          model: 'gemini-3.6-flash',
          thinkingLevel: 'auto',
        ),
        type: AiQuestionType.questionAnswer,
        fast: true,
      ),
      'minimal',
    );
    expect(
      AiService.resolveConfiguredThinkingLevel(
        config: auto,
        type: AiQuestionType.questionAnswer,
      ),
      'medium',
    );
    expect(
      AiService.resolveConfiguredThinkingLevel(
        config: auto,
        type: AiQuestionType.multipleChoice,
      ),
      'low',
    );
    expect(
      AiService.resolveConfiguredThinkingLevel(
        config: const AiConfig.gemini(thinkingLevel: 'high'),
        type: AiQuestionType.multipleChoice,
        fast: true,
      ),
      'high',
    );
    expect(
      AiService.resolveConfiguredThinkingLevel(
        config: const AiConfig.gemini(thinkingLevel: 'minimal'),
        type: AiQuestionType.multipleChoice,
      ),
      'low',
    );
  });

  test('daily quota is not retried and reports dailyQuota metadata', () async {
    int calls = 0;
    final List<Duration> delays = <Duration>[];
    final AiService service = AiService(
      retryDelay: Duration.zero,
      maxAttempts: 3,
      delayOverride: (Duration duration) {
        delays.add(duration);
        return Duration.zero;
      },
      client: MockClient((http.Request request) async {
        calls++;
        return _quotaResponse('GenerateContentPerDay', retryAfter: '60');
      }),
    );
    await expectLater(
      service.generateText(
        config: _config,
        apiKey: _key,
        prompt: 'hello',
      ),
      throwsA(isA<AiException>()
          .having((AiException e) => e.code, 'code', 'quota')
          .having((AiException e) => e.dailyQuota, 'dailyQuota', isTrue)
          .having((AiException e) => e.perMinuteQuota, 'perMinute', isFalse)),
    );
    expect(calls, 1);
    expect(delays, isEmpty);
  });

  test('per-minute quota waits Retry-After or default 5 seconds and retries',
      () async {
    int calls = 0;
    final List<Duration> delays = <Duration>[];
    final AiService service = AiService(
      retryDelay: Duration.zero,
      maxAttempts: 3,
      delayOverride: (Duration duration) {
        delays.add(duration);
        return Duration.zero;
      },
      client: MockClient((http.Request request) async {
        calls++;
        if (calls == 1) return _quotaResponse('GenerateContentPerMinute');
        return _okText('ok');
      }),
    );
    final String result = await service.generateText(
      config: _config,
      apiKey: _key,
      prompt: 'hello',
    );
    expect(result, 'ok');
    expect(calls, 2);
    expect(delays, <Duration>[const Duration(seconds: 5)]);

    int secondCalls = 0;
    final List<Duration> secondDelays = <Duration>[];
    final AiService withHeader = AiService(
      retryDelay: Duration.zero,
      maxAttempts: 3,
      delayOverride: (Duration duration) {
        secondDelays.add(duration);
        return Duration.zero;
      },
      client: MockClient((http.Request request) async {
        secondCalls++;
        if (secondCalls == 1) {
          return _quotaResponse('GenerateContentPerMinute', retryAfter: '9');
        }
        return _okText('ok');
      }),
    );
    expect(
      await withHeader.generateText(
        config: _config,
        apiKey: _key,
        prompt: 'hello',
      ),
      'ok',
    );
    expect(secondCalls, 2);
    expect(secondDelays, <Duration>[const Duration(seconds: 9)]);
  });

  test('quota body parsing distinguishes daily and per-minute ids', () async {
    final AiService service = AiService(
      retryDelay: Duration.zero,
      maxAttempts: 1,
      client: MockClient((http.Request request) async {
        return _quotaResponse('ReadRequestsPerMinutePerProject');
      }),
    );
    await expectLater(
      service.generateText(
        config: _config,
        apiKey: _key,
        prompt: 'hello',
      ),
      throwsA(isA<AiException>()
          .having((AiException e) => e.perMinuteQuota, 'perMinute', isTrue)
          .having((AiException e) => e.isRateLimited, 'rateLimited', isTrue)),
    );
  });
}
