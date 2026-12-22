import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/data/database/app_database.dart';
import 'package:khiarati/data/repositories/bank_repository.dart';
import 'package:khiarati/data/repositories/learning_repository.dart';
import 'package:khiarati/data/repositories/question_repository.dart';
import 'package:khiarati/data/repositories/study_group_repository.dart';
import 'package:khiarati/domain/entities/group_summary.dart';
import 'package:khiarati/domain/entities/question.dart';
import 'package:khiarati/domain/entities/question_bank.dart';
import 'package:khiarati/domain/entities/study_group.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late Directory dir;
  late AppDatabase database;
  late BankRepository banks;
  late QuestionRepository questions;
  late LearningRepository learning;
  late StudyGroupRepository groups;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('khiarati_groups');
    database = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: p.join(dir.path, 'groups.db'),
    );
    banks = BankRepository(database);
    questions = QuestionRepository(database);
    learning = LearningRepository(database);
    groups = StudyGroupRepository(database, learning);
  });

  tearDown(() async {
    await database.close();
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  Future<int> seedBank({int count = 3}) async {
    final int bankId = await banks.create(const QuestionBank(title: 'Bank'));
    for (int i = 0; i < count; i++) {
      await questions.insert(Question(
        bankId: bankId,
        externalId: 'q$i',
        text: 'Question $i',
        options: const <QuestionOption>[
          QuestionOption(position: 0, text: 'a'),
          QuestionOption(position: 1, text: 'b'),
        ],
        correctAnswerIndex: 0,
      ));
    }
    return bankId;
  }

  Future<List<int>> questionIdsOf(int bankId) async =>
      (await questions.getByBank(bankId))
          .map((Question q) => q.id!)
          .toList(growable: false);

  Future<void> master(int questionId) async {
    for (int i = 0; i < 2; i++) {
      await learning.recordAnswer(
        questionId: questionId,
        selectedIndex: 0,
        correct: true,
        now: DateTime(2026, 6, 1),
        masteryThreshold: 2,
      );
    }
  }

  test('create, rename, reorder and delete a group', () async {
    final int bankId = await seedBank();
    final int g1 = await groups.create(StudyGroup(bankId: bankId, name: 'One'));
    final int g2 = await groups.create(StudyGroup(bankId: bankId, name: 'Two'));

    List<StudyGroup> list = await groups.forBank(bankId);
    expect(list.map((StudyGroup g) => g.name), <String>['One', 'Two']);
    expect(list.first.position, 0);
    expect(list.last.position, 1);

    await groups.update(StudyGroup(id: g1, bankId: bankId, name: 'First'));
    list = await groups.forBank(bankId);
    expect(list.first.name, 'First');

    await groups.reorder(<int>[g2, g1]);
    list = await groups.forBank(bankId);
    expect(list.map((StudyGroup g) => g.id), <int>[g2, g1]);

    await groups.delete(g1);
    list = await groups.forBank(bankId);
    expect(list.length, 1);
    expect(list.first.id, g2);
  });

  test('add, remove and move questions without deleting them from the bank',
      () async {
    final int bankId = await seedBank();
    final List<int> ids = await questionIdsOf(bankId);
    final int g1 = await groups.create(StudyGroup(bankId: bankId, name: 'A'));
    final int g2 = await groups.create(StudyGroup(bankId: bankId, name: 'B'));

    await groups.addQuestions(g1, <int>[ids[0], ids[1]]);
    expect(await groups.questionIds(g1), <int>[ids[0], ids[1]]);

    // Adding an already-present question is a no-op.
    await groups.addQuestions(g1, <int>[ids[0]]);
    expect((await groups.questionIds(g1)).length, 2);

    await groups.removeQuestions(g1, <int>[ids[1]]);
    expect(await groups.questionIds(g1), <int>[ids[0]]);

    await groups.moveQuestions(
      <int>[ids[0]],
      fromGroupId: g1,
      toGroupId: g2,
    );
    expect(await groups.questionIds(g1), isEmpty);
    expect(await groups.questionIds(g2), <int>[ids[0]]);

    // The questions still belong to the bank.
    expect((await questions.getByBank(bankId)).length, 3);
  });

  test('a question in two groups shares one progress record', () async {
    final int bankId = await seedBank();
    final List<int> ids = await questionIdsOf(bankId);
    final int g1 = await groups.create(StudyGroup(bankId: bankId, name: 'A'));
    final int g2 = await groups.create(StudyGroup(bankId: bankId, name: 'B'));

    await groups.addQuestions(g1, <int>[ids[0]]);
    await groups.addQuestions(g2, <int>[ids[0]]);
    await master(ids[0]);

    final List<GroupSummary> summaries = await groups.summariesForBank(bankId);
    final GroupSummary a =
        summaries.firstWhere((GroupSummary s) => s.group.id == g1);
    final GroupSummary b =
        summaries.firstWhere((GroupSummary s) => s.group.id == g2);
    expect(a.mastered, 1);
    expect(b.mastered, 1);

    // Attempts are not duplicated on the question.
    final stats = await learning.statsForQuestion(ids[0]);
    expect(stats!.totalAttempts, 2);
    expect(stats.isMastered, isTrue);
  });

  test('summaries reflect membership, attempted and mastery counts', () async {
    final int bankId = await seedBank();
    final List<int> ids = await questionIdsOf(bankId);
    final int g = await groups.create(StudyGroup(bankId: bankId, name: 'G'));
    await groups.addQuestions(g, ids);

    // Master one, attempt another but not master it.
    await master(ids[0]);
    await learning.recordAnswer(
      questionId: ids[1],
      selectedIndex: 1,
      correct: false,
      now: DateTime(2026, 6, 2),
      masteryThreshold: 2,
    );

    final GroupSummary summary = (await groups.summariesForBank(bankId)).single;
    expect(summary.total, 3);
    expect(summary.mastered, 1);
    expect(summary.attempted, 2);
    expect(summary.unattempted, 1);
    expect(summary.inProgress, 1);
    expect(summary.masteryRate, closeTo(1 / 3, 0.0001));
    // The mastered question was also answered correctly, so principle mastery
    // counts it independently of full mastery (1 of 3).
    expect(summary.initialMastery, 1);
    expect(summary.progressBreakdown.overallPercent, closeTo(100 / 3, 0.0001));
    expect(summary.coverage, closeTo(2 / 3, 0.0001));
  });

  test('deleting a bank removes its groups', () async {
    final int bankId = await seedBank();
    final List<int> ids = await questionIdsOf(bankId);
    final int g = await groups.create(StudyGroup(bankId: bankId, name: 'A'));
    await groups.addQuestions(g, <int>[ids[0]]);

    await banks.delete(bankId);

    expect(await groups.forBank(bankId), isEmpty);
    expect(await groups.summariesForBank(bankId), isEmpty);
  });

  test('recordSessionStart counts sessions and sets the last studied date',
      () async {
    final int bankId = await seedBank();
    final int g = await groups.create(StudyGroup(bankId: bankId, name: 'A'));

    await groups.recordSessionStart(g, now: DateTime(2026, 6, 3, 10));
    await groups.recordSessionStart(g, now: DateTime(2026, 6, 4, 10));

    final StudyGroup group = (await groups.forBank(bankId)).single;
    expect(group.sessionCount, 2);
    expect(group.lastStudiedAt, DateTime(2026, 6, 4, 10));
  });

  test('opening a version 1 database upgrades it additively', () async {
    final String legacyPath = p.join(dir.path, 'legacy.db');
    final Database legacy = await databaseFactoryFfi.openDatabase(
      legacyPath,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (Database db, int version) async {
          await db.execute('''
            CREATE TABLE banks (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              title TEXT NOT NULL,
              description TEXT NOT NULL DEFAULT '',
              language TEXT NOT NULL DEFAULT 'en',
              created_at INTEGER NOT NULL,
              updated_at INTEGER NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE questions (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              bank_id INTEGER NOT NULL REFERENCES banks(id) ON DELETE CASCADE,
              external_id TEXT NOT NULL,
              text TEXT NOT NULL,
              correct_index INTEGER NOT NULL DEFAULT 0,
              explanation TEXT NOT NULL DEFAULT '',
              topic TEXT NOT NULL DEFAULT '',
              difficulty TEXT NOT NULL DEFAULT 'unspecified',
              created_at INTEGER NOT NULL,
              updated_at INTEGER NOT NULL,
              UNIQUE(bank_id, external_id)
            )
          ''');
        },
      ),
    );
    final int bankId = await legacy.insert('banks', <String, Object?>{
      'title': 'Legacy',
      'created_at': 0,
      'updated_at': 0,
    });
    await legacy.close();

    // Re-open at the current version: onUpgrade must create the group tables
    // without touching the existing bank.
    final AppDatabase upgraded = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: legacyPath,
    );
    final StudyGroupRepository repo =
        StudyGroupRepository(upgraded, LearningRepository(upgraded));
    expect((await BankRepository(upgraded).getById(bankId))!.title, 'Legacy');
    final int gid = await repo.create(StudyGroup(bankId: bankId, name: 'New'));
    expect(
        (await repo.forBank(bankId)).map((StudyGroup g) => g.id), <int>[gid]);
    await upgraded.close();
  });
}
