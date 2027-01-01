import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:khiarati/data/database/app_database.dart';
import 'package:khiarati/data/repositories/ai_generation_operation_repository.dart';
import 'package:khiarati/data/repositories/bank_repository.dart';
import 'package:khiarati/data/repositories/question_repository.dart';
import 'package:khiarati/data/services/ai_generation_service.dart';
import 'package:khiarati/data/services/ai_service.dart';
import 'package:khiarati/data/services/generation_draft_store.dart';
import 'package:khiarati/domain/entities/ai_config.dart';
import 'package:khiarati/domain/entities/ai_generation_operation.dart';
import 'package:khiarati/domain/entities/ai_generation_request.dart';
import 'package:khiarati/domain/entities/ai_question_type.dart';
import 'package:khiarati/domain/entities/generation_draft.dart';
import 'package:khiarati/domain/entities/question.dart';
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

Map<String, Object?> _bodyOf(http.BaseRequest request) {
  if (request is! http.Request) return <String, Object?>{};
  return (jsonDecode(utf8.decode(request.bodyBytes)) as Map)
      .cast<String, Object?>();
}

String _promptOf(http.BaseRequest request) {
  final Map<String, Object?> body = _bodyOf(request);
  final List<Object?> contents = body['contents']! as List<Object?>;
  final Map<String, Object?> content =
      (contents.first! as Map).cast<String, Object?>();
  final List<Object?> parts = content['parts']! as List<Object?>;
  for (final Object? part in parts) {
    if (part is Map && part['text'] is String) return part['text']! as String;
  }
  return '';
}

http.StreamedResponse _jsonResponse(
  String text, {
  int status = 200,
  String finishReason = 'STOP',
}) {
  return http.StreamedResponse(
    Stream<List<int>>.value(
      utf8.encode(jsonEncode(<String, Object?>{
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
      })),
    ),
    status,
    headers: <String, String>{
      'content-type': 'application/json; charset=utf-8',
    },
  );
}

http.StreamedResponse _errorResponse(int status, String message) {
  return http.StreamedResponse(
    Stream<List<int>>.value(
      utf8.encode(jsonEncode(<String, Object?>{
        'error': <String, Object?>{'message': message, 'status': 'ERROR'},
      })),
    ),
    status,
    headers: <String, String>{
      'content-type': 'application/json; charset=utf-8',
    },
  );
}

String _mapJson() => jsonEncode(<String, Object?>{
      'totalPages': 1,
      'pages': <Object?>[
        <String, Object?>{
          'page': 1,
          'status': 'ok',
          'reason': '',
          'items': <Object?>[
            <String, Object?>{
              'id': 'p1-i1',
              'kind': 'definition',
              'statement': 'A cell is the basic unit of life.',
              'quote': 'الخلية وحدة بناء الكائن الحي.',
              'importance': 5,
            },
          ],
        },
      ],
    });

List<Map<String, Object?>> _rowsForPrompt(String prompt, int attempt) {
  final List<Map<String, Object?>> rows = <Map<String, Object?>>[];
  final RegExp pattern = RegExp(r'- itemId: (\S+) \| page: (\d+)');
  for (final RegExpMatch match in pattern.allMatches(prompt)) {
    final String id = match.group(1)!;
    final int page = int.parse(match.group(2)!);
    rows.add(<String, Object?>{
      'itemId': id,
      'page': page,
      'question': 'What is concept $id (attempt $attempt)?',
      'options': <String>[
        'Alpha $id',
        'Bravo $id',
        'Gamma $id',
        'Delta $id',
      ],
      'correct_answer': 'Alpha $id',
      'explanation':
          'Alpha $id is right; Bravo $id is the strongest distractor.',
      'learning_objective': 'Objective $id attempt $attempt',
    });
  }
  return rows;
}

String _sseForRows(List<Map<String, Object?>> rows) {
  final Map<String, Object?> event = <String, Object?>{
    'candidates': <Object?>[
      <String, Object?>{
        'content': <String, Object?>{
          'parts': <Object?>[
            <String, Object?>{
              'text': jsonEncode(<String, Object?>{'questions': rows}),
            },
          ],
        },
        'finishReason': 'STOP',
      },
    ],
  };
  return 'data: ${jsonEncode(event)}\n\n';
}

