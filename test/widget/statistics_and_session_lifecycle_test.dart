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
import 'package:khiarati/data/repositories/statistics_repository.dart';
import 'package:khiarati/data/repositories/study_group_repository.dart';
import 'package:khiarati/domain/entities/app_preferences.dart';
import 'package:khiarati/domain/entities/app_settings.dart';
import 'package:khiarati/domain/entities/question.dart';
import 'package:khiarati/domain/entities/question_bank.dart';
import 'package:khiarati/domain/entities/statistics.dart';
import 'package:khiarati/domain/entities/study_group.dart';
import 'package:khiarati/domain/entities/study_mode.dart';
import 'package:khiarati/features/import_questions/import_screen.dart';
import 'package:khiarati/features/question_banks/bank_study_screen.dart';
import 'package:khiarati/features/question_banks/banks_screen.dart';
import 'package:khiarati/features/quiz/quiz_screen.dart';
import 'package:khiarati/features/statistics/statistics_screen.dart';
import 'package:khiarati/l10n/app_localizations.dart';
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
    dir = await Directory.systemTemp.createTemp('khiarati_lifecycle');
    database = await AppDatabase.open(
      factory: databaseFactoryFfiNoIsolate,
      path: p.join(dir.path, 'lifecycle.db'),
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

  Future<void> pumpFrames(WidgetTester tester) async {
    for (int i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  Future<void> useTallSurface(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 3000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
  }

  Future<void> pumpScreen(
    WidgetTester tester,
    Widget home, {
    List<Override> overrides = const <Override>[],
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          appDatabaseProvider.overrideWithValue(database),
          bootstrapSettingsProvider.overrideWithValue(
            const AppSettings(
              language: AppLanguage.english,
              defaultStudyMode: StudyMode.allQuestions,
            ),
          ),
          ...overrides,
        ],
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

  Future<int> addQuestion(int bankId, String text) {
    return questions.insert(
      Question(
        bankId: bankId,
        externalId: 'q-${text.hashCode}',
        text: text,
        options: const <QuestionOption>[
          QuestionOption(position: 0, text: 'Option A'),
          QuestionOption(position: 1, text: 'Option B'),
        ],
        correctAnswerIndex: 0,
      ),
    );
  }

  Future<Map<String, Object?>> groupRow(int groupId) async {
    final List<Map<String, Object?>> rows = await database.db.query(
      'study_groups',
      where: 'id = ?',
      whereArgs: <Object?>[groupId],
      limit: 1,
    );
    return rows.first;
  }

  testWidgets('empty statistics offers import and never shows Retry',
      (WidgetTester tester) async {
    await pumpScreen(tester, const StatisticsScreen());
    await pumpUntil(tester, find.text('No statistics yet'));

    expect(find.text('No statistics yet'), findsOneWidget);
    expect(find.text('Import questions'), findsOneWidget);
    expect(find.text('Start studying'), findsNothing);
    expect(find.text('Retry'), findsNothing);

    await tester.tap(find.text('Import questions'));
    await tester.pump();
    await pumpUntil(tester, find.byType(ImportScreen));
    expect(find.byType(ImportScreen), findsOneWidget);
  });

  testWidgets('statistics with content but no attempts offers study navigation',
      (WidgetTester tester) async {
    final int bankId =
        await banks.create(const QuestionBank(title: 'Empty progress bank'));
    await addQuestion(bankId, 'Question without attempts');

    await pumpScreen(tester, const StatisticsScreen());
    await pumpUntil(tester, find.text('No statistics yet'));

    expect(find.text('Start studying'), findsOneWidget);
    expect(find.text('Import questions'), findsNothing);
    expect(find.text('Retry'), findsNothing);

    await tester.tap(find.text('Start studying'));
    await tester.pump();
    await pumpUntil(tester, find.byType(BanksScreen));
    await pumpUntil(tester, find.text('Empty progress bank'));
    expect(find.byType(BanksScreen), findsOneWidget);
    expect(find.text('Empty progress bank'), findsWidgets);
  });

  testWidgets('statistics failure still offers Retry', (
    WidgetTester tester,
  ) async {
    await pumpScreen(
      tester,
      const StatisticsScreen(),
      overrides: <Override>[
        statisticsRepositoryProvider.overrideWithValue(
          _FailingStatisticsRepository(database),
        ),
      ],
    );
    await pumpUntil(tester, find.text('Something went wrong'));

    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Import questions'), findsNothing);
    expect(find.text('Start studying'), findsNothing);
  });

  testWidgets('successful group study records one session after quiz opens',
      (WidgetTester tester) async {
    await useTallSurface(tester);
    final int bankId =
        await banks.create(const QuestionBank(title: 'Group bank'));
    final int questionId = await addQuestion(bankId, 'Group question');
    final int groupId =
        await groups.create(StudyGroup(bankId: bankId, name: 'Group'));
    await groups.addQuestions(groupId, <int>[questionId]);
    await groups.recordSessionStart(groupId, now: DateTime(2026, 1, 1));
    await groups.recordSessionStart(groupId, now: DateTime(2026, 1, 2));

    await pumpScreen(
      tester,
      BankStudyScreen(bankId: bankId, bankTitle: 'Group bank'),
    );
    await pumpUntil(tester, find.text('Study group'));
    await tester.tap(find.text('Study group'));
    await pumpUntil(tester, find.text('Group question'));
    await pumpFrames(tester);

    final Map<String, Object?> row = await groupRow(groupId);
    expect(row['session_count'], 3);
    expect(
      (row['last_studied_at'] as int),
      greaterThan(DateTime(2026, 1, 2).millisecondsSinceEpoch),
    );
    expect(find.byType(QuizScreen), findsOneWidget);
  });

  testWidgets('empty group cannot start a session and keeps session count',
      (WidgetTester tester) async {
    await useTallSurface(tester);
    final int bankId =
        await banks.create(const QuestionBank(title: 'Empty group bank'));
    await addQuestion(bankId, 'Unrelated question');
    final int groupId =
        await groups.create(StudyGroup(bankId: bankId, name: 'Empty group'));
    await groups.recordSessionStart(groupId, now: DateTime(2026, 2, 1));

    await pumpScreen(
      tester,
      BankStudyScreen(bankId: bankId, bankTitle: 'Empty group bank'),
    );
    await pumpUntil(tester, find.text('Empty group'));
    final FilledButton studyButton = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Study group'),
    );
    expect(studyButton.onPressed, isNull);

    final Map<String, Object?> row = await groupRow(groupId);
    expect(row['session_count'], 1);
    expect(
      row['last_studied_at'],
      DateTime(2026, 2, 1).millisecondsSinceEpoch,
    );
  });

  testWidgets('deleted questions in a group do not start or count a session',
      (WidgetTester tester) async {
    await useTallSurface(tester);
    final int bankId =
        await banks.create(const QuestionBank(title: 'Deleted question bank'));
    final int questionId = await addQuestion(bankId, 'Soon deleted question');
    final int groupId =
        await groups.create(StudyGroup(bankId: bankId, name: 'Stale group'));
    await groups.addQuestions(groupId, <int>[questionId]);
    await groups.recordSessionStart(groupId, now: DateTime(2026, 3, 1));

    await pumpScreen(
      tester,
      BankStudyScreen(bankId: bankId, bankTitle: 'Deleted question bank'),
    );
    await pumpUntil(tester, find.text('Stale group'));

    // Delete the question behind the cached group summary.
    await database.db.delete(
      'questions',
      where: 'id = ?',
      whereArgs: <Object?>[questionId],
    );

    await tester.tap(find.text('Study group'));
    await pumpFrames(tester);

    expect(find.byType(QuizScreen), findsNothing);
    expect(find.text('No questions in this group yet.'), findsOneWidget);
    final Map<String, Object?> row = await groupRow(groupId);
    expect(row['session_count'], 1);
    expect(
      row['last_studied_at'],
      DateTime(2026, 3, 1).millisecondsSinceEpoch,
    );
  });

  testWidgets(
      'failed quiz initialization does not count until a retry succeeds',
      (WidgetTester tester) async {
    await useTallSurface(tester);
    final int bankId =
        await banks.create(const QuestionBank(title: 'Fail init bank'));
    final int questionId = await addQuestion(bankId, 'Retry group question');
    final int groupId =
        await groups.create(StudyGroup(bankId: bankId, name: 'Retry group'));
    await groups.addQuestions(groupId, <int>[questionId]);
    await groups.recordSessionStart(groupId, now: DateTime(2026, 4, 1));
    await groups.recordSessionStart(groupId, now: DateTime(2026, 4, 2));
    final _FailOnceQuestionRepository repository =
        _FailOnceQuestionRepository(database, failOnCall: 3);

    await pumpScreen(
      tester,
      BankStudyScreen(bankId: bankId, bankTitle: 'Fail init bank'),
      overrides: <Override>[
        questionRepositoryProvider.overrideWithValue(repository),
      ],
    );
    await pumpUntil(tester, find.text('Study group'));
    await tester.tap(find.text('Study group'));
    await pumpUntil(tester, find.text('Something went wrong'));
    await pumpFrames(tester);

    expect(find.byType(QuizScreen), findsOneWidget);
    Map<String, Object?> row = await groupRow(groupId);
    expect(row['session_count'], 2);
    expect(
      row['last_studied_at'],
      DateTime(2026, 4, 2).millisecondsSinceEpoch,
    );

    await tester.tap(find.text('Retry'));
    await pumpUntil(tester, find.text('Retry group question'));
    await pumpFrames(tester);

    row = await groupRow(groupId);
    expect(row['session_count'], 3);
    expect(
      (row['last_studied_at'] as int),
      greaterThan(DateTime(2026, 4, 2).millisecondsSinceEpoch),
    );
  });
}

class _FailingStatisticsRepository extends StatisticsRepository {
  _FailingStatisticsRepository(AppDatabase database)
      : super(database, BankRepository(database));

  @override
  Future<StatisticsSnapshot> snapshot({
    DateTime? now,
    int recentDays = 7,
    int weakLimit = 8,
  }) {
    return Future<StatisticsSnapshot>.error(StateError('statistics failed'));
  }
}

class _FailOnceQuestionRepository extends QuestionRepository {
  _FailOnceQuestionRepository(super.database, {required this.failOnCall});

  final int failOnCall;
  int calls = 0;

  @override
  Future<List<Question>> getByBank(int bankId) {
    calls++;
    if (calls == failOnCall) {
      return Future<List<Question>>.error(StateError('quiz load failed'));
    }
    return super.getByBank(bankId);
  }
}
