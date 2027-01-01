import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:khiarati/data/database/app_database.dart';
import 'package:khiarati/data/repositories/ai_generation_operation_repository.dart';
import 'package:khiarati/data/repositories/bank_repository.dart';
import 'package:khiarati/data/repositories/question_repository.dart';
import 'package:khiarati/data/services/ai_generation_service.dart';
import 'package:khiarati/data/services/ai_service.dart';
import 'package:khiarati/domain/entities/ai_config.dart';
import 'package:khiarati/domain/entities/ai_generation_operation.dart';
import 'package:khiarati/domain/entities/ai_generation_request.dart';
import 'package:khiarati/domain/entities/ai_question_type.dart';
import 'package:khiarati/domain/entities/material.dart';
import 'package:khiarati/domain/entities/question.dart';
import 'package:khiarati/domain/entities/question_bank.dart';
import 'package:khiarati/domain/entities/question_difficulty.dart';
import 'package:khiarati/domain/services/question_deduplicator.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _StreamingClient extends http.BaseClient {
  _StreamingClient(this.handler);

  final Future<http.StreamedResponse> Function(http.BaseRequest request)
      handler;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      handler(request);
}

Map<String, Object?> _mcq(String label) => <String, Object?>{
      'question': 'Question $label?',
      'options': <String>[
        'Alpha $label',
        'Bravo $label',
        'Gamma $label',
        'Delta $label',
      ],
      'correct_answer': 'Alpha $label',
      'explanation': 'Explanation for $label.',
      'learning_objective': 'Objective $label',
    };

String _batchJson(List<Map<String, Object?>> rows) =>
    jsonEncode(<String, Object?>{'questions': rows});

