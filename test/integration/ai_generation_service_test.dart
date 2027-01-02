import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:khiarati/data/database/app_database.dart';
import 'package:khiarati/data/repositories/ai_generation_operation_repository.dart';
import 'package:khiarati/data/repositories/bank_repository.dart';
import 'package:khiarati/data/repositories/flashcard_repository.dart';
import 'package:khiarati/data/repositories/question_repository.dart';
import 'package:khiarati/data/services/ai_generation_service.dart';
import 'package:khiarati/data/services/ai_service.dart';
import 'package:khiarati/domain/entities/ai_config.dart';
import 'package:khiarati/domain/entities/ai_generation_operation.dart';
import 'package:khiarati/domain/entities/ai_generation_progress.dart';
import 'package:khiarati/domain/entities/ai_generation_request.dart';
import 'package:khiarati/domain/entities/ai_question_type.dart';
import 'package:khiarati/domain/entities/flashcard.dart';
import 'package:khiarati/domain/entities/material.dart';
import 'package:khiarati/domain/entities/question.dart';
import 'package:khiarati/domain/entities/question_bank.dart';
import 'package:khiarati/domain/entities/question_difficulty.dart';
import 'package:khiarati/domain/entities/question_type.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

http.Response _gemini(
  String text, {
  Map<String, Object?>? usageMetadata,
}) {
  return http.Response(
    jsonEncode(<String, Object?>{
      if (usageMetadata != null) 'usageMetadata': usageMetadata,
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

int _batchSizeOf(String prompt) {
  final RegExpMatch? match =
      RegExp(r'Questions requested in this batch: (\d+)').firstMatch(prompt);
  return int.parse(match?.group(1) ?? '1');
}

Map<String, Object?> _mcq(int index) => <String, Object?>{
      'question': 'Explain concept$index within system$index?',
      'options': <String>[
        'Alpha $index',
        'Bravo $index',
        'Gamma $index',
        'Delta $index',
      ],
      'correct_answer': 'Alpha $index',
      'explanation': 'Explanation for concept $index.',
      'learning_objective': 'Objective $index',
    };

Map<String, Object?> _typeQuestion(AiQuestionType type, int index) {
  switch (type) {
    case AiQuestionType.multipleChoice:
      return _mcq(index);
    case AiQuestionType.trueFalse:
      return <String, Object?>{
        'question': 'Statement $index is correct.',
        'correct_answer': 'True',
        'explanation': 'Source confirms statement $index.',
        'learning_objective': 'Objective $index',
      };
    case AiQuestionType.fillBlank:
      return <String, Object?>{
        'question': 'The unit number $index is the ______.',
        'correct_answer': 'cell$index',
        'accepted_answers': <String>['the cell$index'],
        'learning_objective': 'Objective $index',
      };
    case AiQuestionType.questionAnswer:
      return <String, Object?>{
        'question': 'What is fact $index?',
        'correct_answer': 'Answer $index',
        'learning_objective': 'Objective $index',
      };
    case AiQuestionType.translationWriting:
      return <String, Object?>{
        'question': 'Extract the literal English term $index.',
        'source_language': 'ar',
        'target_language': 'en',
        'correct_answer': 'cell',
        'accepted_answers': <String>['cell'],
        'learning_objective': 'Objective $index',
      };
    case AiQuestionType.definitions:
      return <String, Object?>{
        'question': 'Define the term from the source ($index).',
        'term': 'cell',
        'correct_answer': 'Definition $index',
        'learning_objective': 'Objective $index',
      };
    case AiQuestionType.understandingAnalysis:
      return <String, Object?>{
        'question': 'Analyze idea $index.',
        'correct_answer': 'Analysis $index',
        'explanation': 'Grounded explanation $index.',
        'learning_objective': 'Objective $index',
      };
  }
}

String _batchJson(List<Map<String, Object?>> questions) =>
    jsonEncode(<String, Object?>{'questions': questions});

void main() {
  sqfliteFfiInit();

  late Directory dir;
  late AppDatabase database;
  late BankRepository banks;
  late QuestionRepository questions;
  late AiGenerationOperationRepository operations;
  const AiConfig config = AiConfig.gemini();

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('khiarati_ai_gen');
    database = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: p.join(dir.path, 'ai_gen.db'),
    );
    banks = BankRepository(database);
    questions = QuestionRepository(database);
    operations = AiGenerationOperationRepository(database);
  });

  tearDown(() async {
    await database.close();
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  AiGenerationService serviceWith(MockClient client) {
    return AiGenerationService(
      database: database,
      banks: banks,
      questions: questions,
      operations: operations,
      ai: AiService(client: client, retryDelay: Duration.zero),
      sourceDirectory: p.join(dir.path, 'sources'),
    );
  }

  AiGenerationRequest request({
    int? materialId,
    String materialTitle = 'Biology',
    AiQuestionType type = AiQuestionType.multipleChoice,
    int count = 5,
    String source = 'The cell is the basic unit of life.',
  }) {
    return AiGenerationRequest(
      materialId: materialId,
      materialTitle: materialTitle,
      questionType: type,
      questionCount: count,
      difficulty: QuestionDifficulty.medium,
      outputLanguage: 'en',
      lectureTitle: 'Lecture 1',
      sourceKind: 'text',
      sourceText: source,
      pipelineMode: 'batch',
    );
  }

  test('prepare auto-creates material and single-type bank and reuses them',
      () async {
    int counter = 0;
    final AiGenerationService service = serviceWith(
      MockClient((http.Request req) async {
        final int size = _batchSizeOf(_promptOf(req));
        return _gemini(
          _batchJson(<Map<String, Object?>>[
            for (int i = 0; i < size; i++) _mcq(++counter),
          ]),
        );
      }),
    );

    final AiGenerationOperation first =
        await service.prepare(request(count: 3), config: config);
    final List<dynamic> materials = await banks.materials();
    expect(materials.length, 1);
    expect(materials.single.material.title, 'Biology');
    expect(materials.single.bankCount, 1);
    final QuestionBank? bank = await banks.getById(first.bankId!);
    expect(bank!.materialId, first.materialId);
    expect(bank.questionType, AiQuestionType.multipleChoice);

    // A second request for the same material/type while the first is running
    // is refused (duplicate request prevention).
    await expectLater(
      service.prepare(request(materialId: first.materialId, count: 3),
          config: config),
      throwsA(isA<AiGenerationException>().having(
        (AiGenerationException e) => e.code,
        'code',
        'alreadyRunning',
      )),
    );

    final AiGenerationOperation done = await service.run(
      operation: first,
      config: config,
      apiKey: 'test-key',
    );
    expect(done.status, AiGenerationStatus.completed);
    expect(done.generatedCount, 3);

    // Same material + same type reuses the bank; another type creates another
    // single-type bank under the same material.
    final AiGenerationOperation second = await service.prepare(
        request(materialId: first.materialId, count: 1),
        config: config);
    expect(second.bankId, first.bankId);
    await service.run(operation: second, config: config, apiKey: 'test-key');

    final AiGenerationOperation otherType = await service.prepare(
      request(
        materialId: first.materialId,
        type: AiQuestionType.questionAnswer,
        count: 1,
      ),
      config: config,
    );
    expect(otherType.bankId, isNot(first.bankId));
    final QuestionBank otherBank = (await banks.getById(otherType.bankId!))!;
    expect(otherBank.materialId, first.materialId);
    expect(otherBank.questionType, AiQuestionType.questionAnswer);
    expect((await banks.materials()).single.bankCount, 2);
  });

  test('large counts are generated in batches and saved incrementally',
      () async {
    int counter = 0;
    final List<String> prompts = <String>[];
    final AiGenerationService service = serviceWith(
      MockClient((http.Request req) async {
        final String prompt = _promptOf(req);
        prompts.add(prompt);
        final int size = _batchSizeOf(prompt);
        return _gemini(
          _batchJson(<Map<String, Object?>>[
            for (int i = 0; i < size; i++) _mcq(++counter),
          ]),
        );
      }),
    );
    final AiGenerationOperation prepared =
        await service.prepare(request(count: 25), config: config);
    final List<AiGenerationStage> stages = <AiGenerationStage>[];
    final AiGenerationOperation done = await service.run(
      operation: prepared,
      config: config,
      apiKey: 'test-key',
      onUpdate: (AiGenerationOperation op) => stages.add(op.stage),
    );
    expect(done.status, AiGenerationStatus.completed);
    expect(done.generatedCount, 25);
    expect(done.completedBatches, 3);
    expect(done.requestedCount, 25);
    expect(done.model, config.model);
    expect(prompts.length, 3);
    expect(prompts.first, contains('Questions requested in this batch: 10'));
    expect(prompts.last, contains('Questions requested in this batch: 5'));
    expect(stages, contains(AiGenerationStage.generatingQuestions));
    expect(stages, contains(AiGenerationStage.validatingQuestions));
    expect(stages, contains(AiGenerationStage.savingBank));
    expect(stages.last, AiGenerationStage.completed);
    expect((await questions.getByBank(done.bankId!)).length, 25);
    final AiGenerationOperation? stored = await operations.byId(done.id);
    expect(stored!.generatedCount, 25);
    expect(stored.completedBatches, 3);
  });

  test('duplicate prevention works within a batch, across sessions and banks',
      () async {
    int counter = 0;
    final List<String> prompts = <String>[];
    final AiGenerationService service = serviceWith(
      MockClient((http.Request req) async {
        final String prompt = _promptOf(req);
        prompts.add(prompt);
        final int size = _batchSizeOf(prompt);
        return _gemini(
          _batchJson(<Map<String, Object?>>[
            for (int i = 0; i < size; i++) _mcq(++counter),
          ]),
        );
      }),
    );

    final AiGenerationOperation first =
        await service.prepare(request(count: 3), config: config);
    await service.run(operation: first, config: config, apiKey: 'test-key');
    expect((await questions.getByBank(first.bankId!)).length, 3);

    // Second session: return two exact duplicates of saved questions plus one
    // new question, then the remaining new questions on the next batch.
    int session = 0;
    final List<Map<String, Object?>> existing = <Map<String, Object?>>[
      _mcq(1),
      _mcq(2),
    ];
    final AiGenerationService duplicateService = serviceWith(
      MockClient((http.Request req) async {
        final String prompt = _promptOf(req);
        prompts.add(prompt);
        final int size = _batchSizeOf(prompt);
        session++;
        if (session == 1) {
          return _gemini(
            _batchJson(<Map<String, Object?>>[
              ...existing,
              _mcq(++counter),
            ]),
          );
        }
        return _gemini(
          _batchJson(<Map<String, Object?>>[
            for (int i = 0; i < size; i++) _mcq(++counter),
          ]),
        );
      }),
    );
    final AiGenerationOperation second = await duplicateService.prepare(
      request(materialId: first.materialId, count: 3),
      config: config,
    );
    final AiGenerationOperation done = await duplicateService.run(
      operation: second,
      config: config,
      apiKey: 'test-key',
    );
    expect(done.status, AiGenerationStatus.completed);
    expect(done.generatedCount, 3);
    expect(done.rejectedDuplicates, 2);
    expect(done.bankId, first.bankId);
    expect((await questions.getByBank(first.bankId!)).length, 6);
    // The prompt lists previously tested objectives so the model prioritizes
    // uncovered material.
    expect(prompts.last, contains('Previously tested objectives'));
    expect(prompts.last, contains('Objective 1'));

    // Cross-bank under the same material: the same question/answer returned
    // for another question type is rejected.
    int crossCounter = 100;
    int crossCalls = 0;
    final AiGenerationService crossService = serviceWith(
      MockClient((http.Request req) async {
        final String prompt = _promptOf(req);
        final int size = _batchSizeOf(prompt);
        final bool firstCall = crossCalls++ == 0;
        return _gemini(
          _batchJson(<Map<String, Object?>>[
            if (firstCall) _mcq(1),
            for (int i = 0; i < size; i++)
              <String, Object?>{
                'question': 'What is fact ${++crossCounter}?',
                'correct_answer': 'Answer $crossCounter',
                'learning_objective': 'Objective $crossCounter',
              },
          ]),
        );
      }),
    );
    final AiGenerationOperation cross = await crossService.prepare(
      request(
        materialId: first.materialId,
        type: AiQuestionType.questionAnswer,
        count: 1,
      ),
      config: config,
    );
    final AiGenerationOperation crossDone = await crossService.run(
      operation: cross,
      config: config,
      apiKey: 'test-key',
    );
    expect(crossDone.status, AiGenerationStatus.completed);
    expect(crossDone.rejectedDuplicates, greaterThanOrEqualTo(1));
    expect(crossDone.generatedCount, 1);
    final List<Question> otherBank =
        await questions.getByBank(crossDone.bankId!);
    expect(otherBank.length, 1);
    expect(otherBank.single.type, QuestionType.questionAnswer);
  });

  test('all seven question types are parsed, validated and stored', () async {
    for (final AiQuestionType type in AiQuestionType.values) {
      int counter = 0;
      final AiGenerationService service = serviceWith(
        MockClient((http.Request req) async {
          return _gemini(
            _batchJson(<Map<String, Object?>>[
              _typeQuestion(type, ++counter),
            ]),
          );
        }),
      );
      final AiGenerationOperation op = await service.prepare(
        request(
          materialTitle: 'Material ${type.name}',
          type: type,
          count: 1,
        ),
        config: config,
      );
      final AiGenerationOperation done = await service.run(
        operation: op,
        config: config,
        apiKey: 'test-key',
      );
      expect(done.status, AiGenerationStatus.completed, reason: type.name);
      expect(done.generatedCount, 1, reason: type.name);
      final List<Question> stored = await questions.getByBank(done.bankId!);
      expect(stored.length, 1, reason: type.name);
      final Question q = stored.single;
      expect(q.type, type.storedType, reason: type.name);
      expect(q.answerText, isNotEmpty, reason: type.name);
      if (type == AiQuestionType.multipleChoice) {
        expect(q.options.length, 4);
        expect(q.correctAnswerText, 'Alpha 1');
      } else if (type == AiQuestionType.trueFalse) {
        expect(q.options.map((QuestionOption o) => o.text),
            <String>['True', 'False']);
        expect(q.correctAnswerText, 'True');
      } else {
        expect(q.options, isEmpty, reason: type.name);
      }
      final QuestionBank bank = (await banks.getById(done.bankId!))!;
      expect(bank.questionType, type, reason: type.name);
      expect(bank.materialId, done.materialId, reason: type.name);
    }
  });

  test(
      'failed batches keep saved results and resume completes without duplicates',
      () async {
    int counter = 0;
    bool failSecond = true;
    final AiGenerationService service = serviceWith(
      MockClient((http.Request req) async {
        final String prompt = _promptOf(req);
        final int size = _batchSizeOf(prompt);
        if (failSecond && counter >= 10) {
          return http.Response('server unavailable', 503);
        }
        return _gemini(
          _batchJson(<Map<String, Object?>>[
            for (int i = 0; i < size; i++) _mcq(++counter),
          ]),
        );
      }),
    );
    final AiGenerationOperation prepared =
        await service.prepare(request(count: 25), config: config);
    final AiGenerationOperation failed = await service.run(
      operation: prepared,
      config: config,
      apiKey: 'test-key',
    );
    expect(failed.status, AiGenerationStatus.failed);
    expect(failed.errorCode, 'server');
    expect(failed.generatedCount, 10);
    expect(failed.completedBatches, 1);
    expect((await questions.getByBank(failed.bankId!)).length, 10);

    failSecond = false;
    final AiGenerationOperation resumed = await service.resume(
      operationId: failed.id,
      config: config,
      apiKey: 'test-key',
    );
    expect(resumed.status, AiGenerationStatus.completed);
    expect(resumed.generatedCount, 25);
    final List<Question> stored = await questions.getByBank(resumed.bankId!);
    expect(stored.length, 25);
    expect(
      stored.map((Question q) => q.dedupeKey).toSet().length,
      25,
    );
    expect(
      stored.map((Question q) => q.text).toSet().length,
      25,
    );
  });

  test('stop pauses after a saved batch and resume completes incrementally',
      () async {
    int counter = 0;
    final List<String> prompts = <String>[];
    final AiGenerationService service = serviceWith(
      MockClient((http.Request req) async {
        final String prompt = _promptOf(req);
        prompts.add(prompt);
        final int size = _batchSizeOf(prompt);
        return _gemini(
          _batchJson(<Map<String, Object?>>[
            for (int i = 0; i < size; i++) _mcq(++counter),
          ]),
        );
      }),
    );
    final AiGenerationOperation prepared =
        await service.prepare(request(count: 25), config: config);
    final AiGenerationOperation paused = await service.run(
      operation: prepared,
      config: config,
      apiKey: 'test-key',
      onUpdate: (AiGenerationOperation op) {
        if (op.completedBatches == 1 &&
            op.status == AiGenerationStatus.running) {
          service.requestStop(op.id);
        }
      },
    );
    expect(paused.status, AiGenerationStatus.paused);
    expect(paused.generatedCount, 10);
    expect(paused.completedBatches, 1);
    expect((await questions.getByBank(paused.bankId!)).length, 10);
    expect(prompts.first, contains('Questions requested in this batch: 10'));

    final AiGenerationOperation resumed = await service.resume(
      operationId: paused.id,
      config: config,
      apiKey: 'test-key',
    );
    expect(resumed.status, AiGenerationStatus.completed);
    expect(resumed.generatedCount, 25);
    expect((await questions.getByBank(resumed.bankId!)).length, 25);
    final List<int> batchSizes = prompts.map(_batchSizeOf).toList();
    expect(batchSizes.every((int size) => size <= 10), isTrue);
    expect(batchSizes.fold<int>(0, (int sum, int size) => sum + size), 25);
  });

  test('network timeout is reported as a failed operation, not endless loading',
      () async {
    final AiGenerationService service = serviceWith(
      MockClient((http.Request req) async {
        throw TimeoutException('simulated timeout');
      }),
    );
    final AiGenerationOperation prepared =
        await service.prepare(request(count: 2), config: config);
    final AiGenerationOperation failed = await service.run(
      operation: prepared,
      config: config,
      apiKey: 'test-key',
    );
    expect(failed.status, AiGenerationStatus.failed);
    expect(failed.errorCode, 'network');
    expect(failed.generatedCount, 0);
    expect((await questions.getByBank(failed.bankId!)).isEmpty, isTrue);
  });
  test('AI flashcards use a flashcard collection bank and dedupe across runs',
      () async {
    int counter = 0;
    int session = 0;
    final AiGenerationService service = serviceWith(
      MockClient((http.Request req) async {
        final String prompt = _promptOf(req);
        final int size = RegExp(r'Cards requested in this batch: (\d+)')
                    .firstMatch(prompt)
                    ?.group(1) !=
                null
            ? int.parse(RegExp(r'Cards requested in this batch: (\d+)')
                .firstMatch(prompt)!
                .group(1)!)
            : 1;
        session++;
        final List<Map<String, Object?>> cards = <Map<String, Object?>>[];
        if (session == 2) {
          cards.add(<String, Object?>{
            'front': 'Card concept 1?',
            'back': 'Answer 1',
            'learning_objective': 'Objective 1',
          });
        }
        for (int i = 0; i < size; i++) {
          counter++;
          cards.add(<String, Object?>{
            'front': 'Card concept $counter?',
            'back': 'Answer $counter',
            'explanation': 'Explanation $counter',
            'learning_objective': 'Objective $counter',
          });
        }
        return _gemini(jsonEncode(<String, Object?>{'cards': cards}));
      }),
    );
    const AiGenerationRequest flashRequest = AiGenerationRequest(
      materialId: null,
      materialTitle: 'Biology',
      questionType: AiQuestionType.multipleChoice,
      questionCount: 2,
      difficulty: QuestionDifficulty.medium,
      outputLanguage: 'en',
      lectureTitle: 'Flashcards',
      sourceKind: 'text',
      sourceText: 'The cell is the basic unit of life.',
      resourceKind: 'flashcards',
      pipelineMode: 'batch',
    );
    final AiGenerationOperation first =
        await service.prepare(flashRequest, config: config);
    final QuestionBank firstBank = (await banks.getById(first.bankId!))!;
    expect(firstBank.resourceKind, 'flashcards');
    expect(first.resourceKind, 'flashcards');
    final AiGenerationOperation done = await service.run(
      operation: first,
      config: config,
      apiKey: 'test-key',
    );
    expect(
      done.status,
      AiGenerationStatus.completed,
      reason: '${done.errorCode}: ${done.errorDetail}',
    );
    expect(done.generatedCount, 2);
    final List<FlashcardView> cards =
        await FlashcardRepository(database).allForBank(done.bankId!);
    expect(cards.length, 2);

    final AiGenerationOperation second = await service.prepare(
      AiGenerationRequest(
        materialId: done.materialId,
        materialTitle: 'Biology',
        questionType: AiQuestionType.multipleChoice,
        questionCount: 1,
        difficulty: QuestionDifficulty.medium,
        outputLanguage: 'en',
        lectureTitle: 'Flashcards',
        sourceKind: 'text',
        sourceText: 'The cell is the basic unit of life.',
        resourceKind: 'flashcards',
        pipelineMode: 'batch',
      ),
      config: config,
    );
    expect(second.bankId, done.bankId);
    final AiGenerationOperation secondDone = await service.run(
      operation: second,
      config: config,
      apiKey: 'test-key',
    );
    expect(secondDone.status, AiGenerationStatus.completed);
    expect(secondDone.rejectedDuplicates, 1);
    expect(secondDone.generatedCount, 1);
    expect(
      (await FlashcardRepository(database).allForBank(done.bankId!)).length,
      3,
    );
  });

  test('workspace material source persists additively', () async {
    final int id = await banks.createMaterial(
      const StudyMaterial(title: 'Physics'),
    );
    await banks.updateMaterialSource(
      id,
      kind: 'text',
      text: 'Newton laws of motion.',
    );
    final StudyMaterial? material = await banks.materialById(id);
    expect(material!.sourceKind, 'text');
    expect(material.sourceText, contains('Newton'));
    await banks.updateMaterialSource(
      id,
      kind: 'pdf',
      fileName: 'physics.pdf',
      filePath: '/tmp/physics.pdf',
    );
    final StudyMaterial? updated = await banks.materialById(id);
    expect(updated!.sourceKind, 'pdf');
    expect(updated.sourceFileName, 'physics.pdf');
    expect(updated.sourceFilePath, '/tmp/physics.pdf');
  });

  test('within-batch MCQ duplicates are rejected before saving', () async {
    final AiGenerationService service = serviceWith(
      MockClient((http.Request req) async {
        return _gemini(
          _batchJson(<Map<String, Object?>>[
            _mcq(1),
            _mcq(1),
            _mcq(2),
            _mcq(3),
          ]),
        );
      }),
    );
    final AiGenerationOperation prepared =
        await service.prepare(request(count: 3), config: config);
    final AiGenerationOperation done = await service.run(
      operation: prepared,
      config: config,
      apiKey: 'test-key',
    );
    expect(done.status, AiGenerationStatus.completed);
    expect(done.generatedCount, 3);
    expect(done.rejectedDuplicates, 1);
    final List<Question> stored = await questions.getByBank(done.bankId!);
    expect(stored.length, 3);
    expect(stored.map((Question q) => q.text).toSet().length, 3);
  });

  test(
      'insufficient source completes with partial results, not fabricated ones',
      () async {
    int calls = 0;
    final AiGenerationService service = serviceWith(
      MockClient((http.Request req) async {
        calls++;
        if (calls == 1) {
          return _gemini(
            _batchJson(<Map<String, Object?>>[_mcq(1)]),
          );
        }
        return _gemini(_batchJson(const <Map<String, Object?>>[]));
      }),
    );
    final AiGenerationOperation prepared =
        await service.prepare(request(count: 5), config: config);
    final AiGenerationOperation done = await service.run(
      operation: prepared,
      config: config,
      apiKey: 'test-key',
    );
    expect(done.status, AiGenerationStatus.completed);
    expect(done.generatedCount, 1);
    expect(done.completedBatches, 1);
    expect(done.errorDetail, contains('source supported 1 of 5'));
    expect(calls, 2);
    final List<Question> stored = await questions.getByBank(done.bankId!);
    expect(stored.length, 1);
    expect(stored.single.text, contains('concept1'));
  });

  test(
      'fewer available English terms than requested save all valid terms and complete',
      () async {
    int calls = 0;
    Map<String, Object?> termRow(String term, String objective) =>
        <String, Object?>{
          'question': 'What is the English term for $objective?',
          'source_language': 'ar',
          'target_language': 'en',
          'correct_answer': term,
          'accepted_answers': <String>[term],
          'learning_objective': objective,
        };
    final AiGenerationService service = serviceWith(
      MockClient((http.Request req) async {
        calls++;
        if (calls == 1) {
          return _gemini(
            _batchJson(<Map<String, Object?>>[
              termRow('Cell Membrane', 'membrane term'),
              termRow('DNA Replication', 'replication term'),
            ]),
          );
        }
        return _gemini(_batchJson(const <Map<String, Object?>>[]));
      }),
    );
    final AiGenerationOperation prepared = await service.prepare(
      request(
        type: AiQuestionType.translationWriting,
        count: 5,
        source: 'تستخدم الخلية Cell Membrane و DNA Replication في الحياة.',
      ),
      config: config,
    );
    final AiGenerationOperation done = await service.run(
      operation: prepared,
      config: config,
      apiKey: 'test-key',
    );
    expect(done.status, AiGenerationStatus.completed);
    expect(done.errorCode, isEmpty);
    expect(done.generatedCount, 2);
    expect(done.errorDetail, contains('source supported 2 of 5'));
    expect(calls, 2);
    final List<Question> stored = await questions.getByBank(done.bankId!);
    expect(stored, hasLength(2));
    expect(
      stored.map((Question q) => q.answerText).toSet(),
      <String>{'Cell Membrane', 'DNA Replication'},
    );
  });

  test(
      'pause during an in-flight batch request saves its rows and resume finishes remaining',
      () async {
    int calls = 0;
    int counter = 0;
    String? operationId;
    late AiGenerationService service;
    final MockClient client = MockClient((http.Request req) async {
      calls++;
      final int size = _batchSizeOf(_promptOf(req));
      if (calls == 1) {
        service.requestStop(operationId!);
        return _gemini(_batchJson(<Map<String, Object?>>[
          _mcq(++counter),
          _mcq(++counter),
        ]));
      }
      return _gemini(_batchJson(<Map<String, Object?>>[
        for (int i = 0; i < size; i++) _mcq(++counter),
      ]));
    });
    service = serviceWith(client);
    final AiGenerationOperation prepared =
        await service.prepare(request(count: 5), config: config);
    operationId = prepared.id;
    final AiGenerationOperation paused = await service.run(
      operation: prepared,
      config: config,
      apiKey: 'test-key',
    );
    expect(paused.status, AiGenerationStatus.paused);
    expect(paused.generatedCount, 2);
    expect(calls, 1);
    expect(await questions.getByBank(prepared.bankId!), hasLength(2));

    final AiGenerationOperation resumed = await service.resume(
      operationId: paused.id,
      config: config,
      apiKey: 'test-key',
    );
    expect(resumed.status, AiGenerationStatus.completed);
    expect(resumed.generatedCount, 5);
    expect(calls, 2);
    final List<Question> stored = await questions.getByBank(prepared.bankId!);
    expect(stored, hasLength(5));
    expect(stored.map((Question q) => q.text).toSet(), hasLength(5));
  });

  test('Arabic PDF source keeps source language and unknown bank metadata',
      () async {
    final List<String> prompts = <String>[];
    final AiGenerationService service = serviceWith(
      MockClient((http.Request req) async {
        prompts.add(_promptOf(req));
        return _gemini(
          _batchJson(<Map<String, Object?>>[_mcq(1)]),
        );
      }),
    );
    final Uint8List arabicPdf = Uint8List.fromList(
      utf8.encode('%PDF-1.4\nArabic source: الخلية وحدة بناء الكائن الحي.'),
    );
    final AiGenerationOperation prepared = await service.prepare(
      AiGenerationRequest(
        materialId: null,
        materialTitle: 'Arabic PDF material',
        questionType: AiQuestionType.multipleChoice,
        questionCount: 1,
        difficulty: QuestionDifficulty.medium,
        outputLanguage: 'source',
        lectureTitle: 'الخلية',
        sourceKind: 'pdf',
        sourceText: '',
        pdfBytes: arabicPdf,
        pdfFilename: 'الخلية.pdf',
        pipelineMode: 'batch',
      ),
      config: config,
    );
    expect(prepared.outputLanguage, 'source');
    final QuestionBank bank = (await banks.getById(prepared.bankId!))!;
    expect(bank.language, 'unknown');
    expect(bank.language, isNot('en'));

    final AiGenerationOperation done = await service.run(
      operation: prepared,
      config: config,
      apiKey: 'test-key',
    );
    expect(done.status, AiGenerationStatus.completed);
    expect(done.generatedCount, 1);
    expect(prompts, hasLength(1));
    expect(prompts.single, contains('Source language metadata may be unknown'));
    expect(prompts.single, contains('follow that source language'));
    expect(prompts.single, contains('Never default to English'));
    expect((await questions.getByBank(done.bankId!)).length, 1);
  });

  test('malformed MCQ responses fail safely without saving questions',
      () async {
    final AiGenerationService service = serviceWith(
      MockClient((http.Request req) async => _gemini('not json')),
    );
    final AiGenerationOperation prepared =
        await service.prepare(request(count: 1), config: config);
    final AiGenerationOperation failed = await service.run(
      operation: prepared,
      config: config,
      apiKey: 'test-key',
    );
    expect(failed.status, AiGenerationStatus.failed);
    expect(failed.errorCode, 'invalidResponse');
    expect(failed.generatedCount, 0);
    expect((await questions.getByBank(failed.bankId!)).isEmpty, isTrue);
  });

  test('multi-page text is generated page-by-page without mixing page content',
      () async {
    int counter = 0;
    final List<String> prompts = <String>[];
    final AiGenerationService service = serviceWith(
      MockClient((http.Request req) async {
        final String prompt = _promptOf(req);
        prompts.add(prompt);
        return _gemini(
          _batchJson(<Map<String, Object?>>[_mcq(++counter)]),
        );
      }),
    );
    final AiGenerationOperation prepared = await service.prepare(
      request(
        count: 2,
        source: 'Alpha source page one.\fBeta source page two.',
      ),
      config: config,
    );
    final List<AiGenerationOperation> updates = <AiGenerationOperation>[];
    final AiGenerationOperation done = await service.run(
      operation: prepared,
      config: config,
      apiKey: 'test-key',
      onUpdate: updates.add,
    );
    expect(done.status, AiGenerationStatus.completed);
    expect(done.generatedCount, 2);
    expect(done.totalPages, 2);
    expect(done.completedPages, 2);
    expect(done.skippedPages, 0);
    expect(done.failedPages, 0);
    expect(
        updates.any((AiGenerationOperation op) => op.totalPages == 2), isTrue);
    expect(prompts.length, 2);
    expect(prompts[0], contains('Alpha source page one.'));
    expect(prompts[0], isNot(contains('Beta source page two.')));
    expect(prompts[1], contains('Beta source page two.'));
    expect(prompts[1], isNot(contains('Alpha source page one.')));
    final List<Question> stored = await questions.getByBank(done.bankId!);
    expect(stored.length, 2);
    expect(stored[0].externalId, contains('-p1-'));
    expect(stored[1].externalId, contains('-p2-'));
    final Directory pageDir = Directory(p.join(dir.path, 'ai_pages'));
    expect(pageDir.existsSync(), isTrue);
    expect(
      pageDir
          .listSync()
          .whereType<File>()
          .where((File f) => f.path.endsWith('.json'))
          .length,
      2,
    );
  });

  test('operation metrics record requests, tokens, timing and rejected reasons',
      () async {
    Map<String, Object?>? capturedBody;
    final AiGenerationService service = serviceWith(
      MockClient((http.Request req) async {
        capturedBody = (jsonDecode(utf8.decode(req.bodyBytes)) as Map)
            .cast<String, Object?>();
        return _gemini(
          _batchJson(<Map<String, Object?>>[_mcq(1), _mcq(1)]),
          usageMetadata: <String, Object?>{
            'promptTokenCount': 100,
            'candidatesTokenCount': 20,
            'thoughtsTokenCount': 5,
            'cachedContentTokenCount': 40,
          },
        );
      }),
    );
    final AiGenerationOperation prepared =
        await service.prepare(request(count: 1), config: config);
    final AiGenerationOperation done = await service.run(
      operation: prepared,
      config: config,
      apiKey: 'test-key',
    );
    expect(done.status, AiGenerationStatus.completed);
    expect(done.generatedCount, 1);
    expect(done.requestCount, 1);
    expect(done.inputTokens, 100);
    expect(done.outputTokens, 20);
    expect(done.thinkingTokens, 5);
    expect(done.cachedTokens, 40);
    expect(done.rejectedDuplicates, 1);
    expect(done.rejectedReasons['duplicate'], 1);
    expect(done.timeToFirstQuestionMs, greaterThanOrEqualTo(0));
    expect(done.totalTimeMs, greaterThanOrEqualTo(done.timeToFirstQuestionMs));
    final Map<String, Object?> generationConfig =
        (capturedBody!['generationConfig']! as Map).cast<String, Object?>();
    expect(
      (generationConfig['thinkingConfig']! as Map)['thinkingLevel'],
      'LOW',
    );

    final AiGenerationOperation? stored = await operations.byId(done.id);
    expect(stored, isNotNull);
    expect(stored!.requestCount, 1);
    expect(stored.inputTokens, 100);
    expect(stored.outputTokens, 20);
    expect(stored.thinkingTokens, 5);
    expect(stored.cachedTokens, 40);
    expect(stored.rejectedReasons['duplicate'], 1);
  });

  test('timeToFirstQuestionMs includes baseTotalTimeMs after resume', () async {
    final AiGenerationService service = serviceWith(
      MockClient((http.Request req) async {
        return _gemini(
          _batchJson(<Map<String, Object?>>[_mcq(1)]),
        );
      }),
    );
    final AiGenerationOperation prepared =
        await service.prepare(request(count: 1), config: config);
    final AiGenerationOperation paused = prepared.copyWith(
      status: AiGenerationStatus.paused,
      totalTimeMs: 1200,
      generatedCount: 0,
    );
    await operations.update(paused);
    final AiGenerationOperation done = await service.resume(
      operationId: paused.id,
      config: config,
      apiKey: 'test-key',
    );
    expect(done.status, AiGenerationStatus.completed);
    expect(done.generatedCount, 1);
    expect(done.timeToFirstQuestionMs, greaterThanOrEqualTo(1200));
  });

  test(
      'timeToFirstQuestionMs is not computed for old operations with saved questions',
      () async {
    final AiGenerationService service = serviceWith(
      MockClient((http.Request req) async {
        return _gemini(
          _batchJson(<Map<String, Object?>>[_mcq(2)]),
        );
      }),
    );
    final AiGenerationOperation prepared =
        await service.prepare(request(count: 2), config: config);
    final AiGenerationOperation paused = prepared.copyWith(
      status: AiGenerationStatus.paused,
      totalTimeMs: 500,
      generatedCount: 1,
      timeToFirstQuestionMs: 0,
    );
    await operations.update(paused);
    final AiGenerationOperation done = await service.resume(
      operationId: paused.id,
      config: config,
      apiKey: 'test-key',
    );
    expect(done.status, AiGenerationStatus.completed);
    expect(done.generatedCount, 2);
    expect(done.timeToFirstQuestionMs, 0);
  });

  test('service sends medium thinking level for understanding analysis',
      () async {
    Map<String, Object?>? capturedBody;
    final AiGenerationService service = serviceWith(
      MockClient((http.Request req) async {
        capturedBody = (jsonDecode(utf8.decode(req.bodyBytes)) as Map)
            .cast<String, Object?>();
        return _gemini(
          _batchJson(<Map<String, Object?>>[
            <String, Object?>{
              'question': 'Why is the cell considered the basic unit of life?',
              'correct_answer':
                  'Because all living organisms are made of cells.',
              'explanation': 'The source states this directly.',
              'learning_objective': 'Explain cell importance',
            },
          ]),
        );
      }),
    );
    final AiGenerationOperation prepared = await service.prepare(
      request(type: AiQuestionType.understandingAnalysis, count: 1),
      config: config,
    );
    final AiGenerationOperation done = await service.run(
      operation: prepared,
      config: config,
      apiKey: 'test-key',
    );
    expect(done.status, AiGenerationStatus.completed);
    final Map<String, Object?> generationConfig =
        (capturedBody!['generationConfig']! as Map).cast<String, Object?>();
    expect(
      (generationConfig['thinkingConfig']! as Map)['thinkingLevel'],
      'MEDIUM',
    );
  });

  test(
      'cancelling a stopped operation preserves saved questions and clears incomplete list',
      () async {
    final AiGenerationService service = serviceWith(
      MockClient((http.Request req) async {
        return _gemini(
          _batchJson(<Map<String, Object?>>[_mcq(1)]),
        );
      }),
    );
    final AiGenerationOperation prepared =
        await service.prepare(request(count: 1), config: config);
    final AiGenerationOperation completed = await service.run(
      operation: prepared,
      config: config,
      apiKey: 'test-key',
    );
    expect(completed.bankId, isNotNull);
    final AiGenerationOperation paused = completed.copyWith(
      status: AiGenerationStatus.paused,
      stage: AiGenerationStage.completed,
      generatedCount: 1,
      errorCode: '',
      errorDetail: '',
    );
    await operations.update(paused);
    expect(
      (await operations.incomplete())
          .any((AiGenerationOperation o) => o.id == paused.id),
      isTrue,
    );

    final AiGenerationOperation cancelled = await service.cancel(paused);
    expect(cancelled.status, AiGenerationStatus.cancelled);
    expect(
      (await operations.incomplete())
          .any((AiGenerationOperation o) => o.id == cancelled.id),
      isFalse,
    );
    final List<Question> stored =
        await QuestionRepository(database).getByBank(completed.bankId!);
    expect(stored.length, 1);
  });
}
