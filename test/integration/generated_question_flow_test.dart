import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:khiarati/data/database/app_database.dart';
import 'package:khiarati/data/repositories/bank_repository.dart';
import 'package:khiarati/data/repositories/curriculum_repository.dart';
import 'package:khiarati/data/repositories/learning_repository.dart';
import 'package:khiarati/data/repositories/question_repository.dart';
import 'package:khiarati/data/repositories/study_group_repository.dart';
import 'package:khiarati/data/services/ai_service.dart';
import 'package:khiarati/data/services/import_service.dart';
import 'package:khiarati/domain/entities/ai_config.dart';
import 'package:khiarati/domain/entities/question_bank.dart';
import 'package:khiarati/domain/services/generated_questions_parser.dart';
import 'package:khiarati/domain/services/lecture_generation_prompt.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late Directory dir;
  late AppDatabase database;
  late BankRepository banks;
  late QuestionRepository questions;
  late LearningRepository learning;
  late CurriculumRepository curriculum;
  late ImportService importService;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('khiarati_ai_flow');
    database = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: p.join(dir.path, 'ai_flow.db'),
    );
    banks = BankRepository(database);
    questions = QuestionRepository(database);
    learning = LearningRepository(database);
    curriculum = CurriculumRepository(database, questions, learning);
    importService = ImportService(
      database,
      banks,
      questions,
      StudyGroupRepository(database, learning),
      curriculum: curriculum,
    );
  });

  tearDown(() async {
    await database.close();
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  test('direct Gemini flow: validate -> generate Arabic MCQ -> parse -> save',
      () async {
    final int bankId = await banks.create(const QuestionBank(title: 'Biology'));
    const Map<String, Object?> kq2 = <String, Object?>{
      'f': 'KQ2',
      'n': 'الخلية',
      'l': 'ar',
      'q': <Object?>[
        <String, Object?>{
          'i': '1',
          't': 'ما وحدة بناء الكائن الحي؟',
          'o': <String>['الخلية', 'النسيج', 'العضو', 'الجهاز'],
          'a': 'الخلية',
          'e': 'الخلية هي أصغر وحدة بناء في الكائن الحي.',
        },
        <String, Object?>{
          'i': '2',
          't': 'Which organelle produces energy?',
          'o': <String>['Nucleus', 'Mitochondrion', 'Ribosome', 'Vacuole'],
          'a': 'Mitochondrion',
          'e': 'Mitochondria generate most of the cell energy (ATP).',
        },
      ],
    };

    final List<http.Request> requests = <http.Request>[];
    final AiService service = AiService(
      retryDelay: Duration.zero,
      client: MockClient((http.Request request) async {
        requests.add(request);
        if (request.method == 'GET') {
          return http.Response(
            jsonEncode(<String, Object?>{
              'models': <Object?>[
                <String, Object?>{'name': 'models/gemini-3.6-flash'},
              ],
            }),
            200,
            headers: <String, String>{
              'content-type': 'application/json; charset=utf-8',
            },
          );
        }
        final String body = utf8.decode(request.bodyBytes);
        if (body.contains('Reply with exactly one word')) {
          return http.Response(
            jsonEncode(<String, Object?>{
              'candidates': <Object?>[
                <String, Object?>{
                  'content': <String, Object?>{
                    'parts': <Object?>[
                      <String, Object?>{'text': 'OK'},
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
        }
        return http.Response(
          jsonEncode(<String, Object?>{
            'candidates': <Object?>[
              <String, Object?>{
                'content': <String, Object?>{
                  'parts': <Object?>[
                    <String, Object?>{
                      'text': 'thought should be ignored',
                      'thought': true,
                    },
                    <String, Object?>{'text': jsonEncode(kq2)},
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
      }),
    );
    const AiConfig config = AiConfig.gemini(model: 'gemini-3.6-flash');
    const String apiKey = 'test-key-not-real';

    // Check A: API key validation (no model required).
    await service.validateApiKey(config: config, apiKey: apiKey);
    expect(requests.last.method, 'GET');
    expect(requests.last.url.path, '/v1beta/models');

    // Check B: actual generation with the exact selected model.
    final String probe = await service.testModelGeneration(
      config: config,
      apiKey: apiKey,
    );
    expect(probe, 'OK');
    expect(requests.last.url.path,
        '/v1beta/models/gemini-3.6-flash:generateContent');

    // Question generation with a PDF and Arabic prompt.
    final Uint8List pdf = Uint8List.fromList(utf8.encode('%PDF-1.4 fake pdf'));
    final String prompt = LectureGenerationPrompt.build(
      questionCount: 2,
      difficulty: 'medium',
    );
    final String raw = await service.generateQuestions(
      config: config,
      apiKey: apiKey,
      prompt: prompt,
      pdfBytes: pdf,
      pdfFilename: 'الخلية.pdf',
    );
    final http.Request generateRequest = requests.last;
    expect(generateRequest.url.path,
        '/v1beta/models/gemini-3.6-flash:generateContent');
    expect(generateRequest.url.toString(), isNot(contains(apiKey)));
    expect(generateRequest.headers['x-goog-api-key'], apiKey);
    final Map<String, Object?> sent =
        (jsonDecode(utf8.decode(generateRequest.bodyBytes)) as Map)
            .cast<String, Object?>();
    final List<Object?> parts = (((sent['contents'] as List<Object?>).first
        as Map)['parts'] as List<Object?>);
    expect(parts.length, 2);
    final Map<String, Object?> pdfPart =
        ((parts.first as Map)['inlineData'] as Map).cast<String, Object?>();
    expect(pdfPart['mimeType'], 'application/pdf');
    expect(pdfPart['data'], base64Encode(pdf));
    expect(((parts.last as Map)['text'] as String), isNotEmpty);
    final Map<String, Object?> gen =
        (sent['generationConfig'] as Map).cast<String, Object?>();
    expect(gen['responseMimeType'], 'application/json');
    expect(gen['responseJsonSchema'], isA<Map>());
    expect(gen.containsKey('temperature'), isFalse);

    final preview = const GeneratedQuestionsParser().parse(raw);
    expect(preview.canImport, isTrue);
    expect(preview.validCount, 2);
    expect(preview.validQuestions.first.text, 'ما وحدة بناء الكائن الحي؟');
    expect(preview.validQuestions.first.options.first, 'الخلية');
    expect(preview.validQuestions.first.correctAnswerIndex, 0);
    expect(
      preview.validQuestions.last
          .options[preview.validQuestions.last.correctAnswerIndex],
      'Mitochondrion',
    );

    // Review/accept step: save the validated questions into the subject.
    final int lectureId = await importService.saveGeneratedLecture(
      bankId: bankId,
      chapterId: null,
      defaultChapterTitle: 'General',
      lectureTitle: 'الخلية',
      questions: preview.validQuestions,
    );
    final saved = await questions.getByBank(bankId);
    expect(saved.length, 2);
    expect(saved.every((q) => q.lectureId == lectureId), isTrue);
    expect(saved.first.explanation, contains('الخلية'));
    expect(saved.last.correctAnswerText, 'Mitochondrion');
    final tree = await curriculum.curriculumForBank(bankId);
    expect(tree.chapterCount, 1);
    expect(tree.lectureCount, 1);
    expect(tree.chapters.single.lectures.single.questionCount, 2);
  });

  test('malformed model output cannot be saved into a bank', () async {
    const String bad =
        '{"f":"KQ2","n":"Bad","l":"ar","q":[{"i":"1","t":"سؤال","o":["أ"],"a":"أ","e":""}]}';
    final preview = const GeneratedQuestionsParser().parse(bad);
    expect(preview.canImport, isFalse);
    expect(preview.validCount, 0);
    expect(preview.issues, isNotEmpty);
    final int bankId = await banks.create(const QuestionBank(title: 'Empty'));
    expect(await questions.getByBank(bankId), isEmpty);
  });
}
