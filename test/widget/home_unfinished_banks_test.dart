import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/app/providers.dart';
import 'package:khiarati/data/database/app_database.dart';
import 'package:khiarati/data/repositories/ai_generation_operation_repository.dart';
import 'package:khiarati/data/repositories/bank_repository.dart';
import 'package:khiarati/data/repositories/question_repository.dart';
import 'package:khiarati/domain/entities/ai_generation_operation.dart';
import 'package:khiarati/domain/entities/ai_generation_progress.dart';
import 'package:khiarati/domain/entities/ai_question_type.dart';
import 'package:khiarati/domain/entities/app_preferences.dart';
import 'package:khiarati/domain/entities/app_settings.dart';
import 'package:khiarati/domain/entities/material.dart';
import 'package:khiarati/domain/entities/question.dart';
import 'package:khiarati/domain/entities/question_bank.dart';
import 'package:khiarati/domain/entities/question_difficulty.dart';
import 'package:khiarati/features/ai_generation/generation_progress_screen.dart';
import 'package:khiarati/features/home/home_screen.dart';
import 'package:khiarati/features/home/unfinished_work_screen.dart';
import 'package:khiarati/features/question_banks/bank_study_screen.dart';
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

/// In-memory operation repository for widget tests. The production repository
/// reads a file sidecar; real file I/O does not complete inside the fake-async
/// widget-test zone, so Home/UnfinishedWork UI tests inject known operations.
class _StaticOperationRepository extends AiGenerationOperationRepository {
  _StaticOperationRepository(this.operations, AppDatabase database)
      : super(database);

  final List<AiGenerationOperation> operations;

  @override
  Future<void> markStaleRunningAsFailed({
    required DateTime now,
    Duration staleAfter = const Duration(minutes: 30),
  }) async {}

  @override
  Future<List<AiGenerationOperation>> incomplete({int limit = 10}) async =>
      operations.take(limit).toList(growable: false);

  @override
  Future<AiGenerationOperation?> byId(String id) async {
    for (final AiGenerationOperation operation in operations) {
      if (operation.id == id) return operation;
    }
    return null;
  }
}

