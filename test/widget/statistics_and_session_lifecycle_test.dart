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
import 'package:khiarati/domain/entities/question_type.dart';
import 'package:khiarati/domain/entities/study_mode.dart';
import 'package:khiarati/features/import_questions/import_screen.dart';
import 'package:khiarati/features/materials/materials_screen.dart';
import 'package:khiarati/features/question_banks/bank_study_screen.dart';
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
    List<Object> overrides = const <Object>[],
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(database),
          bootstrapSettingsProvider.overrideWithValue(
            const AppSettings(language: AppLanguage.english),
          ),
          ...overrides.cast(),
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

  testWidgets('empty statistics offers import and never shows Retry', (
    WidgetTester tester,
  ) async {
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

  testWidgets(
    'statistics with content but no attempts offers study navigation',
    (WidgetTester tester) async {
      final int bankId = await banks.create(
        const QuestionBank(title: 'Empty progress bank'),
      );
      await addQuestion(bankId, 'Question without attempts');

      await pumpScreen(tester, const StatisticsScreen());
      await pumpUntil(tester, find.text('No statistics yet'));

      expect(find.text('Start studying'), findsOneWidget);
      expect(find.text('Import questions'), findsNothing);
      expect(find.text('Retry'), findsNothing);

      await tester.tap(find.text('Start studying'));
      await tester.pump();
      await pumpUntil(tester, find.byType(MaterialsScreen));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(MaterialsScreen), findsOneWidget);
      expect(find.text('Empty progress bank'), findsWidgets);
    },
  );

  testWidgets('statistics failure still offers Retry', (
    WidgetTester tester,
  ) async {
    await pumpScreen(
      tester,
      const StatisticsScreen(),
      overrides: [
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

  testWidgets('successful group study records one session after quiz opens', (
    WidgetTester tester,
  ) async {
    await useTallSurface(tester);
    final int bankId = await banks.create(
      const QuestionBank(title: 'Group bank'),
    );
    final int questionId = await addQuestion(bankId, 'Group question');
    final int groupId = await groups.create(
      StudyGroup(bankId: bankId, name: 'Group'),
    );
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

  testWidgets('deleted questions in a group do not start or count a session', (
    WidgetTester tester,
  ) async {
    await useTallSurface(tester);
    final int bankId = await banks.create(
      const QuestionBank(title: 'Deleted question bank'),
    );
    final int questionId = await addQuestion(bankId, 'Soon deleted question');
    final int groupId = await groups.create(
      StudyGroup(bankId: bankId, name: 'Stale group'),
    );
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
    final Map<String, Object?> row = await groupRow(groupId);
    expect(row['session_count'], 1);
    expect(row['last_studied_at'], DateTime(2026, 3, 1).millisecondsSinceEpoch);
  });

  testWidgets(
    'successful quiz load invokes onSessionStarted exactly once',
    (WidgetTester tester) async {
      await useTallSurface(tester);
      final int bankId = await banks.create(
        const QuestionBank(title: 'Fail init bank'),
      );
      final int questionId = await addQuestion(bankId, 'Retry group question');
      final int groupId = await groups.create(
        StudyGroup(bankId: bankId, name: 'Retry group'),
      );
      await groups.addQuestions(groupId, <int>[questionId]);
      await groups.recordSessionStart(groupId, now: DateTime(2026, 4, 1));
      await groups.recordSessionStart(groupId, now: DateTime(2026, 4, 2));

      int sessionStarts = 0;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(database),
            bootstrapSettingsProvider.overrideWithValue(
              const AppSettings(language: AppLanguage.english),
            ),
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
            home: QuizScreen(
              bankId: bankId,
              bankTitle: 'Retry group',
              mode: StudyMode.allQuestions,
              randomOrder: false,
              restrictToQuestionIds: <int>[questionId],
              onSessionStarted: () async {
                sessionStarts++;
              },
            ),
          ),
        ),
      );
      await tester.pump();
      await pumpUntil(tester, find.text('Retry group question'));
      await pumpFrames(tester);
      expect(sessionStarts, 1);
      expect(find.text('Retry group question'), findsOneWidget);
    },
  );

  testWidgets('error then Retry loads the quiz and counts exactly once', (
    WidgetTester tester,
  ) async {
    await useTallSurface(tester);
    final int bankId = await banks.create(
      const QuestionBank(title: 'Retry load bank'),
    );
    final int questionId = await addQuestion(bankId, 'Retryable question');
    int sessionStarts = 0;
    final _FailOnceQuestionRepository repository = _FailOnceQuestionRepository(
      database,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(database),
          bootstrapSettingsProvider.overrideWithValue(
            const AppSettings(language: AppLanguage.english),
          ),
          questionRepositoryProvider.overrideWithValue(repository),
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
          home: QuizScreen(
            bankId: bankId,
            bankTitle: 'Retry load',
            mode: StudyMode.allQuestions,
            randomOrder: false,
            onSessionStarted: () async {
              sessionStarts++;
            },
          ),
        ),
      ),
    );
    await tester.pump();
    await pumpUntil(tester, find.text('Something went wrong'));
    expect(sessionStarts, 0);

    repository.failNext = false;
    await tester.tap(find.text('Retry'));
    await tester.pump();
    await pumpUntil(tester, find.text('Retryable question'));
    await pumpFrames(tester);
    expect(sessionStarts, 1);
    expect(questionId, greaterThan(0));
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
    int? bankId,
  }) {
    return Future<StatisticsSnapshot>.error(StateError('statistics failed'));
  }
}

class _FailOnceQuestionRepository extends QuestionRepository {
  _FailOnceQuestionRepository(super.database);

  bool failNext = true;

  @override
  Future<List<Question>> getByBank(
    int bankId, {
    bool includeDeleted = false,
    QuestionType? type,
  }) {
    if (failNext) {
      failNext = false;
      return Future<List<Question>>.error(StateError('quiz load failed'));
    }
    return super.getByBank(bankId, includeDeleted: includeDeleted, type: type);
  }
}
