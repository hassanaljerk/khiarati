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
import 'package:khiarati/domain/entities/question.dart';
import 'package:khiarati/domain/entities/question_bank.dart';
import 'package:khiarati/domain/entities/study_group.dart';
import 'package:khiarati/domain/entities/study_mode.dart';
import 'package:khiarati/features/question_banks/bank_study_screen.dart';
import 'package:khiarati/features/quiz/quiz_screen.dart';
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
    dir = await Directory.systemTemp.createTemp('khiarati_default_mode');
    database = await AppDatabase.open(
      factory: databaseFactoryFfiNoIsolate,
      path: p.join(dir.path, 'default_mode.db'),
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

  Future<int> seedBank() async {
    final int bankId = await banks.create(
      const QuestionBank(title: 'Mode bank'),
    );
    final List<String> texts = <String>[
      'Mastered question',
      'Wrong question',
      'New question',
    ];
    final List<int> ids = <int>[];
    for (int i = 0; i < texts.length; i++) {
      ids.add(
        await questions.insert(
          Question(
            bankId: bankId,
            externalId: 'q$i',
            text: texts[i],
            options: const <QuestionOption>[
              QuestionOption(position: 0, text: 'A'),
              QuestionOption(position: 1, text: 'B'),
            ],
            correctAnswerIndex: 0,
          ),
        ),
      );
    }
    for (int i = 0; i < 2; i++) {
      await learning.recordAnswer(
        questionId: ids[0],
        selectedIndex: 0,
        correct: true,
        now: DateTime(2026, 5, 1, 10, i),
        masteryThreshold: 2,
      );
    }
    await learning.recordAnswer(
      questionId: ids[1],
      selectedIndex: 1,
      correct: false,
      now: DateTime(2026, 5, 2),
      masteryThreshold: 2,
    );
    final int groupId = await groups.create(
      StudyGroup(bankId: bankId, name: 'Mode group'),
    );
    await groups.addQuestions(groupId, ids);
    return bankId;
  }

  Future<void> pumpScreen(
    WidgetTester tester,
    int bankId,
    StudyMode defaultMode,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 3000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(database),
          bootstrapSettingsProvider.overrideWithValue(
            AppSettings(
              language: AppLanguage.english,
              defaultStudyMode: defaultMode,
            ),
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
          home: BankStudyScreen(bankId: bankId, bankTitle: 'Mode bank'),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('saved default mode drives the bank quick-study session', (
    WidgetTester tester,
  ) async {
    final int bankId = await seedBank();
    await pumpScreen(tester, bankId, StudyMode.wrongOnly);
    await pumpUntil(tester, find.text('Start studying'));

    await tester.tap(find.text('Start studying'));
    await tester.pump();
    await pumpUntil(tester, find.byType(QuizScreen));
    await pumpUntil(tester, find.text('Wrong question'));

    final QuizScreen quiz = tester.widget<QuizScreen>(find.byType(QuizScreen));
    expect(quiz.mode, StudyMode.wrongOnly);
    expect(find.text('Wrong question'), findsOneWidget);
  });

  testWidgets(
    'saved default mode drives group sessions and counts the session',
    (WidgetTester tester) async {
      final int bankId = await seedBank();
      await pumpScreen(tester, bankId, StudyMode.wrongOnly);
      await pumpUntil(tester, find.text('Study group'));

      await tester.tap(find.text('Study group'));
      await tester.pump();
      await pumpUntil(tester, find.byType(QuizScreen));
      await pumpUntil(tester, find.text('Wrong question'));

      final QuizScreen quiz = tester.widget<QuizScreen>(
        find.byType(QuizScreen),
      );
      expect(quiz.mode, StudyMode.wrongOnly);
      expect(find.text('Wrong question'), findsOneWidget);

      final List<StudyGroup> saved = await groups.forBank(bankId);
      expect(saved.single.sessionCount, 1);
    },
  );

  testWidgets('explicit mode selection overrides the saved default', (
    WidgetTester tester,
  ) async {
    final int bankId = await seedBank();
    await pumpScreen(tester, bankId, StudyMode.wrongOnly);
    await pumpUntil(tester, find.text('All Questions'));
    await tester.ensureVisible(find.text('All Questions'));
    await tester.pump();
    await tester.tap(find.text('All Questions'));
    await tester.pump();
    await pumpUntil(tester, find.byType(QuizScreen));

    final QuizScreen quiz = tester.widget<QuizScreen>(find.byType(QuizScreen));
    expect(quiz.mode, StudyMode.allQuestions);
    expect(find.text('Mastered question'), findsOneWidget);
  });
}
