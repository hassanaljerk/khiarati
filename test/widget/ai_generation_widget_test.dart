import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/app/providers.dart';
import 'package:khiarati/data/database/app_database.dart';
import 'package:khiarati/data/repositories/ai_generation_operation_repository.dart';
import 'package:khiarati/data/repositories/bank_repository.dart';
import 'package:khiarati/domain/entities/ai_generation_operation.dart';
import 'package:khiarati/domain/entities/ai_generation_progress.dart';
import 'package:khiarati/domain/entities/ai_question_type.dart';
import 'package:khiarati/domain/entities/material.dart';
import 'package:khiarati/domain/entities/question_bank.dart';
import 'package:khiarati/domain/entities/question_difficulty.dart';
import 'package:khiarati/features/ai_generation/ai_generation_screen.dart';
import 'package:khiarati/features/ai_generation/generation_progress_screen.dart';
import 'package:khiarati/l10n/app_localizations.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> pumpUntil(
  WidgetTester tester,
  Finder finder, {
  int maxFrames = 200,
}) async {
  for (int i = 0; i < maxFrames; i++) {
    if (finder.evaluate().isNotEmpty) return;
    await tester.pump(const Duration(milliseconds: 16));
  }
}

class _StaticOperationRepository extends AiGenerationOperationRepository {
  _StaticOperationRepository(this.operation, AppDatabase database)
      : super(database);

  final AiGenerationOperation operation;

  @override
  Future<AiGenerationOperation?> byId(String id) async => operation;
}