void main() {
  sqfliteFfiInit();

  late Directory dir;
  late AppDatabase database;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('khiarati_home');
    database = await AppDatabase.open(
      factory: databaseFactoryFfiNoIsolate,
      path: p.join(dir.path, 'home.db'),
    );
  });

  tearDown(() async {
    await database.close();
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  Future<void> pumpHome(
    WidgetTester tester, {
    Locale locale = const Locale('en'),
    Size size = const Size(800, 2600),
    List<AiGenerationOperation>? operations,
  }) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(database),
          bootstrapSettingsProvider.overrideWithValue(
            AppSettings(
              language: locale.languageCode == 'ar'
                  ? AppLanguage.arabic
                  : AppLanguage.english,
            ),
          ),
          if (operations != null)
            aiGenerationOperationRepositoryProvider.overrideWithValue(
              _StaticOperationRepository(operations, database),
            ),
        ],
        child: MaterialApp(
          locale: locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const <LocalizationsDelegate<Object>>[
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: const HomeScreen(),
        ),
      ),
    );
    await tester.pump();
    await pumpUntil(
      tester,
      find.byKey(const ValueKey<String>('home-progress-card')),
    );
  }

  Future<void> seedQuestion(QuestionRepository questions, int bankId) async {
    await questions.insert(
      Question(
        bankId: bankId,
        externalId: 'q-$bankId',
        text: 'Question in bank $bankId',
        options: const <QuestionOption>[
          QuestionOption(position: 0, text: 'A'),
          QuestionOption(position: 1, text: 'B'),
        ],
        correctAnswerIndex: 0,
      ),
    );
  }

  testWidgets('home exposes a single unfinished-work entry for all banks', (
    WidgetTester tester,
  ) async {
    final BankRepository banks = BankRepository(database);
    final QuestionRepository questions = QuestionRepository(database);
    final int materialId =
        await banks.createMaterial(const StudyMaterial(title: 'Physics'));
    final int lastBank = await banks.create(
      QuestionBank(title: 'Last active bank', materialId: materialId),
      now: DateTime(2026, 5, 3),
    );
    final int unfinishedOne = await banks.create(
      QuestionBank(
        title: 'Unfinished one',
        materialId: materialId,
        targetCount: 10,
      ),
      now: DateTime(2026, 5, 2),
    );
    final int unfinishedTwo = await banks.create(
      QuestionBank(
        title: 'Unfinished two',
        materialId: materialId,
        targetCount: 10,
        questionType: AiQuestionType.trueFalse,
      ),
      now: DateTime(2026, 5, 1),
    );
    for (final int bankId in <int>[lastBank, unfinishedOne, unfinishedTwo]) {
      await seedQuestion(questions, bankId);
    }
    await banks.touch(lastBank, now: DateTime(2026, 5, 3));
    await banks.touch(unfinishedOne, now: DateTime(2026, 5, 2));
    await banks.touch(unfinishedTwo, now: DateTime(2026, 5, 1));

    await pumpHome(tester);
    await pumpUntil(tester, find.text('Last Activity'));

    expect(find.byKey(const ValueKey<String>('home-progress-card')),
        findsOneWidget);
    expect(
        find.byKey(const ValueKey<String>('home-study-tools')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('home-generate-questions')),
        findsOneWidget);
    expect(find.byKey(const ValueKey<String>('home-mistakes')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('home-daily-review')),
        findsOneWidget);
    expect(find.text('Last active bank'), findsWidgets);
    expect(find.byKey(const ValueKey<String>('home-last-activity-card')),
        findsOneWidget);
    expect(find.text('Unfinished one'), findsNothing);
    expect(find.text('Unfinished two'), findsNothing);
    expect(find.byKey(const ValueKey<String>('home-unfinished-work')),
        findsOneWidget);
    expect(
      find.text('Unfinished banks: 2 · Unfinished generations: 0'),
      findsOneWidget,
    );

    final Rect studyTools =
        tester.getRect(find.byKey(const ValueKey<String>('home-study-tools')));
    final Rect generate = tester.getRect(
      find.byKey(const ValueKey<String>('home-generate-questions')),
    );
    final Rect mistakes =
        tester.getRect(find.byKey(const ValueKey<String>('home-mistakes')));
    final Rect daily = tester.getRect(
      find.byKey(const ValueKey<String>('home-daily-review')),
    );
    expect(studyTools.top, closeTo(generate.top, 1.0));
    expect(mistakes.top, closeTo(daily.top, 1.0));
    expect(mistakes.top, greaterThan(studyTools.bottom - 1));
    expect(studyTools.left, lessThan(generate.left));

    await tester.tap(
      find.byKey(const ValueKey<String>('home-last-activity-card')),
    );
    await tester.pump();
    await pumpUntil(tester, find.byType(BankStudyScreen));
    expect(find.byType(BankStudyScreen), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pump();
    await pumpUntil(
      tester,
      find.byKey(const ValueKey<String>('home-unfinished-work')),
    );

    await tester
        .tap(find.byKey(const ValueKey<String>('home-unfinished-work')));
    await tester.pump();
    await pumpUntil(tester, find.byType(UnfinishedWorkScreen));
    expect(find.text('Unfinished one'), findsOneWidget);
    expect(find.text('Unfinished two'), findsOneWidget);

    await tester.tap(find.text('Unfinished one'));
    await tester.pump();
    await pumpUntil(tester, find.byType(BankStudyScreen));
    expect(find.byType(BankStudyScreen), findsOneWidget);
  });

  testWidgets('unfinished generation remains resumable and last activity opens',
      (WidgetTester tester) async {
    final BankRepository banks = BankRepository(database);
    final QuestionRepository questions = QuestionRepository(database);
    final int materialId =
        await banks.createMaterial(const StudyMaterial(title: 'Chemistry'));
    final int lastBank = await banks.create(
      QuestionBank(title: 'Chemistry last bank', materialId: materialId),
      now: DateTime(2026, 5, 3),
    );
    final int unfinishedBank = await banks.create(
      QuestionBank(
        title: 'Chemistry unfinished',
        materialId: materialId,
        targetCount: 10,
      ),
      now: DateTime(2026, 5, 2),
    );
    for (final int bankId in <int>[lastBank, unfinishedBank]) {
      await seedQuestion(questions, bankId);
    }
    await banks.touch(lastBank, now: DateTime(2026, 5, 3));
    await banks.touch(unfinishedBank, now: DateTime(2026, 5, 2));

    final DateTime now = DateTime(2026, 5, 2, 12);
    final AiGenerationOperation operation = AiGenerationOperation(
      id: 'op-home-resume',
      materialId: materialId,
      materialTitle: 'Chemistry',
      bankId: unfinishedBank,
      bankTitle: 'Chemistry unfinished',
      questionType: AiQuestionType.multipleChoice,
      difficulty: QuestionDifficulty.medium,
      outputLanguage: 'en',
      requestedCount: 10,
      generatedCount: 3,
      completedBatches: 1,
      rejectedDuplicates: 0,
      status: AiGenerationStatus.paused,
      stage: AiGenerationStage.generatingQuestions,
      model: 'gemini-3.8-flash',
      sourceKind: 'text',
      sourceTitle: 'Chemistry notes',
      sourceText: 'Atoms combine to form molecules.',
      sourceFilePath: '',
      sourceLanguage: 'ar',
      targetLanguage: 'en',
      errorCode: '',
      errorDetail: '',
      createdAt: now,
      updatedAt: now,
      startedAt: now,
    );
    await pumpHome(tester, operations: <AiGenerationOperation>[operation]);
    await pumpUntil(tester, find.text('Last Activity'));

    await pumpUntil(
      tester,
      find.text('Unfinished banks: 1 · Unfinished generations: 1'),
    );
    expect(
      find.text('Unfinished banks: 1 · Unfinished generations: 1'),
      findsOneWidget,
    );

    await tester
        .tap(find.byKey(const ValueKey<String>('home-unfinished-work')));
    await tester.pump();
    await pumpUntil(tester, find.byType(UnfinishedWorkScreen));
    expect(find.text('Chemistry unfinished'), findsWidgets);
    expect(
        find.byKey(
            const ValueKey<String>('unfinished-operation-op-home-resume')),
        findsOneWidget);

    await tester.tap(find.text('Resume'));
    await tester.pump();
    await pumpUntil(tester, find.byType(GenerationProgressScreen));
    expect(find.byType(GenerationProgressScreen), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('home grid stays two-column and mirrors in Arabic RTL at 320dp',
      (WidgetTester tester) async {
    await pumpHome(
      tester,
      locale: const Locale('ar'),
      size: const Size(320, 2600),
    );
    expect(tester.takeException(), isNull);
    expect(
      Directionality.of(
        tester.element(find.byKey(const ValueKey<String>('home-study-tools'))),
      ),
      TextDirection.rtl,
    );
    final Rect first = tester.getRect(
      find.byKey(const ValueKey<String>('home-study-tools')),
    );
    final Rect second = tester.getRect(
      find.byKey(const ValueKey<String>('home-generate-questions')),
    );
    final Rect third = tester.getRect(
      find.byKey(const ValueKey<String>('home-mistakes')),
    );
    final Rect fourth = tester.getRect(
      find.byKey(const ValueKey<String>('home-daily-review')),
    );
    expect(first.top, closeTo(second.top, 1.0));
    expect(third.top, closeTo(fourth.top, 1.0));
    expect(first.left, greaterThan(second.left));
    expect(third.left, greaterThan(fourth.left));
    expect(tester.takeException(), isNull);
  });
}
