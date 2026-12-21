import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/core/utils/api_key_mask.dart';
import 'package:khiarati/data/repositories/ai_settings_repository.dart';
import 'package:khiarati/data/services/ai_service.dart';
import 'package:khiarati/domain/entities/ai_config.dart';
import 'package:khiarati/domain/services/lecture_generation_prompt.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  test('Gemini request carries the key only in a header and PDF inline', () {
    final AiRequestSpec spec = AiService.buildRequest(
      config: const AiConfig.gemini(),
      apiKey: secret,
      prompt: 'Generate questions',
      pdfBytes: pdf,
      pdfFilename: 'lecture.pdf',
    );
    expect(spec.uri.toString(),
        'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent');
    expect(spec.uri.toString(), isNot(contains(secret)));
    expect(spec.headers['x-goog-api-key'], secret);
    expect(jsonEncode(spec.body), isNot(contains(secret)));
    final Map<String, Object?> body = spec.body;
    final List<Object?> contents = body['contents']! as List<Object?>;
    final Map<String, Object?> content =
        contents.first! as Map<String, Object?>;
    final List<Object?> parts = content['parts']! as List<Object?>;
    expect(parts.length, 2);
    expect(
        (parts.first! as Map<String, Object?>)['text'], 'Generate questions');
    final Map<String, Object?> inline = (parts[1]!
        as Map<String, Object?>)['inline_data']! as Map<String, Object?>;
    expect(inline['mime_type'], 'application/pdf');
    expect(inline['data'], base64Encode(pdf));
  });

  test('OpenAI-compatible request uses bearer auth and chat completions', () {
    final AiRequestSpec spec = AiService.buildRequest(
      config: const AiConfig(
        provider: AiProviderKind.openAiCompatible,
        model: 'my-model',
        baseUrl: 'https://example.com/v1/',
      ),
      apiKey: secret,
      prompt: 'Generate questions',
      pdfBytes: pdf,
      pdfFilename: 'lecture.pdf',
    );
    expect(spec.uri.toString(), 'https://example.com/v1/chat/completions');
    expect(spec.headers['Authorization'], 'Bearer $secret');
    expect(spec.headers.containsKey('x-goog-api-key'), isFalse);
    expect(spec.body['model'], 'my-model');
    expect(jsonEncode(spec.body), isNot(contains(secret)));
    final List<Object?> messages = spec.body['messages']! as List<Object?>;
    final Map<String, Object?> message =
        messages.first! as Map<String, Object?>;
    final List<Object?> content = message['content']! as List<Object?>;
    expect(content.length, 2);
    final Map<String, Object?> filePart = content[1]! as Map<String, Object?>;
    expect(filePart['type'], 'file');
    final Map<String, Object?> file = filePart['file']! as Map<String, Object?>;
    expect(file['filename'], 'lecture.pdf');
    expect(file['file_data'], startsWith('data:application/pdf;base64,'));
  });

  test('extracts assistant text from Gemini and OpenAI responses', () {
    expect(
      AiService.extractText(AiProviderKind.gemini, <String, Object?>{
        'candidates': <Object?>[
          <String, Object?>{
            'content': <String, Object?>{
              'parts': <Object?>[
                <String, Object?>{'text': '{"f":"KQ2"'},
                <String, Object?>{'text': ',"q":[]}'},
              ],
            },
          },
        ],
      }),
      '{"f":"KQ2","q":[]}',
    );
    expect(
      AiService.extractText(
        AiProviderKind.openAiCompatible,
        <String, Object?>{
          'choices': <Object?>[
            <String, Object?>{
              'message': <String, Object?>{'content': 'OK'},
            },
          ],
        },
      ),
      'OK',
    );
    expect(
      AiService.extractText(
        AiProviderKind.openAiCompatible,
        <String, Object?>{
          'choices': <Object?>[
            <String, Object?>{
              'message': <String, Object?>{
                'content': <Object?>[
                  <String, Object?>{'type': 'text', 'text': 'A'},
                  <String, Object?>{'type': 'text', 'text': 'B'},
                ],
              },
            },
          ],
        },
      ),
      'AB',
    );
    expect(AiService.extractText(AiProviderKind.gemini, 'bad'), '');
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

  test('AI config persists non-secret provider settings', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AiSettingsRepository repo = AiSettingsRepository();
    final AiConfig defaults = await repo.loadConfig();
    expect(defaults.provider, AiProviderKind.gemini);
    expect(defaults.model, isNotEmpty);

    await repo.saveConfig(
      const AiConfig(
        provider: AiProviderKind.openAiCompatible,
        model: 'my-model',
        baseUrl: 'https://example.com/v1',
      ),
    );
    final AiConfig loaded = await repo.loadConfig();
    expect(loaded.provider, AiProviderKind.openAiCompatible);
    expect(loaded.model, 'my-model');
    expect(loaded.baseUrl, 'https://example.com/v1');
  });
}
