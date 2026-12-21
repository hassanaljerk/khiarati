import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/core/utils/api_key_mask.dart';
import 'package:khiarati/data/repositories/ai_settings_repository.dart';
import 'package:khiarati/data/services/ai_service.dart';
import 'package:khiarati/domain/entities/ai_config.dart';
import 'package:khiarati/domain/entities/question.dart';
import 'package:khiarati/domain/services/ai_educational_prompts.dart';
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
    expect(
      spec.uri.toString(),
      'https://generativelanguage.googleapis.com/v1beta/models/$kDefaultGeminiModel:generateContent',
    );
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

  test('plain-text Gemini requests omit JSON response mode', () {
    final AiRequestSpec spec = AiService.buildRequest(
      config: const AiConfig.gemini(),
      apiKey: secret,
      prompt: 'Explain this',
      jsonResponse: false,
    );
    final Map<String, Object?> config =
        spec.body['generationConfig']! as Map<String, Object?>;
    expect(config.containsKey('responseMimeType'), isFalse);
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

  test('extracts assistant text from Gemini responses', () {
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

    expect(defaults.model, kDefaultGeminiModel);
    await repo
        .saveConfig(const AiConfig.gemini(model: 'gemini-3.5-flash-lite'));
    final AiConfig loaded = await repo.loadConfig();
    expect(loaded.provider, AiProviderKind.gemini);
    expect(loaded.model, 'gemini-3.5-flash-lite');
    expect(loaded.baseUrl, 'https://generativelanguage.googleapis.com/v1beta');
  });
}
