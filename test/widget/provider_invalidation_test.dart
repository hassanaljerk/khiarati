import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/app/providers.dart';
import 'package:khiarati/data/database/app_database.dart';
import 'package:khiarati/data/repositories/bank_repository.dart';
import 'package:khiarati/data/repositories/learning_repository.dart';
import 'package:khiarati/data/repositories/question_repository.dart';
import 'package:khiarati/data/repositories/study_group_repository.dart';
import 'package:khiarati/domain/entities/app_preferences.dart';
import 'package:khiarati/domain/entities/app_settings.dart';
import 'package:khiarati/domain/entities/bank_overview.dart';
import 'package:khiarati/domain/entities/group_summary.dart';
import 'package:khiarati/domain/entities/question.dart';
import 'package:khiarati/domain/entities/question_bank.dart';
import 'package:khiarati/domain/entities/question_stats.dart';
import 'package:khiarati/domain/entities/statistics.dart';
import 'package:khiarati/domain/entities/study_group.dart';
import 'package:khiarati/domain/entities/study_plan.dart';
import 'package:khiarati/domain/services/import_models.dart';
import 'package:khiarati/features/import_questions/import_screen.dart';
import 'package:khiarati/features/question_banks/bank_study_screen.dart';
import 'package:khiarati/features/settings/settings_screen.dart';
import 'package:khiarati/l10n/app_localizations.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late Directory dir;
  late AppDatabase database;
  late ProviderContainer container;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    dir = await Directory.systemTemp.createTemp('khiarati_provider_widget');
    database = await AppDatabase.open(
      factory: databaseFactoryFfiNoIsolate,
      path: p.join(dir.path, 'widget.db'),
    );
    container = ProviderContainer(
      overrides: <Override>[
        appDatabaseProvider.overrideWithValue(database),
        bootstrapSettingsProvider.overrideWithValue(
          const AppSettings(language: AppLanguage.english),
        ),
      ],
    );
  });

  tearDown(() async {
    container.dispose();
    await database.close();
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  Future<void> pumpUntil(
    WidgetTester tester,
    Finder finder, {
    int maxFrames = 300,
    Duration step = const Duration(milliseconds: 16),
  }) async {
    for (int i = 0; i < maxFrames; i++) {
      if (finder.evaluate().isNotEmpty) return;
      await tester.pump(step);
    }
  }

  Future<void> pumpUntilGone(
    WidgetTester tester,
    Finder finder, {
    int maxFrames = 300,
    Duration step = const Duration(milliseconds: 16),
  }) async {
    for (int i = 0; i < maxFrames; i++) {
      if (finder.evaluate().isEmpty) return;
      await tester.pump(step);
    }
  }

  Future<void> pumpScreen(WidgetTester tester, Widget home) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const <LocalizationsDelegate<Object>>[
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: home,
        ),
      ),
    );
    await tester.pump();
  }

  Future<int> addBank(String title) =>
      BankRepository(database).create(QuestionBank(title: title));

  Future<int> addQuestion(
    int bankId,
    String externalId,
    String text, {
    List<String> options = const <String>['Option A', 'Option B'],
  }) {
    return QuestionRepository(database).insert(
      Question(
        bankId: bankId,
        externalId: externalId,
        text: text,
        options: <QuestionOption>[
          for (int i = 0; i < options.length; i++)
            QuestionOption(position: i, text: options[i]),
        ],
        correctAnswerIndex: 0,
        explanation: 'Explanation for $text',
      ),
    );
  }

  Future<int> addGroup(int bankId, String name) {
    return StudyGroupRepository(database, LearningRepository(database))
        .create(StudyGroup(bankId: bankId, name: name));
  }

  Future<void> addMember(int groupId, int questionId) {
    return StudyGroupRepository(database, LearningRepository(database))
        .addQuestions(groupId, <int>[questionId]);
  }

  Future<void> answer(
    int questionId,
    int selectedIndex, {
    required bool correct,
    required DateTime at,
  }) {
    return LearningRepository(database).recordAnswer(
      questionId: questionId,
      selectedIndex: selectedIndex,
      correct: correct,
      now: at,
      masteryThreshold: 2,
    );
  }

  String buildBackupWithBackupBank() {
    const int stamp = 1764547200000;
    return jsonEncode(<String, Object?>{
      'format': 'KHIARATI_BACKUP_V1',
      'version': 2,
      'exportedAt': stamp,
      'tables': <String, Object?>{
        'banks': <Map<String, Object?>>[
          <String, Object?>{
            'id': 1,
            'title': 'Backup Bank',
            'description': '',
            'language': 'en',
            'created_at': stamp,
            'updated_at': stamp,
          },
        ],
        'questions': <Map<String, Object?>>[
          <String, Object?>{
            'id': 1,
            'bank_id': 1,
            'external_id': 'backup-q',
            'text': 'Backup question',
            'correct_index': 0,
            'explanation': 'Backup explanation',
            'topic': '',
            'difficulty': 'unspecified',
            'created_at': stamp,
            'updated_at': stamp,
          },
        ],
        'options': <Map<String, Object?>>[
          <String, Object?>{
            'id': 1,
            'question_id': 1,
            'position': 0,
            'text': 'Backup A',
          },
          <String, Object?>{
            'id': 2,
            'question_id': 1,
            'position': 1,
            'text': 'Backup B',
          },
        ],
        'question_stats': <Map<String, Object?>>[
          <String, Object?>{
            'question_id': 1,
            'total_attempts': 1,
            'correct_attempts': 1,
            'incorrect_attempts': 0,
            'consecutive_correct': 1,
            'consecutive_incorrect': 0,
            'is_mastered': 0,
            'last_attempted_at': stamp,
            'last_selected_index': 0,
            'first_attempted_at': stamp,
          },
        ],
        'attempts': <Map<String, Object?>>[
          <String, Object?>{
            'id': 1,
            'question_id': 1,
            'selected_index': 0,
            'is_correct': 1,
            'attempted_at': stamp,
          },
        ],
        'study_groups': <Map<String, Object?>>[
          <String, Object?>{
            'id': 1,
            'bank_id': 1,
            'name': 'Backup Group',
            'description': '',
            'color': null,
            'icon': null,
            'position': 0,
            'session_count': 0,
            'last_studied_at': null,
            'created_at': stamp,
            'updated_at': stamp,
          },
        ],
        'group_questions': <Map<String, Object?>>[
          <String, Object?>{
            'group_id': 1,
            'question_id': 1,
            'position': 0,
          },
        ],
      },
    });
  }

  testWidgets(
      'backup merge restore keeps local records and refreshes all providers',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 3000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final int localBankId = await addBank('Local Bank');
    final int localQuestionId =
        await addQuestion(localBankId, 'local-q', 'Local question');
    final int localGroupId = await addGroup(localBankId, 'Local Group');
    await addMember(localGroupId, localQuestionId);
    await answer(
      localQuestionId,
      0,
      correct: true,
      at: DateTime(2026, 1, 1),
    );
    await answer(
      localQuestionId,
      0,
      correct: true,
      at: DateTime(2026, 1, 2),
    );
    final String backup = buildBackupWithBackupBank();

    // Populate every provider cache before restoring.
    expect(await container.read(banksControllerProvider.future), hasLength(1));
    expect(
      (await container.read(statisticsProvider.future)).global.totalBanks,
      1,
    );
    expect((await container.read(bankByIdProvider(localBankId).future))!.title,
        'Local Bank');
    expect(
      await container.read(bankQuestionsProvider(localBankId).future),
      hasLength(1),
    );
    expect(
      (await container.read(studyPlanProvider(localBankId).future)).total,
      1,
    );
    expect(
      await container.read(groupSummariesProvider(localBankId).future),
      hasLength(1),
    );
    expect(
      await container.read(groupQuestionIdsProvider(localGroupId).future),
      <int>[localQuestionId],
    );
    expect(
      await container.read(importGroupTargetsProvider(null).future),
      hasLength(1),
    );

    await pumpScreen(tester, const SettingsScreen());
    await pumpUntil(tester, find.text('Restore data'));
    await tester.tap(find.text('Restore data'));
    await tester.pump();
    await pumpUntil(tester, find.text('Restore backup'));
    await tester.enterText(find.byType(TextField).last, backup);
    await tester.tap(find.text('Restore'));
    await tester.pump();
    await pumpUntil(tester, find.text('Backup restored'));

    final List<BankOverview> banks =
        await container.read(banksControllerProvider.future);
    expect(banks, hasLength(2));
    expect(
      banks.map((BankOverview b) => b.title).toSet(),
      <String>{'Local Bank', 'Backup Bank'},
    );
    final QuestionBank localBank =
        (await container.read(bankByIdProvider(localBankId).future))!;
    expect(localBank.title, 'Local Bank');
    final List<Question> localQuestions =
        await container.read(bankQuestionsProvider(localBankId).future);
    expect(localQuestions, hasLength(1));
    expect(localQuestions.single.id, localQuestionId);
    expect(localQuestions.single.text, 'Local question');

    final QuestionStats? localStats =
        await LearningRepository(database).statsForQuestion(localQuestionId);
    expect(localStats!.isMastered, isTrue);
    expect(localStats.totalAttempts, 2);
    expect(
      await LearningRepository(database).attemptsForQuestion(localQuestionId),
      hasLength(2),
    );

    final List<StudyGroup> localGroups =
        await StudyGroupRepository(database, LearningRepository(database))
            .forBank(localBankId);
    expect(localGroups, hasLength(1));
    expect(localGroups.single.name, 'Local Group');
    expect(
      await container.read(groupQuestionIdsProvider(localGroupId).future),
      <int>[localQuestionId],
    );

    final BankOverview backupBank =
        banks.firstWhere((BankOverview b) => b.title == 'Backup Bank');
    final int backupBankId = backupBank.bankId;
    expect(backupBankId, isNot(localBankId));
    final List<Question> backupQuestions =
        await container.read(bankQuestionsProvider(backupBankId).future);
    expect(backupQuestions, hasLength(1));
    expect(backupQuestions.single.text, 'Backup question');
    final List<GroupSummary> backupGroupSummaries =
        await container.read(groupSummariesProvider(backupBankId).future);
    expect(backupGroupSummaries, hasLength(1));
    expect(backupGroupSummaries.single.group.name, 'Backup Group');
    expect(
      await container.read(
        groupQuestionIdsProvider(backupGroupSummaries.single.group.id!).future,
      ),
      <int>[backupQuestions.single.id!],
    );

    final StatisticsSnapshot statistics =
        await container.read(statisticsProvider.future);
    expect(statistics.global.totalBanks, 2);
    expect(statistics.global.totalQuestions, 2);
    expect(statistics.global.totalAttempts, 3);
    expect(statistics.global.masteredQuestions, 1);

    final List<ImportGroupTarget> targets =
        await container.read(importGroupTargetsProvider(null).future);
    expect(targets, hasLength(2));
    expect(
      targets.map((ImportGroupTarget t) => t.groupName).toSet(),
      <String>{'Local Group', 'Backup Group'},
    );
  });

  testWidgets('failed restore keeps providers on the unchanged local database',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 3000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final int bankId = await addBank('Local Bank');
    final int questionId = await addQuestion(bankId, 'q1', 'Local question');
    await answer(questionId, 0, correct: true, at: DateTime(2026, 1, 1));

    expect(await container.read(banksControllerProvider.future), hasLength(1));
    expect(
      (await container.read(statisticsProvider.future)).global.totalQuestions,
      1,
    );
    expect(
      await container.read(bankQuestionsProvider(bankId).future),
      hasLength(1),
    );
    expect(
      (await container.read(studyPlanProvider(bankId).future)).total,
      1,
    );

    await pumpScreen(tester, const SettingsScreen());
    await pumpUntil(tester, find.text('Restore data'));
    await tester.tap(find.text('Restore data'));
    await tester.pump();
    await pumpUntil(tester, find.text('Restore backup'));
    await tester.enterText(
      find.byType(TextField).last,
      '{"format":"KHIARATI_BACKUP_V1","version":2,"tables":{"banks":[{"id":"bad"}]}}',
    );
    await tester.tap(find.text('Restore'));
    await tester.pump();
    await pumpUntil(tester, find.textContaining('Could not restore'));

    expect(await container.read(banksControllerProvider.future), hasLength(1));
    expect(
      (await container.read(statisticsProvider.future)).global.totalQuestions,
      1,
    );
    expect(
      (await container.read(bankQuestionsProvider(bankId).future)).single.text,
      'Local question',
    );
    expect(
      (await container.read(studyPlanProvider(bankId).future)).total,
      1,
    );
  });

  testWidgets('database wipe clears every database-dependent provider',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 3000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final int bankId = await addBank('Local Bank');
    final int questionId = await addQuestion(bankId, 'q1', 'Local question');
    final int groupId = await addGroup(bankId, 'Local Group');
    await addMember(groupId, questionId);
    await answer(questionId, 0, correct: true, at: DateTime(2026, 1, 1));

    expect(await container.read(banksControllerProvider.future), hasLength(1));
    expect(
      (await container.read(statisticsProvider.future)).global.totalQuestions,
      1,
    );
    expect((await container.read(bankByIdProvider(bankId).future)), isNotNull);
    expect(
      await container.read(bankQuestionsProvider(bankId).future),
      hasLength(1),
    );
    expect(
      (await container.read(studyPlanProvider(bankId).future)).total,
      1,
    );
    expect(
      await container.read(groupSummariesProvider(bankId).future),
      hasLength(1),
    );
    expect(
      await container.read(groupQuestionIdsProvider(groupId).future),
      <int>[questionId],
    );
    expect(
      await container.read(importGroupTargetsProvider(null).future),
      hasLength(1),
    );

    await pumpScreen(tester, const SettingsScreen());
    await pumpUntil(tester, find.text('Reset all data'));
    await tester.tap(find.text('Reset all data'));
    await tester.pump();
    await pumpUntil(tester, find.text('Delete everything?'));
    await tester.tap(find.text('Delete everything'));
    await tester.pump();
    await pumpUntil(tester, find.text('All data deleted'));

    expect(await container.read(banksControllerProvider.future), isEmpty);
    final StatisticsSnapshot statistics =
        await container.read(statisticsProvider.future);
    expect(statistics.global.totalBanks, 0);
    expect(statistics.global.totalQuestions, 0);
    expect(statistics.global.totalAttempts, 0);
    expect(await container.read(bankByIdProvider(bankId).future), isNull);
    expect(
      await container.read(bankQuestionsProvider(bankId).future),
      isEmpty,
    );
    expect((await container.read(studyPlanProvider(bankId).future)).total, 0);
    expect(
      await container.read(groupSummariesProvider(bankId).future),
      isEmpty,
    );
    expect(
      await container.read(groupQuestionIdsProvider(groupId).future),
      isEmpty,
    );
    expect(
      await container.read(importGroupTargetsProvider(null).future),
      isEmpty,
    );
  });

  testWidgets('question import refreshes bank, plan, group and statistics',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 3000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final int bankId = await addBank('Import Bank');
    final int existingQuestionId =
        await addQuestion(bankId, 'existing-1', 'Existing question');
    final int groupId = await addGroup(bankId, 'Group');
    await addMember(groupId, existingQuestionId);

    expect(
      (await container.read(banksControllerProvider.future))
          .single
          .totalQuestions,
      1,
    );
    expect(
      (await container.read(statisticsProvider.future)).global.totalQuestions,
      1,
    );
    expect(
      (await container.read(bankByIdProvider(bankId).future))!.title,
      'Import Bank',
    );
    expect(
      await container.read(bankQuestionsProvider(bankId).future),
      hasLength(1),
    );
    expect(
      (await container.read(studyPlanProvider(bankId).future)).total,
      1,
    );
    expect(
      (await container.read(groupSummariesProvider(bankId).future))
          .single
          .total,
      1,
    );
    expect(
      await container.read(groupQuestionIdsProvider(groupId).future),
      <int>[existingQuestionId],
    );
    expect(
      await container.read(importGroupTargetsProvider(null).future),
      hasLength(1),
    );

    final String payload = jsonEncode(<String, Object?>{
      'f': 'KQ2',
      'n': 'Import Bank',
      'l': 'en',
      'q': <Map<String, Object?>>[
        <String, Object?>{
          'i': 'new-1',
          't': 'New imported question',
          'o': <String>['A', 'B'],
          'a': 'A',
          'e': 'Imported explanation.',
        },
      ],
    });

    await pumpScreen(
      tester,
      ImportScreen(existingBankId: bankId, existingBankTitle: 'Import Bank'),
    );
    await pumpUntil(tester, find.text('Validate'));
    await tester.enterText(find.byType(TextField).first, payload);
    await tester.tap(find.text('Validate'));
    await pumpUntil(tester, find.text('Overview'));
    await tester.tap(find.text('Study group'));
    await tester.pump();
    await pumpUntil(tester, find.text('Choose a study group'));
    await tester.tap(find.text('Choose a study group'));
    await pumpUntil(tester, find.text('Group'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Group'));
    await tester.pump();
    await pumpUntil(tester, find.text('To add to the group'));
    await tester.ensureVisible(find.text('Import'));
    await tester.pump();
    await tester.tap(find.text('Import'));
    await pumpUntil(tester, find.text('Import complete'));

    final List<Question> storedQuestions =
        await container.read(bankQuestionsProvider(bankId).future);
    expect(storedQuestions, hasLength(2));
    expect(
      storedQuestions.map((Question q) => q.externalId).toSet(),
      <String>{'existing-1', 'new-1'},
    );
    final int newQuestionId =
        storedQuestions.firstWhere((Question q) => q.externalId == 'new-1').id!;
    expect(
      (await container.read(banksControllerProvider.future))
          .single
          .totalQuestions,
      2,
    );
    expect(
      (await container.read(statisticsProvider.future)).global.totalQuestions,
      2,
    );
    expect(
      (await container.read(studyPlanProvider(bankId).future)).total,
      2,
    );
    expect(
      (await container.read(groupSummariesProvider(bankId).future))
          .single
          .total,
      2,
    );
    expect(
      await container.read(groupQuestionIdsProvider(groupId).future),
      <int>[existingQuestionId, newQuestionId],
    );
    expect(
      (await container.read(bankByIdProvider(bankId).future))!.title,
      'Import Bank',
    );
    expect(
      await container.read(importGroupTargetsProvider(null).future),
      hasLength(1),
    );
  });

  testWidgets('group rename, question move and removal refresh providers',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 3000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final int bankId = await addBank('Groups Bank');
    final int q0 = await addQuestion(bankId, 'q0', 'Alpha question');
    final int q1 = await addQuestion(bankId, 'q1', 'Beta question');
    final int q2 = await addQuestion(bankId, 'q2', 'Gamma question');
    final int groupA = await addGroup(bankId, 'A');
    final int groupB = await addGroup(bankId, 'B');
    await addMember(groupA, q0);
    await addMember(groupA, q1);
    await addMember(groupB, q2);

    expect(
      await container.read(groupSummariesProvider(bankId).future),
      hasLength(2),
    );
    expect(
      await container.read(groupQuestionIdsProvider(groupA).future),
      <int>[q0, q1],
    );
    expect(
      await container.read(groupQuestionIdsProvider(groupB).future),
      <int>[q2],
    );
    expect(
      await container.read(importGroupTargetsProvider(null).future),
      hasLength(2),
    );

    await pumpScreen(
      tester,
      BankStudyScreen(bankId: bankId, bankTitle: 'Groups Bank'),
    );
    await pumpUntil(tester, find.text('A'));
    await tester.tap(find.text('A'));
    await tester.pump();
    await pumpUntil(tester, find.text('Edit study group'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.enterText(find.byType(TextField).first, 'Renamed A');
    final IconButton saveButton = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.check),
    );
    saveButton.onPressed!();
    await tester.pump(const Duration(milliseconds: 400));
    await pumpUntilGone(tester, find.text('Edit study group'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Renamed A'), findsOneWidget);

    final List<GroupSummary> renamedSummaries =
        await container.read(groupSummariesProvider(bankId).future);
    expect(
      renamedSummaries.map((GroupSummary s) => s.group.name),
      contains('Renamed A'),
    );
    final List<ImportGroupTarget> renamedTargets =
        await container.read(importGroupTargetsProvider(null).future);
    expect(
      renamedTargets.map((ImportGroupTarget t) => t.groupName),
      contains('Renamed A'),
    );

    await tester.tap(find.text('Renamed A'));
    await tester.pump();
    await pumpUntil(tester, find.text('Edit study group'));
    await tester.pump(const Duration(milliseconds: 400));
    await pumpUntil(tester, find.text('Alpha question'));
    await tester.pump(const Duration(milliseconds: 100));

    // Move q0 from Renamed A to B.
    await tester.tap(find.byType(PopupMenuButton<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Move to another group'));
    await tester.pumpAndSettle();
    await pumpUntil(tester, find.text('B'));
    await tester.tap(find.text('B'));
    await tester.pump(const Duration(milliseconds: 400));
    await pumpUntil(tester, find.text('Question moved'));
    await tester.pump(const Duration(milliseconds: 300));

    expect(
      await container.read(groupQuestionIdsProvider(groupA).future),
      <int>[q1],
    );
    expect(
      await container.read(groupQuestionIdsProvider(groupB).future),
      <int>[q2, q0],
    );
    final List<GroupSummary> movedSummaries =
        await container.read(groupSummariesProvider(bankId).future);
    expect(
      movedSummaries.firstWhere((GroupSummary s) => s.group.id == groupA).total,
      1,
    );
    expect(
      movedSummaries.firstWhere((GroupSummary s) => s.group.id == groupB).total,
      2,
    );

    // Remove the remaining q1 from Renamed A.
    await tester.tap(find.byType(PopupMenuButton<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove from group'));
    await tester.pump(const Duration(milliseconds: 400));
    await pumpUntil(tester, find.text('Question removed from group'));

    expect(
      await container.read(groupQuestionIdsProvider(groupA).future),
      isEmpty,
    );
    final List<GroupSummary> removedSummaries =
        await container.read(groupSummariesProvider(bankId).future);
    expect(
      removedSummaries
          .firstWhere((GroupSummary s) => s.group.id == groupA)
          .total,
      0,
    );
  });

  testWidgets('answering a quiz refreshes learning progress providers',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 3000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final int bankId = await addBank('Progress Bank');
    final int questionId = await addQuestion(bankId, 'q1', 'Progress question');
    final int groupId = await addGroup(bankId, 'Progress Group');
    await addMember(groupId, questionId);

    expect(
      (await container.read(banksControllerProvider.future))
          .single
          .attemptedQuestions,
      0,
    );
    expect(
      (await container.read(statisticsProvider.future)).global.totalAttempts,
      0,
    );
    expect(
      (await container.read(studyPlanProvider(bankId).future))
          .statsByQuestionId[questionId],
      isNull,
    );
    expect(
      (await container.read(groupSummariesProvider(bankId).future))
          .single
          .attempted,
      0,
    );

    await pumpScreen(
      tester,
      BankStudyScreen(bankId: bankId, bankTitle: 'Progress Bank'),
    );
    await pumpUntil(tester, find.text('Start studying'));
    await tester.tap(find.text('Start studying'));
    await pumpUntil(tester, find.text('Progress question'));
    await tester.tap(find.text('Option A'));
    await tester.pump();
    await tester.tap(find.text('Check answer'));
    await pumpUntil(tester, find.text('Correct'));
    await tester.tap(find.text('Finish'));
    await pumpUntil(tester, find.text('Done'));
    await tester.tap(find.text('Done'));
    await tester.pump();
    await pumpUntilGone(tester, find.text('Done'));
    await tester.pump(const Duration(milliseconds: 100));

    final List<BankOverview> banks =
        await container.read(banksControllerProvider.future);
    expect(banks.single.attemptedQuestions, 1);
    final StatisticsSnapshot statistics =
        await container.read(statisticsProvider.future);
    expect(statistics.global.totalAttempts, 1);
    expect(statistics.global.correctAttempts, 1);
    final StudyPlan plan =
        await container.read(studyPlanProvider(bankId).future);
    expect(plan.statsByQuestionId[questionId]!.totalAttempts, 1);
    final List<GroupSummary> summaries =
        await container.read(groupSummariesProvider(bankId).future);
    expect(summaries.single.attempted, 1);
  });
}
