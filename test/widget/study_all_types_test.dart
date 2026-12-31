import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/app/providers.dart';
import 'package:khiarati/core/widgets/app_button.dart';
import 'package:khiarati/data/database/app_database.dart';
import 'package:khiarati/data/repositories/bank_repository.dart';
import 'package:khiarati/data/repositories/learning_repository.dart';
import 'package:khiarati/data/repositories/question_repository.dart';
import 'package:khiarati/domain/entities/ai_question_type.dart';
import 'package:khiarati/domain/entities/app_preferences.dart';
import 'package:khiarati/domain/entities/app_settings.dart';
import 'package:khiarati/domain/entities/question.dart';
import 'package:khiarati/domain/entities/question_bank.dart';
import 'package:khiarati/domain/entities/question_stats.dart';
import 'package:khiarati/domain/entities/question_type.dart';
import 'package:khiarati/domain/entities/study_mode.dart';
import 'package:khiarati/features/question_banks/bank_study_screen.dart';
import 'package:khiarati/features/quiz/quiz_screen.dart';
import 'package:khiarati/features/study_tools/answer_practice_screen.dart';
import 'package:khiarati/l10n/app_localizations.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> pumpUntil(
  WidgetTester tester,
  Finder finder, {
  int maxFrames = 300,
}) async {
  for (int i = 0; i < maxFrames; i++) {
    if (finder.evaluate().isNotEmpty) return;
    await tester.pump(const Duration(milliseconds: 16));
  }
}