http.Response _geminiText(String text) => http.Response(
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

String _sseRows(List<Map<String, Object?>> rows) {
  final Map<String, Object?> event = <String, Object?>{
    'candidates': <Object?>[
      <String, Object?>{
        'content': <String, Object?>{
          'parts': <Object?>[
            <String, Object?>{
              'text': jsonEncode(<String, Object?>{'questions': rows})
            },
          ],
        },
        'finishReason': 'STOP',
      },
    ],
  };
  return 'data: ${jsonEncode(event)}\n\n';
}

http.StreamedResponse _sseResponse(String body) => http.StreamedResponse(
      Stream<List<int>>.value(utf8.encode(body)),
      200,
      headers: <String, String>{'content-type': 'text/event-stream'},
    );

Question _questionRow(
  int bankId,
  String suffix, {
  required String text,
  required String answer,
}) {
  const QuestionDeduplicator deduplicator = QuestionDeduplicator();
  return Question(
    bankId: bankId,
    externalId: 'seed-$suffix',
    text: text,
    options: const <QuestionOption>[
      QuestionOption(position: 0, text: 'Alpha'),
      QuestionOption(position: 1, text: 'Bravo'),
      QuestionOption(position: 2, text: 'Gamma'),
      QuestionOption(position: 3, text: 'Delta'),
    ],
    correctAnswerIndex: 0,
    explanation: 'Seed explanation.',
    answerText: answer,
    learningObjective: 'Seed objective',
    dedupeKey: deduplicator.fingerprint(question: text, answer: answer),
  );
}

void main() {
  sqfliteFfiInit();

  late Directory dir;
  late AppDatabase database;
  late BankRepository banks;
  late QuestionRepository questions;
  late AiGenerationOperationRepository operations;
  late int bankId;
  const AiConfig config = AiConfig.gemini();

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('khiarati_persistence');
    database = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: p.join(dir.path, 'persistence.db'),
    );
    banks = BankRepository(database);
    questions = QuestionRepository(database);
    operations = AiGenerationOperationRepository(database);
    final int materialId =
        await banks.createMaterial(const StudyMaterial(title: 'Biology'));
    bankId = await banks.create(
      QuestionBank(
        title: 'Biology — Multiple Choice',
        materialId: materialId,
        questionType: AiQuestionType.multipleChoice,
      ),
    );
  });

  tearDown(() async {
    await database.close();
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  AiGenerationService serviceWith(http.BaseClient client) {
    return AiGenerationService(
      database: database,
      banks: banks,
      questions: questions,
      operations: operations,
      ai: AiService(client: client, retryDelay: Duration.zero),
      sourceDirectory: p.join(dir.path, 'sources'),
    );
  }

  AiGenerationRequest request(
      {required int count, String pipelineMode = 'fast'}) {
    return AiGenerationRequest(
      materialId: null,
      materialTitle: 'Biology',
      questionType: AiQuestionType.multipleChoice,
      questionCount: count,
      difficulty: QuestionDifficulty.medium,
      outputLanguage: 'en',
      lectureTitle: 'Lecture 1',
      sourceKind: 'text',
      sourceText: 'Short source text.',
      pipelineMode: pipelineMode,
    );
  }

  test(
      'repository insertForGeneration distinguishes inserted from dedupe conflict '
      'including concurrent duplicates', () async {
    final Question firstRow = _questionRow(
      bankId,
      'one',
      text: 'What is the unit?',
      answer: 'Cell',
    );
    final QuestionInsertResult first =
        await questions.insertForGeneration(firstRow);
    expect(first.inserted, isTrue);
    expect(first.id, isNotNull);

    final QuestionInsertResult duplicate = await questions.insertForGeneration(
      _questionRow(
        bankId,
        'two',
        text: 'What is the unit?',
        answer: 'Cell',
      ),
    );
    expect(duplicate.inserted, isFalse);
    expect(duplicate.id, isNull);
    expect(await questions.getByBank(bankId), hasLength(1));
    final List<Map<String, Object?>> optionRows = await database.db.query(
      'options',
      where: 'question_id = ?',
      whereArgs: <Object?>[first.id],
    );
    // All four options belong once to the single inserted question.
    expect(optionRows, hasLength(4));

    final List<QuestionInsertResult> concurrent =
        await Future.wait(<Future<QuestionInsertResult>>[
      questions.insertForGeneration(
        _questionRow(
          bankId,
          'three',
          text: 'Concurrent question?',
          answer: 'Alpha',
        ),
      ),
      questions.insertForGeneration(
        _questionRow(
          bankId,
          'four',
          text: 'Concurrent question?',
          answer: 'Alpha',
        ),
      ),
    ]);
    expect(concurrent.where((QuestionInsertResult r) => r.inserted).length, 1);
    expect(concurrent.where((QuestionInsertResult r) => !r.inserted).length, 1);
    expect(await questions.getByBank(bankId), hasLength(2));
  });

  test('Fast database dedupe conflict releases slot and tops up accurately',
      () async {
    int currentBankId = 0;
    int streamCalls = 0;
    final _StreamingClient client =
        _StreamingClient((http.BaseRequest req) async {
      streamCalls++;
      if (streamCalls == 1) {
        // Simulate a concurrent/external insert after the service loaded its
        // in-memory dedupe list but before this row is persisted.
        await questions.insert(
          _questionRow(
            currentBankId,
            'conflict',
            text: 'Question conflict?',
            answer: 'Alpha conflict',
          ),
        );
        return _sseResponse(_sseRows(<Map<String, Object?>>[_mcq('conflict')]));
      }
      return _sseResponse(_sseRows(<Map<String, Object?>>[_mcq('unique')]));
    });
    final AiGenerationService service = serviceWith(client);
    final AiGenerationOperation prepared =
        await service.prepare(request(count: 1), config: config);
    currentBankId = prepared.bankId!;
    final AiGenerationOperation done = await service.run(
      operation: prepared,
      config: config,
      apiKey: 'test-key',
    );
    expect(done.status, AiGenerationStatus.completed,
        reason: '${done.errorCode}: ${done.errorDetail}');
    expect(done.generatedCount, 1);
    expect(done.rejectedDuplicates, 1);
    expect(done.rejectedReasons['duplicate'], 1);
    expect(streamCalls, 2);
    final List<Question> stored = await questions.getByBank(prepared.bankId!);
    expect(stored, hasLength(2));
    expect(stored.map((Question q) => q.text).toSet(), hasLength(2));
    expect(stored.where((Question q) => q.text == 'Question unique?'),
        hasLength(1));
    final AiGenerationOperation? persisted = await operations.byId(prepared.id);
    expect(persisted!.generatedCount, 1);
    expect(persisted.rejectedDuplicates, 1);
  });

  test(
      'question insert and operation accounting roll back together on failure '
      'and resume completes without duplicates', () async {
    int streamCalls = 0;
    final _StreamingClient client =
        _StreamingClient((http.BaseRequest req) async {
      streamCalls++;
      return _sseResponse(_sseRows(<Map<String, Object?>>[_mcq('atomic')]));
    });
    final AiGenerationService service = serviceWith(client);
    final AiGenerationOperation prepared =
        await service.prepare(request(count: 1), config: config);
    await database.db.execute('''
      CREATE TRIGGER fail_generated_accounting
      BEFORE UPDATE ON ai_generation_operations
      WHEN NEW.generated_count > OLD.generated_count
      BEGIN
        SELECT RAISE(ABORT, 'simulated interruption');
      END;
    ''');
    final AiGenerationOperation failed = await service.run(
      operation: prepared,
      config: config,
      apiKey: 'test-key',
    );
    expect(failed.status, AiGenerationStatus.failed);
    expect(failed.errorCode, 'saveFailed');
    expect(failed.generatedCount, 0);
    expect(await questions.getByBank(prepared.bankId!), isEmpty);
    final AiGenerationOperation? afterFailure =
        await operations.byId(prepared.id);
    expect(afterFailure!.generatedCount, 0);
    expect(afterFailure.status, AiGenerationStatus.failed);

    await database.db.execute('DROP TRIGGER fail_generated_accounting');
    final AiGenerationOperation resumed = await service.resume(
      operationId: prepared.id,
      config: config,
      apiKey: 'test-key',
    );
    expect(resumed.status, AiGenerationStatus.completed,
        reason: '${resumed.errorCode}: ${resumed.errorDetail}');
    expect(resumed.generatedCount, 1);
    expect(streamCalls, 2);
    final List<Question> stored = await questions.getByBank(prepared.bankId!);
    expect(stored, hasLength(1));
    expect(stored.single.text, 'Question atomic?');
    final AiGenerationOperation? persisted = await operations.byId(prepared.id);
    expect(persisted!.generatedCount, 1);
  });

  test('Batch database dedupe conflict does not increment generated count',
      () async {
    int currentBankId = 0;
    int calls = 0;
    final AiGenerationService service = serviceWith(
      MockClient((http.Request request) async {
        calls++;
        if (calls == 1) {
          await questions.insert(
            _questionRow(
              currentBankId,
              'batch-conflict',
              text: 'Question conflict?',
              answer: 'Alpha conflict',
            ),
          );
          return _geminiText(_batchJson(<Map<String, Object?>>[
            _mcq('conflict'),
          ]));
        }
        return _geminiText(_batchJson(<Map<String, Object?>>[
          _mcq('unique'),
        ]));
      }),
    );
    final AiGenerationOperation prepared = await service.prepare(
      request(count: 1, pipelineMode: 'batch'),
      config: config,
    );
    currentBankId = prepared.bankId!;
    final AiGenerationOperation done = await service.run(
      operation: prepared,
      config: config,
      apiKey: 'test-key',
    );
    expect(done.status, AiGenerationStatus.completed,
        reason: '${done.errorCode}: ${done.errorDetail}');
    expect(done.generatedCount, 1);
    expect(done.rejectedDuplicates, 1);
    expect(calls, 2);
    final List<Question> stored = await questions.getByBank(prepared.bankId!);
    expect(stored, hasLength(2));
    expect(stored.where((Question q) => q.text == 'Question unique?'),
        hasLength(1));
    final AiGenerationOperation? persisted = await operations.byId(prepared.id);
    expect(persisted!.generatedCount, 1);
    expect(persisted.rejectedDuplicates, 1);
  });

  test(
      'Batch question insert and operation accounting roll back together '
      'on failure and resume completes once', () async {
    int calls = 0;
    final AiGenerationService service = serviceWith(
      MockClient((http.Request request) async {
        calls++;
        return _geminiText(_batchJson(<Map<String, Object?>>[
          _mcq('batch-atomic'),
        ]));
      }),
    );
    final AiGenerationOperation prepared = await service.prepare(
      request(count: 1, pipelineMode: 'batch'),
      config: config,
    );
    await database.db.execute('''
      CREATE TRIGGER fail_batch_generated_accounting
      BEFORE UPDATE ON ai_generation_operations
      WHEN NEW.generated_count > OLD.generated_count
      BEGIN
        SELECT RAISE(ABORT, 'simulated batch interruption');
      END;
    ''');
    final AiGenerationOperation failed = await service.run(
      operation: prepared,
      config: config,
      apiKey: 'test-key',
    );
    expect(failed.status, AiGenerationStatus.failed);
    expect(failed.generatedCount, 0);
    expect(await questions.getByBank(prepared.bankId!), isEmpty);
    final AiGenerationOperation? afterFailure =
        await operations.byId(prepared.id);
    expect(afterFailure!.generatedCount, 0);
    expect(afterFailure.status, AiGenerationStatus.failed);

    await database.db.execute('DROP TRIGGER fail_batch_generated_accounting');
    final AiGenerationOperation resumed = await service.resume(
      operationId: prepared.id,
      config: config,
      apiKey: 'test-key',
    );
    expect(resumed.status, AiGenerationStatus.completed,
        reason: '${resumed.errorCode}: ${resumed.errorDetail}');
    expect(resumed.generatedCount, 1);
    expect(calls, 2);
    final List<Question> stored = await questions.getByBank(prepared.bankId!);
    expect(stored, hasLength(1));
    expect(stored.single.text, 'Question batch-atomic?');
    final AiGenerationOperation? persisted = await operations.byId(prepared.id);
    expect(persisted!.generatedCount, 1);
  });
}