Widget localized(Widget home, {Locale locale = const Locale('en')}) {
  return MaterialApp(
    locale: locale,
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const <LocalizationsDelegate<Object>>[
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: home,
  );
}

void main() {
  sqfliteFfiInit();

  late Directory dir;
  late AppDatabase database;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('khiarati_ai_widget');
    database = await AppDatabase.open(
      factory: databaseFactoryFfiNoIsolate,
      path: p.join(dir.path, 'ai_widget.db'),
    );
  });

  tearDown(() async {
    await database.close();
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  testWidgets(
      'AI generation screen exposes type, custom count, difficulty, '
      'language and summary without word-count fields', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(database)],
        child: localized(const AiGenerationScreen()),
      ),
    );
    await pumpUntil(tester, find.text('AI question generation'));

    expect(find.text('Question type'), findsWidgets);
    expect(find.text('Multiple Choice'), findsWidgets);
    expect(find.text('True or False'), findsOneWidget);
    expect(find.text('Fill in the Blanks'), findsOneWidget);
    expect(find.text('Question and Answer'), findsOneWidget);
    expect(find.text('English Terminology Extraction'), findsOneWidget);
    expect(find.text('Definitions and Terminology'), findsOneWidget);
    expect(find.text('Understanding and Analysis'), findsOneWidget);
    expect(find.text('Difficulty'), findsWidgets);
    expect(find.text('Easy'), findsOneWidget);
    expect(find.text('Medium'), findsWidgets);
    expect(find.text('Hard'), findsOneWidget);
    expect(find.text('Output language'), findsWidgets);
    expect(find.text('Same as Source'), findsWidgets);
    expect(find.text('Generation mode'), findsWidgets);
    expect(find.text('Accurate (recommended)'), findsWidgets);
    expect(find.text('Fast'), findsWidgets);
    expect(find.text('Legacy batch (comparison)'), findsWidgets);
    expect(find.byKey(const ValueKey<String>('ai-pipeline-batch')),
        findsOneWidget);
    expect(find.text('Generation settings summary'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('ai-question-count')),
        findsOneWidget);
    expect(find.byKey(const ValueKey<String>('ai-start-generation')),
        findsOneWidget);
    expect(find.textContaining('word count'), findsNothing);

    await tester.enterText(
      find.byKey(const ValueKey<String>('ai-question-count')),
      '45',
    );
    await tester.pump();
    expect(find.text('45'), findsWidgets);
  });

  testWidgets('progress screen shows real persisted counts, model and stages', (
    WidgetTester tester,
  ) async {
    final BankRepository banks = BankRepository(database);
    final int materialId =
        await banks.createMaterial(const StudyMaterial(title: 'Biology'));
    final int bankId = await banks.create(
      QuestionBank(
        title: 'Biology — Multiple Choice',
        materialId: materialId,
        questionType: AiQuestionType.multipleChoice,
      ),
    );
    final DateTime now = DateTime(2026, 12, 22, 10);
    final AiGenerationOperation operation = AiGenerationOperation(
      id: 'op-widget-1',
      materialId: materialId,
      materialTitle: 'Biology',
      bankId: bankId,
      bankTitle: 'Biology — Multiple Choice',
      questionType: AiQuestionType.multipleChoice,
      difficulty: QuestionDifficulty.medium,
      outputLanguage: 'en',
      requestedCount: 20,
      generatedCount: 20,
      completedBatches: 1,
      rejectedDuplicates: 0,
      status: AiGenerationStatus.completed,
      stage: AiGenerationStage.completed,
      model: 'gemini-3.8-flash',
      sourceKind: 'text',
      sourceTitle: 'Lecture 1',
      sourceText: 'The cell is the basic unit of life.',
      sourceFilePath: '',
      sourceLanguage: 'ar',
      targetLanguage: 'en',
      errorCode: '',
      errorDetail: '',
      totalPages: 3,
      currentPage: 3,
      completedPages: 2,
      skippedPages: 1,
      failedPages: 0,
      timeToFirstQuestionMs: 1500,
      totalTimeMs: 45000,
      requestCount: 3,
      inputTokens: 100,
      outputTokens: 20,
      thinkingTokens: 5,
      cachedTokens: 40,
      rejectedReasons: const <String, int>{'duplicate': 2},
      createdAt: now,
      updatedAt: now,
      startedAt: now,
      finishedAt: now.add(const Duration(seconds: 42)),
    );

    await tester.binding.setSurfaceSize(const Size(800, 1800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(database),
          aiGenerationOperationRepositoryProvider.overrideWithValue(
            _StaticOperationRepository(operation, database),
          ),
        ],
        child: localized(
          const GenerationProgressScreen(
            operationId: 'op-widget-1',
            autoStart: false,
          ),
        ),
      ),
    );
    await pumpUntil(tester, find.text('Generation complete'));

    expect(find.text('Generation complete'), findsOneWidget);
    expect(find.text('Biology'), findsOneWidget);
    expect(find.text('Model: gemini-3.8-flash'), findsOneWidget);
    expect(find.text('Receiving study content'), findsOneWidget);
    expect(find.text('Extracting and preparing text'), findsOneWidget);
    expect(find.text('Analyzing educational content'), findsOneWidget);
    expect(find.text('Identifying important information'), findsOneWidget);
    expect(find.text('Generating questions'), findsWidgets);
    expect(find.text('Validating questions and answers'), findsOneWidget);
    expect(find.text('Saving the question bank'), findsOneWidget);
    expect(find.text('0:42'), findsOneWidget);
    expect(find.text('20'), findsWidgets);
    expect(find.text('Pages'), findsOneWidget);
    expect(find.text('3/3'), findsOneWidget);
    expect(find.text('Completed pages'), findsOneWidget);
    expect(find.text('Skipped pages'), findsOneWidget);
    expect(find.text('Failed pages'), findsOneWidget);
    expect(find.text('Generation metrics (testing)'), findsOneWidget);
    expect(find.text('Time to first question'), findsOneWidget);
    expect(find.text('Total time'), findsOneWidget);
    expect(find.text('Requests'), findsOneWidget);
    expect(find.text('Input tokens'), findsOneWidget);
    expect(find.text('Output tokens'), findsOneWidget);
    expect(find.text('Thinking tokens'), findsOneWidget);
    expect(find.text('Cached tokens'), findsOneWidget);
    expect(find.text('Rejected reasons: Duplicate: 2'), findsOneWidget);
    expect(find.text('Rejected'), findsOneWidget);
    expect(find.text('Mode: Legacy batch (comparison)'), findsOneWidget);
    expect(find.text('Open the bank'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('generation-export-sample')),
      findsOneWidget,
    );
  });

  testWidgets('paused generation shows Resume and Cancel-and-save actions',
      (WidgetTester tester) async {
    final BankRepository banks = BankRepository(database);
    final int materialId =
        await banks.createMaterial(const StudyMaterial(title: 'Biology'));
    final int bankId = await banks.create(
      QuestionBank(
        title: 'Biology — Multiple Choice',
        materialId: materialId,
        questionType: AiQuestionType.multipleChoice,
      ),
    );
    final DateTime now = DateTime(2026, 12, 22, 10);
    final AiGenerationOperation operation = AiGenerationOperation(
      id: 'op-widget-paused',
      materialId: materialId,
      materialTitle: 'Biology',
      bankId: bankId,
      bankTitle: 'Biology — Multiple Choice',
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
      sourceTitle: 'Lecture 1',
      sourceText: 'The cell is the basic unit of life.',
      sourceFilePath: '',
      sourceLanguage: 'ar',
      targetLanguage: 'en',
      errorCode: '',
      errorDetail: '',
      createdAt: now,
      updatedAt: now,
    );
    await tester.binding.setSurfaceSize(const Size(800, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(database),
          aiGenerationOperationRepositoryProvider.overrideWithValue(
            _StaticOperationRepository(operation, database),
          ),
        ],
        child: localized(
          const GenerationProgressScreen(
            operationId: 'op-widget-paused',
            autoStart: false,
          ),
          locale: const Locale('ar'),
        ),
      ),
    );
    await pumpUntil(tester, find.text('متابعة'));
    expect(find.text('متابعة'), findsOneWidget);
    expect(find.text('إلغاء وحفظ'), findsOneWidget);
    expect(find.text('إعادة المحاولة'), findsNothing);

    await tester.tap(find.byKey(const ValueKey<String>('generation-cancel')));
    await tester.pump();
    await pumpUntil(tester, find.text('تم الإلغاء والحفظ'));
    expect(find.text('تم الإلغاء والحفظ'), findsOneWidget);
    expect(
        find.byKey(const ValueKey<String>('generation-resume')), findsNothing);
  });

  testWidgets('failed generation shows Resume instead of Retry', (
    WidgetTester tester,
  ) async {
    final BankRepository banks = BankRepository(database);
    final int materialId =
        await banks.createMaterial(const StudyMaterial(title: 'Biology'));
    final int bankId = await banks.create(
      QuestionBank(
        title: 'Biology — Multiple Choice',
        materialId: materialId,
        questionType: AiQuestionType.multipleChoice,
      ),
    );
    final DateTime now = DateTime(2026, 12, 22, 10);
    final AiGenerationOperation operation = AiGenerationOperation(
      id: 'op-widget-failed',
      materialId: materialId,
      materialTitle: 'Biology',
      bankId: bankId,
      bankTitle: 'Biology — Multiple Choice',
      questionType: AiQuestionType.multipleChoice,
      difficulty: QuestionDifficulty.medium,
      outputLanguage: 'en',
      requestedCount: 10,
      generatedCount: 2,
      completedBatches: 1,
      rejectedDuplicates: 0,
      status: AiGenerationStatus.failed,
      stage: AiGenerationStage.generatingQuestions,
      model: 'gemini-3.8-flash',
      sourceKind: 'text',
      sourceTitle: 'Lecture 1',
      sourceText: 'The cell is the basic unit of life.',
      sourceFilePath: '',
      sourceLanguage: 'ar',
      targetLanguage: 'en',
      errorCode: 'network',
      errorDetail: 'offline',
      createdAt: now,
      updatedAt: now,
    );
    await tester.binding.setSurfaceSize(const Size(800, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(database),
          aiGenerationOperationRepositoryProvider.overrideWithValue(
            _StaticOperationRepository(operation, database),
          ),
        ],
        child: localized(
          const GenerationProgressScreen(
            operationId: 'op-widget-failed',
            autoStart: false,
          ),
        ),
      ),
    );
    await pumpUntil(tester, find.text('Resume'));
    expect(find.text('Resume'), findsOneWidget);
    expect(find.text('Retry / resume'), findsNothing);
  });

  testWidgets('progress screen shows pending drafts as checking', (
    WidgetTester tester,
  ) async {
    final BankRepository banks = BankRepository(database);
    final int materialId =
        await banks.createMaterial(const StudyMaterial(title: 'Biology'));
    final int bankId = await banks.create(
      QuestionBank(
        title: 'Biology — Multiple Choice',
        materialId: materialId,
        questionType: AiQuestionType.multipleChoice,
      ),
    );
    final DateTime now = DateTime(2026, 12, 22, 10);
    final AiGenerationOperation operation = AiGenerationOperation(
      id: 'op-widget-drafts',
      materialId: materialId,
      materialTitle: 'Biology',
      bankId: bankId,
      bankTitle: 'Biology — Multiple Choice',
      questionType: AiQuestionType.multipleChoice,
      difficulty: QuestionDifficulty.medium,
      outputLanguage: 'en',
      requestedCount: 10,
      generatedCount: 0,
      completedBatches: 0,
      rejectedDuplicates: 0,
      status: AiGenerationStatus.paused,
      stage: AiGenerationStage.validatingQuestions,
      model: 'gemini-3.8-flash',
      sourceKind: 'text',
      sourceTitle: 'Lecture 1',
      sourceText: 'The cell is the basic unit of life.',
      sourceFilePath: '',
      sourceLanguage: 'ar',
      targetLanguage: 'en',
      errorCode: '',
      errorDetail: '',
      draftCount: 2,
      pipelineMode: 'accurate',
      createdAt: now,
      updatedAt: now,
    );
    await tester.binding.setSurfaceSize(const Size(800, 3000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(database),
          aiGenerationOperationRepositoryProvider.overrideWithValue(
            _StaticOperationRepository(operation, database),
          ),
        ],
        child: localized(
          const GenerationProgressScreen(
            operationId: 'op-widget-drafts',
            autoStart: false,
          ),
        ),
      ),
    );
    await pumpUntil(
        tester,
        find.byKey(
          const ValueKey<String>('generation-drafts-checking'),
        ));
    expect(find.text('2 drafts checking'), findsOneWidget);
  });
}