void main() {
  sqfliteFfiInit();

  late Directory dir;
  late AppDatabase database;
  late BankRepository banks;
  late QuestionRepository questions;
  late LearningRepository learning;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('khiarati_all_types_study');
    database = await AppDatabase.open(
      factory: databaseFactoryFfiNoIsolate,
      path: p.join(dir.path, 'all_types.db'),
    );
    banks = BankRepository(database);
    questions = QuestionRepository(database);
    learning = LearningRepository(database);
  });

  tearDown(() async {
    await database.close();
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  Future<void> pumpBank(
    WidgetTester tester,
    int bankId,
    String title,
  ) async {
    // Clear the previous route stack between loop iterations so a pushed
    // practice screen cannot remain above the freshly pumped bank screen.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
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
          home: BankStudyScreen(bankId: bankId, bankTitle: title),
        ),
      ),
    );
    await tester.pump();
    await pumpUntil(tester, find.text('Start studying'));
  }

  Future<void> seedHistory(int questionId, {required bool mastered}) async {
    if (mastered) {
      for (int i = 0; i < 2; i++) {
        await learning.recordAnswer(
          questionId: questionId,
          selectedIndex: 0,
          correct: true,
          now: DateTime(2026, 6, 1, 10, i),
          masteryThreshold: 2,
        );
      }
    } else {
      await learning.recordAnswer(
        questionId: questionId,
        selectedIndex: 0,
        correct: false,
        now: DateTime(2026, 6, 1, 10),
        masteryThreshold: 2,
      );
    }
  }

  testWidgets('all study modes use the answer player for text banks', (
    WidgetTester tester,
  ) async {
    final int bankId = await banks.create(
      const QuestionBank(
        title: 'Fill bank',
        questionType: AiQuestionType.fillBlank,
      ),
    );
    final int mastered = await questions.insert(
      Question(
        bankId: bankId,
        externalId: 'mastered',
        text: 'Mastered blank',
        answerText: 'alpha',
        type: QuestionType.fillBlank,
      ),
    );
    final int wrong = await questions.insert(
      Question(
        bankId: bankId,
        externalId: 'wrong',
        text: 'Wrong blank',
        answerText: 'beta',
        type: QuestionType.fillBlank,
      ),
    );
    await questions.insert(
      Question(
        bankId: bankId,
        externalId: 'new',
        text: 'New blank',
        answerText: 'gamma',
        type: QuestionType.fillBlank,
      ),
    );
    final int correctOnce = await questions.insert(
      Question(
        bankId: bankId,
        externalId: 'correct-once',
        text: 'Correct once blank',
        answerText: 'delta',
        type: QuestionType.fillBlank,
      ),
    );
    await seedHistory(mastered, mastered: true);
    await seedHistory(wrong, mastered: false);
    await learning.recordAnswer(
      questionId: correctOnce,
      selectedIndex: 0,
      correct: true,
      now: DateTime(2026, 6, 1, 11),
      masteryThreshold: 2,
    );

    await tester.binding.setSurfaceSize(const Size(800, 3000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    const Map<StudyMode, String> titles = <StudyMode, String>{
      StudyMode.smartRetry: 'Smart Retry',
      StudyMode.fullReview: 'Full Review',
      StudyMode.wrongOnly: 'Wrong Answers Only',
      StudyMode.allQuestions: 'All Questions',
      StudyMode.masteredOnly: 'Mastered',
      StudyMode.needsPractice: 'Needs practice',
    };
    for (final MapEntry<StudyMode, String> entry in titles.entries) {
      await pumpBank(tester, bankId, 'Fill bank');
      final Finder mode = find.text(entry.value);
      expect(mode, findsWidgets, reason: entry.key.name);
      await tester.ensureVisible(mode.first);
      await tester.pump();
      await tester.tap(mode.first);
      await tester.pump();
      await pumpUntil(tester, find.byType(AnswerPracticeScreen));
      final AnswerPracticeScreen screen = tester
          .widget<AnswerPracticeScreen>(find.byType(AnswerPracticeScreen));
      expect(screen.mode, entry.key, reason: entry.key.name);
    }
  });

  testWidgets('all study modes use the options player for True/False banks', (
    WidgetTester tester,
  ) async {
    final int bankId = await banks.create(
      const QuestionBank(
        title: 'TF bank',
        questionType: AiQuestionType.trueFalse,
      ),
    );
    final int mastered = await questions.insert(
      Question(
        bankId: bankId,
        externalId: 'tf-mastered',
        text: 'Mastered statement',
        options: const <QuestionOption>[
          QuestionOption(position: 0, text: 'True'),
          QuestionOption(position: 1, text: 'False'),
        ],
        correctAnswerIndex: 1,
        type: QuestionType.trueFalse,
      ),
    );
    final int wrong = await questions.insert(
      Question(
        bankId: bankId,
        externalId: 'tf-wrong',
        text: 'Wrong statement',
        options: const <QuestionOption>[
          QuestionOption(position: 0, text: 'True'),
          QuestionOption(position: 1, text: 'False'),
        ],
        correctAnswerIndex: 0,
        type: QuestionType.trueFalse,
      ),
    );
    await questions.insert(
      Question(
        bankId: bankId,
        externalId: 'tf-new',
        text: 'New statement',
        options: const <QuestionOption>[
          QuestionOption(position: 0, text: 'True'),
          QuestionOption(position: 1, text: 'False'),
        ],
        correctAnswerIndex: 0,
        type: QuestionType.trueFalse,
      ),
    );
    final int correctOnce = await questions.insert(
      Question(
        bankId: bankId,
        externalId: 'tf-correct-once',
        text: 'Correct once statement',
        options: const <QuestionOption>[
          QuestionOption(position: 0, text: 'True'),
          QuestionOption(position: 1, text: 'False'),
        ],
        correctAnswerIndex: 1,
        type: QuestionType.trueFalse,
      ),
    );
    await seedHistory(mastered, mastered: true);
    await seedHistory(wrong, mastered: false);
    await learning.recordAnswer(
      questionId: correctOnce,
      selectedIndex: 1,
      correct: true,
      now: DateTime(2026, 6, 1, 11),
      masteryThreshold: 2,
    );

    await tester.binding.setSurfaceSize(const Size(800, 3000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    const Map<StudyMode, String> titles = <StudyMode, String>{
      StudyMode.smartRetry: 'Smart Retry',
      StudyMode.fullReview: 'Full Review',
      StudyMode.wrongOnly: 'Wrong Answers Only',
      StudyMode.allQuestions: 'All Questions',
      StudyMode.masteredOnly: 'Mastered',
      StudyMode.needsPractice: 'Needs practice',
    };
    for (final MapEntry<StudyMode, String> entry in titles.entries) {
      await pumpBank(tester, bankId, 'TF bank');
      final Finder mode = find.text(entry.value);
      expect(mode, findsWidgets, reason: entry.key.name);
      await tester.ensureVisible(mode.first);
      await tester.pump();
      await tester.tap(mode.first);
      await tester.pump();
      await pumpUntil(tester, find.byType(QuizScreen));
      final QuizScreen screen =
          tester.widget<QuizScreen>(find.byType(QuizScreen));
      expect(screen.mode, entry.key, reason: entry.key.name);
    }
  });

  testWidgets('True/False start study records an attempt with options player',
      (WidgetTester tester) async {
    final int bankId = await banks.create(
      const QuestionBank(
        title: 'TF attempt bank',
        questionType: AiQuestionType.trueFalse,
      ),
    );
    final int id = await questions.insert(
      Question(
        bankId: bankId,
        externalId: 'tf-1',
        text: 'Water boils at 100 C at sea level.',
        options: const <QuestionOption>[
          QuestionOption(position: 0, text: 'True'),
          QuestionOption(position: 1, text: 'False'),
        ],
        correctAnswerIndex: 0,
        explanation: 'This is correct at standard pressure.',
        type: QuestionType.trueFalse,
      ),
    );
    await tester.binding.setSurfaceSize(const Size(800, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpBank(tester, bankId, 'TF attempt bank');
    final AppButton start = tester.widget<AppButton>(
      find.widgetWithText(AppButton, 'Start studying'),
    );
    expect(start.onPressed, isNotNull);
    await tester.tap(find.text('Start studying'));
    await tester.pump();
    await pumpUntil(tester, find.byType(QuizScreen));
    await pumpUntil(tester, find.text('Water boils at 100 C at sea level.'));
    await tester.tap(find.text('True'));
    await tester.pump();
    await tester.tap(find.text('Check answer'));
    await tester.pump();
    await pumpUntil(tester, find.text('Correct'));
    final QuestionStats? stats = await learning.statsForQuestion(id);
    expect(stats, isNotNull);
    expect(stats!.totalAttempts, 1);
    expect(stats.correctAttempts, 1);
  });

  testWidgets('text start study uses answer practice and records an attempt', (
    WidgetTester tester,
  ) async {
    final int bankId = await banks.create(
      const QuestionBank(
        title: 'Text attempt bank',
        questionType: AiQuestionType.fillBlank,
      ),
    );
    final int id = await questions.insert(
      Question(
        bankId: bankId,
        externalId: 'fill-1',
        text: 'The capital of France is ____.',
        answerText: 'Paris',
        type: QuestionType.fillBlank,
      ),
    );
    await tester.binding.setSurfaceSize(const Size(800, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpBank(tester, bankId, 'Text attempt bank');
    final AppButton start = tester.widget<AppButton>(
      find.widgetWithText(AppButton, 'Start studying'),
    );
    expect(start.onPressed, isNotNull);
    await tester.tap(find.text('Start studying'));
    await tester.pump();
    await pumpUntil(tester, find.byType(AnswerPracticeScreen));
    await pumpUntil(tester, find.text('The capital of France is ____.'));
    await tester.enterText(find.byType(TextField), 'Paris');
    await tester.tap(find.text('Check answer'));
    await tester.pump();
    await pumpUntil(tester, find.text('Correct'));
    final QuestionStats? stats = await learning.statsForQuestion(id);
    expect(stats, isNotNull);
    expect(stats!.totalAttempts, 1);
    expect(stats.correctAttempts, 1);
  });
}
