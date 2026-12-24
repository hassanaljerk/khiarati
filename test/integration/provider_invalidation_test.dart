import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/app/providers.dart';
import 'package:khiarati/data/database/app_database.dart';
import 'package:khiarati/data/repositories/bank_repository.dart';
import 'package:khiarati/data/repositories/learning_repository.dart';
import 'package:khiarati/data/repositories/question_repository.dart';
import 'package:khiarati/data/repositories/study_group_repository.dart';
import 'package:khiarati/domain/entities/app_settings.dart';
import 'package:khiarati/domain/entities/bank_overview.dart';
import 'package:khiarati/domain/entities/question.dart';
import 'package:khiarati/domain/entities/question_bank.dart';
import 'package:khiarati/domain/entities/statistics.dart';
import 'package:khiarati/domain/entities/study_group.dart';
import 'package:khiarati/domain/services/import_models.dart';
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
  late ProviderContainer container;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('khiarati_invalidation');
    database = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: p.join(dir.path, 'invalidation.db'),
    );
    banks = BankRepository(database);
    questions = QuestionRepository(database);
    learning = LearningRepository(database);
    groups = StudyGroupRepository(database, learning);
    container = ProviderContainer(
      overrides: <Override>[
        appDatabaseProvider.overrideWithValue(database),
        bootstrapSettingsProvider.overrideWithValue(const AppSettings()),
      ],
    );
  });

  tearDown(() async {
    container.dispose();
    await database.close();
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  Future<int> addQuestion(int bankId, String externalId, String text) {
    return questions.insert(
      Question(
        bankId: bankId,
        externalId: externalId,
        text: text,
        options: const <QuestionOption>[
          QuestionOption(position: 0, text: 'A'),
          QuestionOption(position: 1, text: 'B'),
        ],
        correctAnswerIndex: 0,
      ),
    );
  }

  test('deleting a bank refreshes every dependent provider', () async {
    final int bankA = await banks.create(const QuestionBank(title: 'Bank A'));
    final int bankB = await banks.create(const QuestionBank(title: 'Bank B'));
    final int questionA = await addQuestion(bankA, 'a1', 'Question A');
    final int questionB = await addQuestion(bankB, 'b1', 'Question B');
    final int groupA =
        await groups.create(StudyGroup(bankId: bankA, name: 'Group A'));
    final int groupB =
        await groups.create(StudyGroup(bankId: bankB, name: 'Group B'));
    await groups.addQuestions(groupA, <int>[questionA]);
    await groups.addQuestions(groupB, <int>[questionB]);
    await learning.recordAnswer(
      questionId: questionA,
      selectedIndex: 0,
      correct: true,
      now: DateTime(2026, 7, 1),
      masteryThreshold: 2,
    );

    // Populate every database-dependent provider before deleting.
    expect(await container.read(banksControllerProvider.future), hasLength(2));
    expect(
        (await container.read(statisticsProvider.future)).global.totalBanks, 2);
    expect((await container.read(bankByIdProvider(bankA).future))!.title,
        'Bank A');
    expect(
      await container.read(bankQuestionsProvider(bankA).future),
      hasLength(1),
    );
    expect((await container.read(studyPlanProvider(bankA).future)).total, 1);
    expect(
      await container.read(groupSummariesProvider(bankA).future),
      hasLength(1),
    );
    expect(
      await container.read(groupQuestionIdsProvider(groupA).future),
      <int>[questionA],
    );
    expect(
      await container.read(importGroupTargetsProvider(null).future),
      hasLength(2),
    );

    await container.read(banksControllerProvider.notifier).deleteBank(bankA);

    final List<BankOverview> remainingBanks =
        await container.read(banksControllerProvider.future);
    expect(remainingBanks, hasLength(1));
    expect(remainingBanks.single.title, 'Bank B');
    expect(await container.read(bankByIdProvider(bankA).future), isNull);
    expect(
      await container.read(bankQuestionsProvider(bankA).future),
      isEmpty,
    );
    expect((await container.read(studyPlanProvider(bankA).future)).total, 0);
    expect(
      await container.read(groupSummariesProvider(bankA).future),
      isEmpty,
    );
    expect(
      await container.read(groupQuestionIdsProvider(groupA).future),
      isEmpty,
    );
    final StatisticsSnapshot statistics =
        await container.read(statisticsProvider.future);
    expect(statistics.global.totalBanks, 1);
    expect(statistics.global.totalQuestions, 1);
    expect(statistics.global.totalAttempts, 0);
    final List<ImportGroupTarget> targets =
        await container.read(importGroupTargetsProvider(null).future);
    expect(targets, hasLength(1));
    expect(targets.single.groupName, 'Group B');
  });

  test('renaming a bank refreshes details, list, statistics and import targets',
      () async {
    final int bankId =
        await banks.create(const QuestionBank(title: 'Old Name'));
    final int questionId = await addQuestion(bankId, 'q1', 'Question');
    final int groupId =
        await groups.create(StudyGroup(bankId: bankId, name: 'Group'));

    expect((await container.read(bankByIdProvider(bankId).future))!.title,
        'Old Name');
    expect((await container.read(banksControllerProvider.future)).single.title,
        'Old Name');
    expect(
      (await container.read(statisticsProvider.future)).banks.single.title,
      'Old Name',
    );
    expect(
      (await container.read(importGroupTargetsProvider(null).future))
          .single
          .bankTitle,
      'Old Name',
    );
    expect(
      await container.read(groupQuestionIdsProvider(groupId).future),
      isEmpty,
    );
    expect(questionId, greaterThan(0));

    await container
        .read(banksControllerProvider.notifier)
        .renameBank(bankId, 'New Name');

    expect((await container.read(bankByIdProvider(bankId).future))!.title,
        'New Name');
    expect((await container.read(banksControllerProvider.future)).single.title,
        'New Name');
    expect(
      (await container.read(statisticsProvider.future)).banks.single.title,
      'New Name',
    );
    expect(
      (await container.read(importGroupTargetsProvider(null).future))
          .single
          .bankTitle,
      'New Name',
    );
  });
}
