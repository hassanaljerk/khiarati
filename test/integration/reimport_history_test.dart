import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/data/database/app_database.dart';
import 'package:khiarati/data/repositories/bank_repository.dart';
import 'package:khiarati/data/repositories/learning_repository.dart';
import 'package:khiarati/data/repositories/question_repository.dart';
import 'package:khiarati/data/repositories/study_group_repository.dart';
import 'package:khiarati/data/services/import_service.dart';
import 'package:khiarati/domain/entities/attempt.dart';
import 'package:khiarati/domain/entities/question.dart';
import 'package:khiarati/domain/entities/question_stats.dart';
import 'package:khiarati/domain/services/import_models.dart';
import 'package:khiarati/domain/services/import_parser.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  const ImportParser parser = ImportParser();

  late Directory dir;
  late AppDatabase database;
  late BankRepository banks;
  late QuestionRepository questions;
  late LearningRepository learning;
  late StudyGroupRepository groups;
  late ImportService importService;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('khiarati_reimport');
    database = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: p.join(dir.path, 'reimport.db'),
    );
    banks = BankRepository(database);
    questions = QuestionRepository(database);
    learning = LearningRepository(database);
    groups = StudyGroupRepository(database, learning);
    importService = ImportService(database, banks, questions, groups);
  });

  tearDown(() async {
    await database.close();
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  String kq2Payload({
    String name = 'Reimport Bank',
    required List<Map<String, Object?>> items,
  }) {
    return jsonEncode(<String, Object?>{
      'f': 'KQ2',
      'n': name,
      'l': 'en',
      'q': items,
    });
  }

  Map<String, Object?> kq2Question({
    String id = 'q1',
    String text = 'What is the answer?',
    required List<String> options,
    required String answer,
    String explanation = 'Because it is correct.',
  }) {
    return <String, Object?>{
      'i': id,
      't': text,
      'o': options,
      'a': answer,
      'e': explanation,
    };
  }

  String legacyPayload({
    required List<String> options,
    required int correctIndex,
  }) {
    return jsonEncode(<String, Object?>{
      'format': 'KHIARATI_MCQ_V1',
      'title': 'Legacy Reimport',
      'language': 'en',
      'questions': <Map<String, Object?>>[
        <String, Object?>{
          'id': 'l1',
          'question': 'Legacy question?',
          'options': options,
          'correctAnswerIndex': correctIndex,
        },
      ],
    });
  }

  Future<ImportReport> importKq2(
    List<Map<String, Object?>> items, {
    int? bankId,
  }) {
    return importService.commit(
      parser.parse(kq2Payload(items: items)),
      existingBankId: bankId,
    );
  }

  Future<void> answer(
    int questionId,
    int selectedIndex, {
    required bool correct,
    required int minute,
  }) {
    return learning.recordAnswer(
      questionId: questionId,
      selectedIndex: selectedIndex,
      correct: correct,
      now: DateTime(2026, 6, 1, 12, minute),
      masteryThreshold: 2,
    );
  }

  Future<List<int>> attemptIndexes(int questionId) async {
    final List<Attempt> attempts =
        await learning.attemptsForQuestion(questionId);
    return attempts.map((Attempt attempt) => attempt.selectedIndex).toList();
  }

  Future<List<bool>> attemptCorrectness(int questionId) async {
    final List<Attempt> attempts =
        await learning.attemptsForQuestion(questionId);
    return attempts.map((Attempt attempt) => attempt.isCorrect).toList();
  }

  test('identical re-import keeps options, attempts and mastery unchanged',
      () async {
    final ImportReport first = await importKq2(<Map<String, Object?>>[
      kq2Question(options: <String>['A', 'B', 'C'], answer: 'A'),
    ]);
    final Question stored = (await questions.getByBank(first.bankId)).single;
    await answer(stored.id!, 1, correct: false, minute: 1);
    await answer(stored.id!, 0, correct: true, minute: 2);
    await answer(stored.id!, 0, correct: true, minute: 3);
    final QuestionStats? before = await learning.statsForQuestion(stored.id!);
    expect(before!.isMastered, isTrue);
    expect(before.totalAttempts, 3);

    final ImportReport again = await importKq2(
      <Map<String, Object?>>[
        kq2Question(options: <String>['A', 'B', 'C'], answer: 'A'),
      ],
      bankId: first.bankId,
    );

    expect(again.inserted, 0);
    expect(again.updated, 0);
    expect(again.skipped, 1);
    final List<Question> after = await questions.getByBank(first.bankId);
    expect(after, hasLength(1));
    expect(after.single.id, stored.id);
    expect(after.single.correctAnswerText, 'A');
    expect(
      after.single.options.map((QuestionOption o) => o.text).toList(),
      <String>['A', 'B', 'C'],
    );
    final QuestionStats? stats = await learning.statsForQuestion(stored.id!);
    expect(stats!.isMastered, isTrue);
    expect(stats.totalAttempts, 3);
    expect(stats.correctAttempts, 2);
    expect(stats.incorrectAttempts, 1);
    expect(stats.lastSelectedIndex, 0);
    expect(await attemptIndexes(stored.id!), <int>[1, 0, 0]);
    expect(await attemptCorrectness(stored.id!), <bool>[false, true, true]);
  });

  test('reordered options remap stats and attempts and keep mastery', () async {
    final ImportReport first = await importKq2(<Map<String, Object?>>[
      kq2Question(options: <String>['A', 'B', 'C'], answer: 'A'),
    ]);
    final Question stored = (await questions.getByBank(first.bankId)).single;
    await answer(stored.id!, 1, correct: false, minute: 1);
    await answer(stored.id!, 0, correct: true, minute: 2);
    await answer(stored.id!, 0, correct: true, minute: 3);

    final ImportReport reordered = await importKq2(
      <Map<String, Object?>>[
        kq2Question(options: <String>['C', 'A', 'B'], answer: 'A'),
      ],
      bankId: first.bankId,
    );

    expect(reordered.inserted, 0);
    expect(reordered.updated, 1);
    expect(reordered.skipped, 0);
    final List<Question> after = await questions.getByBank(first.bankId);
    expect(after, hasLength(1));
    expect(after.single.id, stored.id);
    expect(
      after.single.options.map((QuestionOption o) => o.text).toList(),
      <String>['C', 'A', 'B'],
    );
    expect(after.single.correctAnswerIndex, 1);
    expect(after.single.correctAnswerText, 'A');
    final QuestionStats? stats = await learning.statsForQuestion(stored.id!);
    expect(stats!.totalAttempts, 3);
    expect(stats.correctAttempts, 2);
    expect(stats.incorrectAttempts, 1);
    expect(stats.isMastered, isTrue);
    expect(stats.lastSelectedIndex, 1);
    expect(await attemptIndexes(stored.id!), <int>[2, 1, 1]);
    expect(await attemptCorrectness(stored.id!), <bool>[false, true, true]);

    // Re-importing the same reordered payload is a no-op and does not remap
    // the history a second time.
    final ImportReport repeated = await importKq2(
      <Map<String, Object?>>[
        kq2Question(options: <String>['C', 'A', 'B'], answer: 'A'),
      ],
      bankId: first.bankId,
    );
    expect(repeated.updated, 0);
    expect(repeated.skipped, 1);
    expect(await questions.getByBank(first.bankId), hasLength(1));
    final QuestionStats? afterRepeat =
        await learning.statsForQuestion(stored.id!);
    expect(afterRepeat!.lastSelectedIndex, 1);
    expect(await attemptIndexes(stored.id!), <int>[2, 1, 1]);
  });

  test('modified option text revokes mastery and marks unmappable attempts',
      () async {
    final ImportReport first = await importKq2(<Map<String, Object?>>[
      kq2Question(options: <String>['A', 'B', 'C'], answer: 'A'),
    ]);
    final Question stored = (await questions.getByBank(first.bankId)).single;
    await answer(stored.id!, 1, correct: false, minute: 1);
    await answer(stored.id!, 0, correct: true, minute: 2);
    await answer(stored.id!, 0, correct: true, minute: 3);
    expect((await learning.statsForQuestion(stored.id!))!.isMastered, isTrue);

    final ImportReport modified = await importKq2(
      <Map<String, Object?>>[
        kq2Question(
          options: <String>['A', 'B changed', 'C'],
          answer: 'A',
        ),
      ],
      bankId: first.bankId,
    );

    expect(modified.updated, 1);
    final Question after = (await questions.getByBank(first.bankId)).single;
    expect(after.correctAnswerText, 'A');
    expect(after.correctAnswerIndex, 0);
    final QuestionStats? stats = await learning.statsForQuestion(stored.id!);
    expect(stats!.totalAttempts, 3);
    expect(stats.correctAttempts, 2);
    expect(stats.incorrectAttempts, 1);
    expect(stats.isMastered, isFalse);
    expect(stats.consecutiveCorrect, 0);
    expect(stats.lastSelectedIndex, 0);
    expect(await attemptIndexes(stored.id!), <int>[-1, 0, 0]);
    expect(await attemptCorrectness(stored.id!), <bool>[false, true, true]);
    expect(
      (await learning.attemptsForQuestion(stored.id!))
          .first
          .hasKnownSelectedIndex,
      isFalse,
    );
    expect(Attempt.unknownSelectedIndex, -1);

    final ImportReport repeated = await importKq2(
      <Map<String, Object?>>[
        kq2Question(
          options: <String>['A', 'B changed', 'C'],
          answer: 'A',
        ),
      ],
      bankId: first.bankId,
    );
    expect(repeated.skipped, 1);
    expect(await attemptIndexes(stored.id!), <int>[-1, 0, 0]);
    expect((await learning.statsForQuestion(stored.id!))!.isMastered, isFalse);
  });

  test('changed correct answer revokes mastery but keeps historical attempts',
      () async {
    final ImportReport first = await importKq2(<Map<String, Object?>>[
      kq2Question(options: <String>['A', 'B', 'C'], answer: 'A'),
    ]);
    final Question stored = (await questions.getByBank(first.bankId)).single;
    await answer(stored.id!, 0, correct: true, minute: 1);
    await answer(stored.id!, 0, correct: true, minute: 2);
    expect((await learning.statsForQuestion(stored.id!))!.isMastered, isTrue);

    final ImportReport changed = await importKq2(
      <Map<String, Object?>>[
        kq2Question(options: <String>['A', 'B', 'C'], answer: 'B'),
      ],
      bankId: first.bankId,
    );

    expect(changed.updated, 1);
    final Question after = (await questions.getByBank(first.bankId)).single;
    expect(after.correctAnswerText, 'B');
    expect(after.correctAnswerIndex, 1);
    final QuestionStats? stats = await learning.statsForQuestion(stored.id!);
    expect(stats!.totalAttempts, 2);
    expect(stats.correctAttempts, 2);
    expect(stats.isMastered, isFalse);
    expect(stats.consecutiveCorrect, 0);
    expect(stats.lastSelectedIndex, 0);
    expect(await attemptIndexes(stored.id!), <int>[0, 0]);
    expect(await attemptCorrectness(stored.id!), <bool>[true, true]);
  });

  test('added and removed options map survivors and mark removed choices',
      () async {
    final ImportReport first = await importKq2(<Map<String, Object?>>[
      kq2Question(options: <String>['A', 'B', 'C'], answer: 'A'),
    ]);
    final Question stored = (await questions.getByBank(first.bankId)).single;
    await answer(stored.id!, 0, correct: true, minute: 1);
    await answer(stored.id!, 1, correct: false, minute: 2);

    final ImportReport changed = await importKq2(
      <Map<String, Object?>>[
        kq2Question(options: <String>['A', 'C', 'D'], answer: 'A'),
      ],
      bankId: first.bankId,
    );

    expect(changed.updated, 1);
    final Question after = (await questions.getByBank(first.bankId)).single;
    expect(
      after.options.map((QuestionOption o) => o.text).toList(),
      <String>['A', 'C', 'D'],
    );
    expect(after.correctAnswerIndex, 0);
    final QuestionStats? stats = await learning.statsForQuestion(stored.id!);
    expect(stats!.totalAttempts, 2);
    expect(stats.correctAttempts, 1);
    expect(stats.incorrectAttempts, 1);
    expect(stats.isMastered, isFalse);
    expect(stats.lastSelectedIndex, isNull);
    expect(await attemptIndexes(stored.id!), <int>[0, -1]);
    expect(await attemptCorrectness(stored.id!), <bool>[true, false]);

    final ImportReport repeated = await importKq2(
      <Map<String, Object?>>[
        kq2Question(options: <String>['A', 'C', 'D'], answer: 'A'),
      ],
      bankId: first.bankId,
    );
    expect(repeated.skipped, 1);
    expect(await attemptIndexes(stored.id!), <int>[0, -1]);
  });

  test('legacy re-import with reordered options remaps history', () async {
    final ImportReport first = await importService.commit(
      parser.parse(
        legacyPayload(options: <String>['One', 'Two'], correctIndex: 0),
      ),
    );
    final Question stored = (await questions.getByBank(first.bankId)).single;
    await answer(stored.id!, 0, correct: true, minute: 1);
    await answer(stored.id!, 0, correct: true, minute: 2);

    final ImportReport reordered = await importService.commit(
      parser.parse(
        legacyPayload(options: <String>['Two', 'One'], correctIndex: 1),
      ),
      existingBankId: first.bankId,
    );

    expect(reordered.updated, 1);
    final Question after = (await questions.getByBank(first.bankId)).single;
    expect(after.id, stored.id);
    expect(after.correctAnswerText, 'One');
    expect(after.correctAnswerIndex, 1);
    final QuestionStats? stats = await learning.statsForQuestion(stored.id!);
    expect(stats!.isMastered, isTrue);
    expect(stats.lastSelectedIndex, 1);
    expect(await attemptIndexes(stored.id!), <int>[1, 1]);
  });

  test('invalid question in a re-import cannot alter existing history',
      () async {
    final ImportReport first = await importKq2(<Map<String, Object?>>[
      kq2Question(options: <String>['A', 'B', 'C'], answer: 'A'),
    ]);
    final Question stored = (await questions.getByBank(first.bankId)).single;
    await answer(stored.id!, 1, correct: false, minute: 1);
    await answer(stored.id!, 0, correct: true, minute: 2);

    final ImportReport mixed = await importKq2(
      <Map<String, Object?>>[
        kq2Question(options: <String>['A', 'B', 'C'], answer: 'Z'),
        kq2Question(
          id: 'q2',
          text: 'Second question?',
          options: <String>['X', 'Y'],
          answer: 'X',
          explanation: 'Second explanation.',
        ),
      ],
      bankId: first.bankId,
    );

    expect(mixed.inserted, 1);
    expect(mixed.updated, 0);
    expect(mixed.invalid, 1);
    final List<Question> storedAfter = await questions.getByBank(first.bankId);
    expect(storedAfter, hasLength(2));
    final Question unchanged =
        storedAfter.firstWhere((Question q) => q.id == stored.id);
    expect(unchanged.correctAnswerText, 'A');
    expect(
      unchanged.options.map((QuestionOption o) => o.text).toList(),
      <String>['A', 'B', 'C'],
    );
    final QuestionStats? stats = await learning.statsForQuestion(stored.id!);
    expect(stats!.totalAttempts, 2);
    expect(stats.correctAttempts, 1);
    expect(stats.incorrectAttempts, 1);
    expect(await attemptIndexes(stored.id!), <int>[1, 0]);

    final ImportPreview invalidOnly = parser.parse(
      kq2Payload(
        items: <Map<String, Object?>>[
          kq2Question(options: <String>['A', 'B'], answer: 'Missing'),
        ],
      ),
    );
    await expectLater(
      importService.commit(invalidOnly, existingBankId: first.bankId),
      throwsArgumentError,
    );
    expect(await questions.getByBank(first.bankId), hasLength(2));
    expect(await attemptIndexes(stored.id!), <int>[1, 0]);
  });

  test('re-import into a new bank creates no duplicate question rows',
      () async {
    final ImportReport first = await importKq2(<Map<String, Object?>>[
      kq2Question(options: <String>['A', 'B'], answer: 'A'),
    ]);
    final int bankCountBefore = (await banks.getAll()).length;
    expect(bankCountBefore, 1);

    final ImportReport second = await importKq2(
      <Map<String, Object?>>[
        kq2Question(options: <String>['B', 'A'], answer: 'A'),
      ],
      bankId: first.bankId,
    );
    expect(second.inserted, 0);
    expect(second.updated, 1);
    expect((await banks.getAll()), hasLength(1));
    expect(await questions.getByBank(first.bankId), hasLength(1));
  });
}
