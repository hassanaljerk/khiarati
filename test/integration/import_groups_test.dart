import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/data/database/app_database.dart';
import 'package:khiarati/data/repositories/bank_repository.dart';
import 'package:khiarati/data/repositories/learning_repository.dart';
import 'package:khiarati/data/repositories/question_repository.dart';
import 'package:khiarati/data/repositories/study_group_repository.dart';
import 'package:khiarati/data/services/import_service.dart';
import 'package:khiarati/domain/entities/group_summary.dart';
import 'package:khiarati/domain/entities/question.dart';
import 'package:khiarati/domain/entities/question_bank.dart';
import 'package:khiarati/domain/entities/study_group.dart';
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
    dir = await Directory.systemTemp.createTemp('khiarati_import_groups');
    database = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: p.join(dir.path, 'import_groups.db'),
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

  Map<String, Object?> question(
    String id, {
    String text = 'Question text',
    List<String>? options,
    int correctIndex = 0,
  }) {
    return <String, Object?>{
      'id': id,
      'question': '$text $id',
      'options': options ?? const <String>['a', 'b'],
      'correctAnswerIndex': correctIndex,
    };
  }

  String payload(
    List<Map<String, Object?>> items, {
    String title = 'Imported bank',
  }) {
    return jsonEncode(<String, Object?>{
      'format': 'KHIARATI_MCQ_V1',
      'title': title,
      'language': 'en',
      'questions': items,
    });
  }

  Future<int> newBank() => banks.create(const QuestionBank(title: 'Bank'));

  Future<int> newGroup(int bankId, String name) =>
      groups.create(StudyGroup(bankId: bankId, name: name));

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

  test('new questions are imported into the bank and linked to the group',
      () async {
    final int bankId = await newBank();
    final int groupId = await newGroup(bankId, 'Cardio');
    final ImportPreview preview = parser.parse(payload(<Map<String, Object?>>[
      question('q1'),
      question('q2'),
    ]));

    final ImportResolution resolution = await importService.resolve(
      preview,
      existingBankId: bankId,
      groupId: groupId,
    );
    expect(resolution.intoGroup, isTrue);
    expect(resolution.bankTitle, 'Bank');
    expect(resolution.newQuestions, 2);
    expect(resolution.existingQuestions, 0);
    expect(resolution.toLink, 2);
    expect(resolution.alreadyInGroup, 0);

    final ImportReport report = await importService.commit(
      preview,
      existingBankId: bankId,
      groupId: groupId,
    );
    expect(report.inserted, 2);
    expect(report.updated, 0);
    expect(report.skipped, 0);
    expect(report.linked, 2);
    expect(report.alreadyInGroup, 0);
    expect(report.invalid, 0);
    expect(report.totalProcessed, 2);
    expect(report.failed, 0);
    expect(report.groupId, groupId);
    expect(report.groupName, 'Cardio');
    expect(report.bankTitle, 'Bank');

    expect((await questions.getByBank(bankId)).length, 2);
    final List<int> ids = await groups.questionIds(groupId);
    expect(ids.length, 2);
    final GroupSummary summary = (await groups.summariesForBank(bankId)).single;
    expect(summary.total, 2);
  });

  test('importing without a group keeps the bank-only workflow', () async {
    final ImportReport report = await importService.commit(
      parser.parse(payload(<Map<String, Object?>>[
        question('q1'),
        question('q2'),
        question('q3'),
      ], title: 'New bank')),
    );
    expect(report.intoGroup, isFalse);
    expect(report.groupId, isNull);
    expect(report.inserted, 3);
    expect(report.linked, 0);
    expect(report.bankTitle, 'New bank');
    expect((await questions.getByBank(report.bankId)).length, 3);
  });

  test('an existing bank question is linked without a duplicate record',
      () async {
    final int bankId = await newBank();
    final int groupId = await newGroup(bankId, 'Group');
    final ImportReport first = await importService.commit(
      parser.parse(payload(<Map<String, Object?>>[question('q1')])),
      existingBankId: bankId,
    );
    final Question original = (await questions.getByBank(bankId)).single;

    final ImportReport second = await importService.commit(
      parser.parse(payload(<Map<String, Object?>>[question('q1')])),
      existingBankId: bankId,
      groupId: groupId,
    );
    expect(second.inserted, 0);
    expect(second.skipped, 1);
    expect(second.linked, 1);
    expect(second.existingLinked, 1);
    expect(second.alreadyInGroup, 0);
    expect(first.bankId, bankId);
    expect((await questions.getByBank(bankId)).length, 1);
    expect(await groups.questionIds(groupId), <int>[original.id!]);
  });

  test('a question already in the group is reported, not linked twice',
      () async {
    final int bankId = await newBank();
    final ImportReport first = await importService.commit(
      parser.parse(payload(<Map<String, Object?>>[question('q1')])),
      existingBankId: bankId,
    );
    final Question original = (await questions.getByBank(bankId)).single;
    final int groupId = await newGroup(bankId, 'Group');
    await groups.addQuestions(groupId, <int>[original.id!]);

    final ImportPreview preview =
        parser.parse(payload(<Map<String, Object?>>[question('q1')]));
    final ImportResolution resolution = await importService.resolve(
      preview,
      existingBankId: bankId,
      groupId: groupId,
    );
    expect(resolution.alreadyInGroup, 1);
    expect(resolution.toLink, 0);

    final ImportReport second = await importService.commit(
      preview,
      existingBankId: bankId,
      groupId: groupId,
    );
    expect(second.skipped, 1);
    expect(second.linked, 0);
    expect(second.alreadyInGroup, 1);
    expect(first.inserted, 1);
    expect(await groups.questionIds(groupId), <int>[original.id!]);
  });

  test('invalid questions are rejected and never linked', () async {
    final int bankId = await newBank();
    final int groupId = await newGroup(bankId, 'Group');
    final ImportPreview preview = parser.parse(payload(<Map<String, Object?>>[
      question('good'),
      <String, Object?>{
        'id': 'bad',
        'question': 'Broken',
        'options': <String>['a', 'b'],
        'correctAnswerIndex': 9,
      },
    ]));
    expect(preview.validCount, 1);
    expect(preview.invalidCount, 1);

    final ImportReport report = await importService.commit(
      preview,
      existingBankId: bankId,
      groupId: groupId,
    );
    expect(report.inserted, 1);
    expect(report.linked, 1);
    expect(report.invalid, 1);
    expect(report.totalProcessed, 2);
    expect((await questions.getByBank(bankId)).length, 1);
    expect((await groups.questionIds(groupId)).length, 1);
  });

  test('linking preserves the question id and its learning history', () async {
    final int bankId = await newBank();
    final ImportReport first = await importService.commit(
      parser.parse(payload(<Map<String, Object?>>[question('q1')])),
      existingBankId: bankId,
    );
    final Question original = (await questions.getByBank(bankId)).single;
    await master(original.id!);
    final int groupId = await newGroup(bankId, 'Group');

    final ImportReport report = await importService.commit(
      parser.parse(payload(<Map<String, Object?>>[question('q1')])),
      existingBankId: bankId,
      groupId: groupId,
    );
    expect(first.inserted, 1);
    expect(report.inserted, 0);
    expect(report.linked, 1);

    final Question after = (await questions.getByBank(bankId)).single;
    expect(after.id, original.id);
    final stats = await learning.statsForQuestion(original.id!);
    expect(stats!.isMastered, isTrue);
    expect(stats.totalAttempts, 2);
    expect(await groups.questionIds(groupId), <int>[original.id!]);
  });

  test('a group from another bank is rejected before anything is written',
      () async {
    final int bankA = await newBank();
    final int groupA = await newGroup(bankA, 'A group');
    final int bankB =
        await banks.create(const QuestionBank(title: 'Other bank'));
    final ImportPreview preview =
        parser.parse(payload(<Map<String, Object?>>[question('q1')]));

    await expectLater(
      importService.resolve(
        preview,
        existingBankId: bankB,
        groupId: groupA,
      ),
      throwsArgumentError,
    );
    await expectLater(
      importService.commit(
        preview,
        existingBankId: bankB,
        groupId: groupA,
      ),
      throwsArgumentError,
    );
    expect(await questions.getByBank(bankB), isEmpty);
    expect(await groups.questionIds(groupA), isEmpty);
  });

  test('an unknown group is rejected', () async {
    final int bankId = await newBank();
    final ImportPreview preview =
        parser.parse(payload(<Map<String, Object?>>[question('q1')]));
    await expectLater(
      importService.commit(preview, existingBankId: bankId, groupId: 9999),
      throwsArgumentError,
    );
    expect(await questions.getByBank(bankId), isEmpty);
  });

  test('a failed group link rolls the whole import back', () async {
    final int bankId = await newBank();
    final int groupId = await newGroup(bankId, 'Group');

    // Force the membership insert to fail after the questions have been
    // inserted. The transaction must leave no questions and no links behind.
    await database.db.execute('''
      CREATE TRIGGER fail_link BEFORE INSERT ON group_questions
      BEGIN
        SELECT RAISE(ABORT, 'forced failure');
      END
    ''');

    await expectLater(
      importService.commit(
        parser.parse(payload(<Map<String, Object?>>[
          question('q1'),
          question('q2'),
        ])),
        existingBankId: bankId,
        groupId: groupId,
      ),
      throwsA(isA<DatabaseException>()),
    );

    expect(await questions.getByBank(bankId), isEmpty);
    expect(await groups.questionIds(groupId), isEmpty);
  });

  test('import targets list every group with its bank, optionally filtered',
      () async {
    final int bankA = await banks.create(const QuestionBank(title: 'Alpha'));
    final int bankB = await banks.create(const QuestionBank(title: 'Beta'));
    final int a1 = await newGroup(bankA, 'One');
    final int b1 = await newGroup(bankB, 'Two');

    final List<ImportGroupTarget> all = await groups.importTargets();
    expect(all.length, 2);
    expect(all.first.bankTitle, 'Alpha');
    expect(all.first.groupName, 'One');
    expect(all.first.groupId, a1);
    expect(all.first.bankId, bankA);

    final List<ImportGroupTarget> onlyB =
        await groups.importTargets(bankId: bankB);
    expect(onlyB.map((ImportGroupTarget t) => t.groupId), <int>[b1]);
  });

  test(
      'soft-deleted linked question is counted as already in group and is not relinked',
      () async {
    final int bankId = await newBank();
    final int groupId = await newGroup(bankId, 'Group');
    final ImportPreview preview =
        parser.parse(payload(<Map<String, Object?>>[question('q1')]));
    final ImportReport first = await importService.commit(
      preview,
      existingBankId: bankId,
      groupId: groupId,
    );
    expect(first.inserted, 1);
    expect(first.linked, 1);
    final Question stored = (await questions.getByBank(bankId)).single;
    await master(stored.id!);
    await questions.softDeleteInBank(bankId, <int>[stored.id!]);

    final ImportResolution resolution = await importService.resolve(
      preview,
      existingBankId: bankId,
      groupId: groupId,
    );
    expect(resolution.existingQuestions, 1);
    expect(resolution.alreadyInGroup, 1);
    expect(resolution.toLink, 0);

    final ImportReport second = await importService.commit(
      preview,
      existingBankId: bankId,
      groupId: groupId,
    );
    expect(second.inserted, 0);
    expect(second.updated, 1);
    expect(second.linked, 0);
    expect(second.alreadyInGroup, 1);
    expect(await groups.questionIds(groupId), <int>[stored.id!]);
    final List<Map<String, Object?>> links = await database.db.query(
      'group_questions',
      where: 'group_id = ?',
      whereArgs: <Object?>[groupId],
    );
    expect(links, hasLength(1));
    final Question revived = (await questions.getByBank(bankId)).single;
    expect(revived.id, stored.id);
    final stats = await learning.statsForQuestion(stored.id!);
    expect(stats!.isMastered, isTrue);
    expect(stats.totalAttempts, 2);
  });
}
