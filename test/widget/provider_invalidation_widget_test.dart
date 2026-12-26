import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:khiarati/app/providers.dart';
import 'package:khiarati/data/database/app_database.dart';
import 'package:khiarati/data/repositories/bank_repository.dart';
import 'package:khiarati/data/repositories/learning_repository.dart';
import 'package:khiarati/data/repositories/question_repository.dart';
import 'package:khiarati/data/repositories/study_group_repository.dart';
import 'package:khiarati/domain/entities/app_preferences.dart';
import 'package:khiarati/domain/entities/bank_overview.dart';
import 'package:khiarati/domain/entities/app_settings.dart';
import 'package:khiarati/domain/entities/material.dart';
import 'package:khiarati/domain/entities/question.dart';
import 'package:khiarati/domain/entities/question_bank.dart';
import 'package:khiarati/domain/entities/study_group.dart';
import 'package:khiarati/domain/entities/study_mode.dart';
import 'package:khiarati/features/materials/materials_screen.dart';
import 'package:khiarati/features/question_banks/browse_questions_screen.dart';
import 'package:khiarati/features/quiz/quiz_screen.dart';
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
      overrides: [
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

  Future<void> pumpScreen(WidgetTester tester, Widget home) async {
    await tester.binding.setSurfaceSize(const Size(800, 3200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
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

  Future<int> seedLocal() async {
    final BankRepository banks = BankRepository(database);
    final QuestionRepository questions = QuestionRepository(database);
    final LearningRepository learning = LearningRepository(database);
    final StudyGroupRepository groups =
        StudyGroupRepository(database, learning);
    final int bankId =
        await banks.create(const QuestionBank(title: 'Local Bank'));
    final int questionId = await questions.insert(
      Question(
        bankId: bankId,
        externalId: 'local-q',
        text: 'Local question',
        options: const <QuestionOption>[
          QuestionOption(position: 0, text: 'Option A'),
          QuestionOption(position: 1, text: 'Option B'),
        ],
        correctAnswerIndex: 0,
        explanation: 'Because.',
      ),
    );
    final int groupId =
        await groups.create(StudyGroup(bankId: bankId, name: 'Local Group'));
    await groups.addQuestions(groupId, <int>[questionId]);
    for (int i = 0; i < 2; i++) {
      await learning.recordAnswer(
        questionId: questionId,
        selectedIndex: 0,
        correct: true,
        now: DateTime(2026, 1, 1 + i),
        masteryThreshold: 2,
      );
    }
    return bankId;
  }

  String backupJson() {
    const int stamp = 1764547200000;
    return jsonEncode(<String, Object?>{
      'format': 'KHIARATI_BACKUP_V1',
      'schemaVersion': 2,
      'version': 9,
      'exportedAt': stamp,
      'tables': <String, Object?>{
        'materials': <Map<String, Object?>>[
          <String, Object?>{
            'id': 1,
            'title': 'Backup Material',
            'description': '',
            'source_kind': '',
            'source_text': '',
            'source_file_name': '',
            'source_file_path': '',
            'icon': '',
            'created_at': stamp,
            'updated_at': stamp,
          },
        ],
        'banks': <Map<String, Object?>>[
          <String, Object?>{
            'id': 1,
            'material_id': 1,
            'title': 'Backup Bank',
            'description': '',
            'language': 'en',
            'question_type': 'multipleChoice',
            'resource_kind': 'questions',
            'target_count': 0,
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
            'answer_text': '',
            'accepted_answers': '[]',
            'learning_objective': '',
            'source_language': '',
            'target_language': '',
            'dedupe_key': '',
            'topic': '',
            'difficulty': 'unspecified',
            'lecture_id': null,
            'question_type': 'mcq',
            'is_deleted': 0,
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

  testWidgets('restore invalidates every database-dependent provider',
      (WidgetTester tester) async {
    final int localBankId = await seedLocal();
    final String backup = backupJson();

    expect(await container.read(banksControllerProvider.future), hasLength(1));
    expect(
      (await container.read(statisticsProvider.future)).global.totalBanks,
      1,
    );
    expect(
      (await container.read(bankByIdProvider(localBankId).future))!.title,
      'Local Bank',
    );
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

    await pumpScreen(tester, const SettingsScreen());
    await pumpUntil(tester, find.text('Restore data'));
    await tester.tap(find.text('Restore data'));
    await tester.pump();
    await pumpUntil(tester, find.text('Restore backup'));
    await tester.enterText(find.byType(TextField).last, backup);
    await tester.tap(find.text('Restore'));
    await tester.pump();
    await pumpUntil(tester, find.text('Restore (merge safely)'));
    await tester.tap(find.text('Restore (merge safely)'));
    await tester.pump();
    await pumpUntil(tester, find.textContaining('Restored'));

    final banks = await container.read(banksControllerProvider.future);
    expect(banks, hasLength(2));
    expect(
      banks.map((BankOverview b) => b.title).toSet(),
      <String>{'Local Bank', 'Backup Bank'},
    );
    final backupBank =
        banks.firstWhere((BankOverview b) => b.title == 'Backup Bank');
    final int backupBankId = backupBank.bankId;
    expect(
      await container.read(bankQuestionsProvider(backupBankId).future),
      hasLength(1),
    );
    expect(
      await container.read(groupSummariesProvider(backupBankId).future),
      hasLength(1),
    );
    final stats = await container.read(statisticsProvider.future);
    expect(stats.global.totalBanks, 2);
    expect(stats.global.totalQuestions, 2);
    expect(stats.global.totalAttempts, 3);
    expect(
      (await container.read(studyPlanProvider(localBankId).future)).total,
      1,
    );
  });

  testWidgets('reset all data invalidates every database-dependent provider',
      (WidgetTester tester) async {
    final int bankId = await seedLocal();
    expect(await container.read(banksControllerProvider.future), hasLength(1));
    expect(
      await container.read(bankQuestionsProvider(bankId).future),
      hasLength(1),
    );
    expect(
      (await container.read(statisticsProvider.future)).global.totalAttempts,
      2,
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
    expect(
      await container.read(bankQuestionsProvider(bankId).future),
      isEmpty,
    );
    final stats = await container.read(statisticsProvider.future);
    expect(stats.global.totalBanks, 0);
    expect(stats.global.totalQuestions, 0);
    expect(stats.global.totalAttempts, 0);
  });

  testWidgets('answering a quiz question invalidates learning progress caches',
      (WidgetTester tester) async {
    final BankRepository banks = BankRepository(database);
    final QuestionRepository questions = QuestionRepository(database);
    final int bankId =
        await banks.create(const QuestionBank(title: 'Progress Bank'));
    await questions.insert(
      Question(
        bankId: bankId,
        externalId: 'progress-q',
        text: 'Progress question',
        options: const <QuestionOption>[
          QuestionOption(position: 0, text: 'Option A'),
          QuestionOption(position: 1, text: 'Option B'),
        ],
        correctAnswerIndex: 0,
      ),
    );
    expect(
      (await container.read(statisticsProvider.future)).global.totalAttempts,
      0,
    );
    expect(
      (await container.read(studyPlanProvider(bankId).future))
          .statsByQuestionId,
      isEmpty,
    );

    await tester.binding.setSurfaceSize(const Size(800, 2000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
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
          home: QuizScreen(
            bankId: bankId,
            bankTitle: 'Progress Bank',
            mode: StudyMode.allQuestions,
            randomOrder: false,
          ),
        ),
      ),
    );
    await tester.pump();
    await pumpUntil(tester, find.text('Progress question'));
    await tester.tap(find.text('Option A'));
    await tester.pump();
    await tester.tap(find.text('Check answer'));
    await tester.pump();
    await pumpUntil(tester, find.text('Correct'));

    expect(
      (await container.read(statisticsProvider.future)).global.totalAttempts,
      1,
    );
    expect(
      (await container.read(studyPlanProvider(bankId).future))
          .statsByQuestionId,
      isNotEmpty,
    );
  });

  testWidgets('bookmarking in browse refreshes all bookmark providers',
      (WidgetTester tester) async {
    final int bankId = await seedLocal();
    final int questionId =
        (await QuestionRepository(database).getByBank(bankId)).single.id!;
    expect(await container.read(bookmarkedIdsProvider(bankId).future), isEmpty);
    expect(
      await container.read(activeBookmarkedIdsProvider(bankId).future),
      isEmpty,
    );
    expect(
      await container.read(activeBookmarkedIdsProvider(null).future),
      isEmpty,
    );

    await pumpScreen(
      tester,
      BrowseQuestionsScreen(bankId: bankId, bankTitle: 'Local Bank'),
    );
    await pumpUntil(tester, find.text('Local question'));
    await tester.tap(find.byIcon(LucideIcons.bookmark).first);
    await tester.pump();
    for (int i = 0; i < 100; i++) {
      final Set<int>? bookmarked =
          container.read(bookmarkedIdsProvider(bankId)).value;
      if (bookmarked != null && bookmarked.contains(questionId)) break;
      await tester.pump(const Duration(milliseconds: 16));
    }

    expect(
      await container.read(bookmarkedIdsProvider(bankId).future),
      contains(questionId),
    );
    expect(
      await container.read(activeBookmarkedIdsProvider(bankId).future),
      contains(questionId),
    );
    expect(
      await container.read(activeBookmarkedIdsProvider(null).future),
      contains(questionId),
    );
  });

  testWidgets('renaming a material refreshes overview and statistics caches',
      (WidgetTester tester) async {
    final BankRepository banks = BankRepository(database);
    final int materialId =
        await banks.createMaterial(const StudyMaterial(title: 'Old Subject'));
    final int bankId = await banks.create(
      QuestionBank(title: 'Material Bank', materialId: materialId),
    );
    expect(
      (await container.read(banksControllerProvider.future))
          .single
          .materialTitle,
      'Old Subject',
    );
    expect(
      (await container.read(materialBanksProvider(materialId).future))
          .single
          .materialTitle,
      'Old Subject',
    );
    expect(
      (await container.read(statisticsProvider.future))
          .banks
          .single
          .materialTitle,
      'Old Subject',
    );
    expect(bankId, greaterThan(0));

    await pumpScreen(tester, const MaterialsScreen());
    await pumpUntil(tester, find.text('Old Subject'));
    await tester.tap(find.byTooltip('Material options'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Rename'));
    await tester.pump();
    await pumpUntil(tester, find.byType(AlertDialog));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      'New Subject',
    );
    await tester.tap(find.text('Save'));
    await tester.pump();
    for (int i = 0; i < 100; i++) {
      if (find.byType(AlertDialog).evaluate().isEmpty) break;
      await tester.pump(const Duration(milliseconds: 16));
    }
    await pumpUntil(tester, find.text('New Subject'));

    expect(
      (await container.read(materialsProvider.future)).single.material.title,
      'New Subject',
    );
    expect(
      (await container.read(banksControllerProvider.future))
          .single
          .materialTitle,
      'New Subject',
    );
    expect(
      (await container.read(materialBanksProvider(materialId).future))
          .single
          .materialTitle,
      'New Subject',
    );
    expect(
      (await container.read(statisticsProvider.future))
          .banks
          .single
          .materialTitle,
      'New Subject',
    );
  });

  testWidgets('deleting a material invalidates all dependent caches',
      (WidgetTester tester) async {
    final BankRepository banks = BankRepository(database);
    final QuestionRepository questions = QuestionRepository(database);
    final int materialId = await banks
        .createMaterial(const StudyMaterial(title: 'Delete Subject'));
    final int bankId = await banks.create(
      QuestionBank(title: 'Delete Bank', materialId: materialId),
    );
    await questions.insert(
      Question(
        bankId: bankId,
        externalId: 'delete-q',
        text: 'Delete question',
        options: const <QuestionOption>[
          QuestionOption(position: 0, text: 'A'),
          QuestionOption(position: 1, text: 'B'),
        ],
        correctAnswerIndex: 0,
      ),
    );
    expect(
      (await container.read(studyPlanProvider(bankId).future)).total,
      1,
    );
    expect(
      (await container.read(bankByIdProvider(bankId).future))!.title,
      'Delete Bank',
    );
    expect(
      (await container.read(materialBanksProvider(materialId).future)),
      hasLength(1),
    );

    await pumpScreen(tester, const MaterialsScreen());
    await pumpUntil(tester, find.text('Delete Subject'));
    await tester.tap(find.byTooltip('Material options'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Delete'));
    await tester.pump();
    await pumpUntil(tester, find.text('Delete material?'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Delete').last);
    await tester.pump();
    for (int i = 0; i < 100; i++) {
      if (find.byType(AlertDialog).evaluate().isEmpty) break;
      await tester.pump(const Duration(milliseconds: 16));
    }
    await pumpUntil(tester, find.text('Material deleted'));

    expect(await container.read(materialsProvider.future), isEmpty);
    expect(await container.read(banksControllerProvider.future), isEmpty);
    expect(
      await container.read(materialBanksProvider(materialId).future),
      isEmpty,
    );
    expect(
      (await container.read(studyPlanProvider(bankId).future)).total,
      0,
    );
    expect(await container.read(bankByIdProvider(bankId).future), isNull);
    expect(
      (await container.read(statisticsProvider.future)).global.totalBanks,
      0,
    );
    expect(
      (await container.read(statisticsProvider.future)).global.totalQuestions,
      0,
    );
  });
}