String _verifierResponse(
  String prompt, {
  required String Function(String id) answer,
  bool multipleCorrect = false,
  bool sourceSupports = true,
}) {
  final List<String> ids = RegExp(r'QUESTION (p\d+-i\d+)')
      .allMatches(prompt)
      .map((RegExpMatch m) => m.group(1)!)
      .toList();
  return jsonEncode(<String, Object?>{
    'checks': <Object?>[
      for (final String id in ids)
        <String, Object?>{
          'questionId': id,
          'answer': answer(id),
          'multipleCorrect': multipleCorrect,
          'sourceSupports': sourceSupports,
          'reason': 'test check',
        },
    ],
  });
}

String _secondCheckResponse(
  String prompt, {
  required bool originalCorrect,
  required bool independentCorrect,
  required bool equivalent,
  bool sourceSupports = true,
}) {
  final List<String> ids = RegExp(r'QUESTION (p\d+-i\d+)')
      .allMatches(prompt)
      .map((RegExpMatch m) => m.group(1)!)
      .toList();
  return jsonEncode(<String, Object?>{
    'checks': <Object?>[
      for (final String id in ids)
        <String, Object?>{
          'questionId': id,
          'originalCorrect': originalCorrect,
          'independentCorrect': independentCorrect,
          'equivalent': equivalent,
          'sourceSupports': sourceSupports,
          'reason': 'test second check',
        },
    ],
  });
}

List<Map<String, Object?>> _openRowsForPrompt(String prompt, int attempt) {
  final List<Map<String, Object?>> rows = <Map<String, Object?>>[];
  final RegExp pattern = RegExp(r'- itemId: (\S+) \| page: (\d+)');
  for (final RegExpMatch match in pattern.allMatches(prompt)) {
    final String id = match.group(1)!;
    rows.add(<String, Object?>{
      'itemId': id,
      'page': int.parse(match.group(2)!),
      'question': 'What is concept $id (attempt $attempt)?',
      'correct_answer': 'The cell',
      'explanation': 'The source states the cell is the basic unit.',
      'learning_objective': 'Objective $id attempt $attempt',
    });
  }
  return rows;
}

void main() {
  sqfliteFfiInit();

  late Directory dir;
  late AppDatabase database;
  late BankRepository banks;
  late QuestionRepository questions;
  late AiGenerationOperationRepository operations;
  const AiConfig config = AiConfig.gemini();

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('khiarati_verify');
    database = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: p.join(dir.path, 'verify.db'),
    );
    banks = BankRepository(database);
    questions = QuestionRepository(database);
    operations = AiGenerationOperationRepository(database);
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

  AiGenerationRequest accurateRequest() => const AiGenerationRequest(
        materialId: null,
        materialTitle: 'Biology',
        questionType: AiQuestionType.multipleChoice,
        questionCount: 1,
        difficulty: QuestionDifficulty.medium,
        outputLanguage: 'en',
        lectureTitle: 'Lecture 1',
        sourceKind: 'text',
        sourceText: 'الخلية وحدة بناء الكائن الحي.',
        pipelineMode: 'accurate',
      );

  _StreamingClient scenarioClient({
    required Future<http.StreamedResponse> Function(String prompt) onVerifier,
    void Function()? onStream,
  }) {
    int streamCalls = 0;
    return _StreamingClient((http.BaseRequest req) async {
      final String prompt = _promptOf(req);
      if (prompt.contains('KNOWLEDGE MAP EXTRACTION')) {
        return _jsonResponse(_mapJson());
      }
      if (prompt.contains('INDEPENDENT QUESTION VERIFICATION')) {
        return onVerifier(prompt);
      }
      streamCalls++;
      onStream?.call();
      final List<Map<String, Object?>> rows =
          _rowsForPrompt(prompt, streamCalls);
      return http.StreamedResponse(
        Stream<List<int>>.value(utf8.encode(_sseForRows(rows))),
        200,
        headers: <String, String>{'content-type': 'text/event-stream'},
      );
    });
  }

  test('mismatch regenerates once then drops with a recorded reason', () async {
    int streamCalls = 0;
    int verifierCalls = 0;
    final _StreamingClient client = scenarioClient(
      onStream: () => streamCalls++,
      onVerifier: (String prompt) async {
        verifierCalls++;
        return _jsonResponse(
          _verifierResponse(prompt, answer: (String id) => 'Bravo $id'),
        );
      },
    );
    final AiGenerationService service = serviceWith(client);
    final AiGenerationOperation prepared =
        await service.prepare(accurateRequest(), config: config);
    final AiGenerationOperation done = await service.run(
      operation: prepared,
      config: config,
      apiKey: 'test-key',
    );
    expect(
      done.status,
      AiGenerationStatus.completed,
      reason: '${done.errorCode}: ${done.errorDetail}',
    );
    expect(done.generatedCount, 0,
        reason:
            'rejected=${done.rejectedReasons} stream=$streamCalls verifier=$verifierCalls');
    expect(done.rejectedReasons['mismatch'], 1,
        reason:
            'rejected=${done.rejectedReasons} stream=$streamCalls verifier=$verifierCalls');
    expect(streamCalls, 2);
    expect(verifierCalls, 2);
    expect((await questions.getByBank(prepared.bankId!)).isEmpty, isTrue);
  });

  test('ambiguous verifier result is regenerated once then dropped', () async {
    int streamCalls = 0;
    final _StreamingClient client = scenarioClient(
      onStream: () => streamCalls++,
      onVerifier: (String prompt) async {
        return _jsonResponse(
          _verifierResponse(
            prompt,
            answer: (String id) => 'Alpha $id',
            multipleCorrect: true,
          ),
        );
      },
    );
    final AiGenerationService service = serviceWith(client);
    final AiGenerationOperation prepared =
        await service.prepare(accurateRequest(), config: config);
    final AiGenerationOperation done = await service.run(
      operation: prepared,
      config: config,
      apiKey: 'test-key',
    );
    expect(
      done.status,
      AiGenerationStatus.completed,
      reason: '${done.errorCode}: ${done.errorDetail}',
    );
    expect(done.generatedCount, 0,
        reason: 'rejected=${done.rejectedReasons} stream=$streamCalls');
    expect(done.rejectedReasons['ambiguous'], 1,
        reason: 'rejected=${done.rejectedReasons} stream=$streamCalls');
    expect(streamCalls, 2);
  });

  test('unsupported verifier result is regenerated once then dropped',
      () async {
    int streamCalls = 0;
    final _StreamingClient client = scenarioClient(
      onStream: () => streamCalls++,
      onVerifier: (String prompt) async {
        return _jsonResponse(
          _verifierResponse(
            prompt,
            answer: (String id) => 'Alpha $id',
            sourceSupports: false,
          ),
        );
      },
    );
    final AiGenerationService service = serviceWith(client);
    final AiGenerationOperation prepared =
        await service.prepare(accurateRequest(), config: config);
    final AiGenerationOperation done = await service.run(
      operation: prepared,
      config: config,
      apiKey: 'test-key',
    );
    expect(
      done.status,
      AiGenerationStatus.completed,
      reason: '${done.errorCode}: ${done.errorDetail}',
    );
    expect(done.generatedCount, 0,
        reason: 'rejected=${done.rejectedReasons} stream=$streamCalls');
    expect(done.rejectedReasons['unsupported'], 1,
        reason: 'rejected=${done.rejectedReasons} stream=$streamCalls');
    expect(streamCalls, 2);
  });

  test('verifier failure is regenerated once then dropped with reason',
      () async {
    int streamCalls = 0;
    int verifierCalls = 0;
    final _StreamingClient client = scenarioClient(
      onStream: () => streamCalls++,
      onVerifier: (String prompt) async {
        verifierCalls++;
        return _errorResponse(400, 'verifier rejected');
      },
    );
    final AiGenerationService service = serviceWith(client);
    final AiGenerationOperation prepared =
        await service.prepare(accurateRequest(), config: config);
    final AiGenerationOperation done = await service.run(
      operation: prepared,
      config: config,
      apiKey: 'test-key',
    );
    expect(
      done.status,
      AiGenerationStatus.completed,
      reason: '${done.errorCode}: ${done.errorDetail}',
    );
    expect(done.generatedCount, 0,
        reason:
            'rejected=${done.rejectedReasons} stream=$streamCalls verifier=$verifierCalls');
    expect(done.rejectedReasons['verifierFailure'], 1,
        reason:
            'rejected=${done.rejectedReasons} stream=$streamCalls verifier=$verifierCalls');
    expect(streamCalls, 2);
    expect(verifierCalls, 2);
  });

  test('accepted after one regeneration saves only the regenerated question',
      () async {
    int streamCalls = 0;
    int verifierCalls = 0;
    final _StreamingClient client = scenarioClient(
      onStream: () => streamCalls++,
      onVerifier: (String prompt) async {
        verifierCalls++;
        if (verifierCalls == 1) {
          return _jsonResponse(
            _verifierResponse(prompt, answer: (String id) => 'Bravo $id'),
          );
        }
        return _jsonResponse(
          _verifierResponse(prompt, answer: (String id) => 'Alpha $id'),
        );
      },
    );
    final AiGenerationService service = serviceWith(client);
    final AiGenerationOperation prepared =
        await service.prepare(accurateRequest(), config: config);
    final AiGenerationOperation done = await service.run(
      operation: prepared,
      config: config,
      apiKey: 'test-key',
    );
    expect(
      done.status,
      AiGenerationStatus.completed,
      reason: '${done.errorCode}: ${done.errorDetail}',
    );
    expect(done.generatedCount, 1,
        reason:
            'rejected=${done.rejectedReasons} stream=$streamCalls verifier=$verifierCalls');
    expect(streamCalls, 2);
    expect(verifierCalls, 2);
    final List<Question> stored = await questions.getByBank(prepared.bankId!);
    expect(stored, hasLength(1));
    expect(stored.single.text, contains('attempt 2'));
    expect(stored.single.answerText, 'Alpha p1-i1');
  });

  test('pending drafts survive restart and are verified/saved on resume',
      () async {
    bool stopSent = false;
    final _StreamingClient client = scenarioClient(
      onVerifier: (String prompt) async {
        return _jsonResponse(
          _verifierResponse(prompt, answer: (String id) => 'Alpha $id'),
        );
      },
    );
    final AiGenerationService service = serviceWith(client);
    final AiGenerationOperation prepared =
        await service.prepare(accurateRequest(), config: config);
    final AiGenerationOperation paused = await service.run(
      operation: prepared,
      config: config,
      apiKey: 'test-key',
      onUpdate: (AiGenerationOperation op) {
        if (!stopSent && op.draftCount > 0) {
          stopSent = true;
          service.requestStop(op.id);
        }
      },
    );
    expect(
      paused.status,
      AiGenerationStatus.paused,
      reason: '${paused.errorCode}: ${paused.errorDetail}',
    );
    expect(paused.generatedCount, 0);
    expect(paused.draftCount, 1);
    expect((await questions.getByBank(prepared.bankId!)).isEmpty, isTrue);
    final GenerationDraftStore store = GenerationDraftStore(
      directory: p.join(dir.path, 'ai_drafts'),
    );
    final List<GenerationDraft> drafts = await store.load(paused.id);
    expect(drafts, hasLength(1));
    expect(drafts.single.statusLabel, 'checking');
    expect(drafts.single.item.id, 'p1-i1');

    // Simulate app restart with a new service/repository instance.
    final AiGenerationService restarted = serviceWith(client);
    final AiGenerationOperation resumed = await restarted.resume(
      operationId: paused.id,
      config: config,
      apiKey: 'test-key',
    );
    expect(resumed.status, AiGenerationStatus.completed);
    expect(resumed.generatedCount, 1,
        reason:
            'rejected=${resumed.rejectedReasons} draft=${resumed.draftCount}');
    expect(resumed.draftCount, 0);
    final List<Question> stored = await questions.getByBank(prepared.bankId!);
    expect(stored, hasLength(1));
    expect(stored.single.answerText, 'Alpha p1-i1');
    expect(await store.load(paused.id), isEmpty);
  });

  test(
      'open-answer second check keeps the original answer when all conditions hold',
      () async {
    int streamCalls = 0;
    int independentChecks = 0;
    int secondChecks = 0;
    String? secondPrompt;
    final _StreamingClient client =
        _StreamingClient((http.BaseRequest req) async {
      final String prompt = _promptOf(req);
      if (prompt.contains('KNOWLEDGE MAP EXTRACTION')) {
        return _jsonResponse(_mapJson());
      }
      if (prompt.contains('OPEN ANSWER SECOND CHECK')) {
        secondChecks++;
        secondPrompt = prompt;
        return _jsonResponse(
          _secondCheckResponse(
            prompt,
            originalCorrect: true,
            independentCorrect: true,
            equivalent: true,
          ),
        );
      }
      if (prompt.contains('INDEPENDENT QUESTION VERIFICATION')) {
        independentChecks++;
        return _jsonResponse(
          _verifierResponse(prompt, answer: (String id) => 'Cell'),
        );
      }
      streamCalls++;
      return http.StreamedResponse(
        Stream<List<int>>.value(
          utf8.encode(_sseForRows(_openRowsForPrompt(prompt, streamCalls))),
        ),
        200,
        headers: <String, String>{'content-type': 'text/event-stream'},
      );
    });
    final AiGenerationService service = serviceWith(client);
    final AiGenerationOperation prepared = await service.prepare(
      const AiGenerationRequest(
        materialId: null,
        materialTitle: 'Biology',
        questionType: AiQuestionType.questionAnswer,
        questionCount: 1,
        difficulty: QuestionDifficulty.medium,
        outputLanguage: 'en',
        lectureTitle: 'Lecture 1',
        sourceKind: 'text',
        sourceText: 'الخلية وحدة بناء الكائن الحي.',
        pipelineMode: 'accurate',
      ),
      config: config,
    );
    final AiGenerationOperation done = await service.run(
      operation: prepared,
      config: config,
      apiKey: 'test-key',
    );
    expect(done.status, AiGenerationStatus.completed,
        reason: '${done.errorCode}: ${done.errorDetail}');
    expect(done.generatedCount, 1);
    expect(streamCalls, 1);
    expect(independentChecks, 1);
    expect(secondChecks, 1);
    expect(secondPrompt, contains('Original answer: The cell'));
    expect(secondPrompt, contains('Independent answer: Cell'));
    final List<Question> stored = await questions.getByBank(prepared.bankId!);
    expect(stored, hasLength(1));
    expect(stored.single.answerText, 'The cell');
    expect(stored.single.answerText, isNot('Cell'));
  });

  test('open-answer original correct without equivalence is rejected not kept',
      () async {
    int streamCalls = 0;
    int independentChecks = 0;
    int secondChecks = 0;
    final _StreamingClient client =
        _StreamingClient((http.BaseRequest req) async {
      final String prompt = _promptOf(req);
      if (prompt.contains('KNOWLEDGE MAP EXTRACTION')) {
        return _jsonResponse(_mapJson());
      }
      if (prompt.contains('OPEN ANSWER SECOND CHECK')) {
        secondChecks++;
        return _jsonResponse(
          _secondCheckResponse(
            prompt,
            originalCorrect: true,
            independentCorrect: true,
            equivalent: false,
          ),
        );
      }
      if (prompt.contains('INDEPENDENT QUESTION VERIFICATION')) {
        independentChecks++;
        return _jsonResponse(
          _verifierResponse(prompt, answer: (String id) => 'Cell'),
        );
      }
      streamCalls++;
      return http.StreamedResponse(
        Stream<List<int>>.value(
          utf8.encode(_sseForRows(_openRowsForPrompt(prompt, streamCalls))),
        ),
        200,
        headers: <String, String>{'content-type': 'text/event-stream'},
      );
    });
    final AiGenerationService service = serviceWith(client);
    final AiGenerationOperation prepared = await service.prepare(
      const AiGenerationRequest(
        materialId: null,
        materialTitle: 'Biology',
        questionType: AiQuestionType.questionAnswer,
        questionCount: 1,
        difficulty: QuestionDifficulty.medium,
        outputLanguage: 'en',
        lectureTitle: 'Lecture 1',
        sourceKind: 'text',
        sourceText: 'الخلية وحدة بناء الكائن الحي.',
        pipelineMode: 'accurate',
      ),
      config: config,
    );
    final AiGenerationOperation done = await service.run(
      operation: prepared,
      config: config,
      apiKey: 'test-key',
    );
    expect(done.status, AiGenerationStatus.completed,
        reason: '${done.errorCode}: ${done.errorDetail}');
    expect(done.generatedCount, 0, reason: 'rejected=${done.rejectedReasons}');
    expect(done.rejectedReasons['mismatch'], 1,
        reason: 'rejected=${done.rejectedReasons}');
    expect(streamCalls, 2);
    expect(independentChecks, 2);
    expect(secondChecks, 2);
    expect(await questions.getByBank(prepared.bankId!), isEmpty);
  });

  test('accurate database dedupe conflict does not count as saved progress',
      () async {
    int streamCalls = 0;
    int verifierCalls = 0;
    int currentBankId = 0;
    final _StreamingClient client =
        _StreamingClient((http.BaseRequest req) async {
      final String prompt = _promptOf(req);
      if (prompt.contains('KNOWLEDGE MAP EXTRACTION')) {
        return _jsonResponse(_mapJson());
      }
      if (prompt.contains('INDEPENDENT QUESTION VERIFICATION')) {
        verifierCalls++;
        return _jsonResponse(
          _verifierResponse(prompt, answer: (String id) => 'Alpha $id'),
        );
      }
      streamCalls++;
      final List<Map<String, Object?>> rows =
          _rowsForPrompt(prompt, streamCalls);
      final Map<String, Object?> row = rows.single;
      final String questionText = row['question']! as String;
      final String answer = row['correct_answer']! as String;
      final List<String> options =
          (row['options']! as List<Object?>).cast<String>();
      await questions.insert(
        Question(
          bankId: currentBankId,
          externalId: 'seed-duplicate',
          text: questionText,
          options: <QuestionOption>[
            for (int i = 0; i < options.length; i++)
              QuestionOption(position: i, text: options[i]),
          ],
          correctAnswerIndex: 0,
          explanation: 'Seed duplicate explanation.',
          answerText: answer,
          learningObjective: 'Seed objective',
          dedupeKey: const QuestionDeduplicator().fingerprint(
            question: questionText,
            answer: answer,
          ),
        ),
      );
      return http.StreamedResponse(
        Stream<List<int>>.value(utf8.encode(_sseForRows(rows))),
        200,
        headers: <String, String>{'content-type': 'text/event-stream'},
      );
    });
    final AiGenerationService service = serviceWith(client);
    final AiGenerationOperation prepared =
        await service.prepare(accurateRequest(), config: config);
    currentBankId = prepared.bankId!;
    final AiGenerationOperation done = await service.run(
      operation: prepared,
      config: config,
      apiKey: 'test-key',
    );
    expect(done.status, AiGenerationStatus.completed,
        reason: '${done.errorCode}: ${done.errorDetail}');
    expect(done.generatedCount, 0);
    expect(done.rejectedDuplicates, 1);
    expect(done.rejectedReasons['duplicate'], 1);
    expect(streamCalls, 1);
    expect(verifierCalls, 1);
    final List<Question> stored = await questions.getByBank(prepared.bankId!);
    expect(stored, hasLength(1));
    expect(stored.single.externalId, 'seed-duplicate');
    final AiGenerationOperation? persisted = await operations.byId(prepared.id);
    expect(persisted!.generatedCount, 0);
    expect(persisted.rejectedDuplicates, 1);
  });
}
