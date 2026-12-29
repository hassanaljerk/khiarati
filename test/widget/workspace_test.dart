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
import 'package:khiarati/domain/entities/ai_question_type.dart';
import 'package:khiarati/domain/entities/material.dart';
import 'package:khiarati/domain/entities/question.dart';
import 'package:khiarati/domain/entities/question_bank.dart';
import 'package:khiarati/domain/entities/question_type.dart';
import 'package:khiarati/features/study_tools/answer_practice_screen.dart';
import 'package:khiarati/features/workspace/workspace_screen.dart';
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

Widget localized(Widget home) {
  return MaterialApp(
    locale: const Locale('en'),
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
    dir = await Directory.systemTemp.createTemp('khiarati_workspace');
    database = await AppDatabase.open(
      factory: databaseFactoryFfiNoIsolate,
      path: p.join(dir.path, 'workspace.db'),
    );
  });

  tearDown(() async {
    await database.close();
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  testWidgets(
      'workspace shows source, AI assistant, banks and flashcard '
      'collections', (WidgetTester tester) async {
    final BankRepository banks = BankRepository(database);
    final int materialId = await banks.createMaterial(
      const StudyMaterial(title: 'Biology'),
    );
    await banks.updateMaterialSource(
      materialId,
      kind: 'text',
      text: 'The cell is the basic unit of life.',
    );
    await banks.create(
      QuestionBank(
        title: 'Biology — Multiple Choice',
        materialId: materialId,
        questionType: AiQuestionType.multipleChoice,
      ),
    );
    await banks.create(
      QuestionBank(
        title: 'Biology — Flashcards',
        materialId: materialId,
        resourceKind: 'flashcards',
      ),
    );

    await tester.binding.setSurfaceSize(const Size(800, 2200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(database)],
        child: localized(
          WorkspaceScreen(materialId: materialId, initialTitle: 'Biology'),
        ),
      ),
    );
    await pumpUntil(tester, find.text('Study source'));
    expect(find.text('AI assistant'), findsOneWidget);

    await tester.tap(find.text('Sources'));
    await tester.pumpAndSettle();
    expect(find.textContaining('The cell is the basic unit of life.'),
        findsOneWidget);

    await tester.tap(find.text('Groups'));
    await tester.pumpAndSettle();
    expect(find.text('Question banks'), findsWidgets);
    expect(find.text('Flashcard collections'), findsOneWidget);
    expect(find.text('Biology — Multiple Choice'), findsOneWidget);
    expect(find.text('Biology — Flashcards'), findsOneWidget);

    await tester.tap(find.text('Tools'));
    await tester.pumpAndSettle();
    expect(find.text('Flashcards'), findsWidgets);
    expect(find.text('Multiple Choice'), findsWidgets);
    expect(find.text('True or False'), findsOneWidget);
    expect(find.text('Fill in the Blanks'), findsOneWidget);
    expect(find.text('English Terminology Extraction'), findsOneWidget);
  });

  testWidgets('answer practice checks typed answers and records history', (
    WidgetTester tester,
  ) async {
    final BankRepository banks = BankRepository(database);
    final QuestionRepository questions = QuestionRepository(database);
    final int materialId =
        await banks.createMaterial(const StudyMaterial(title: 'Science'));
    final int bankId = await banks.create(
      QuestionBank(
        title: 'Fill in the Blanks',
        materialId: materialId,
        questionType: AiQuestionType.fillBlank,
      ),
    );
    final int qid = await questions.insert(
      Question(
        bankId: bankId,
        externalId: 'fb-1',
        text: 'The basic unit of life is the ______.',
        answerText: 'cell',
        acceptedAnswers: const <String>['the cell'],
        type: QuestionType.fillBlank,
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(database)],
        child: localized(
          AnswerPracticeScreen(
            bankId: bankId,
            bankTitle: 'Fill in the Blanks',
          ),
        ),
      ),
    );
    await pumpUntil(tester, find.text('The basic unit of life is the ______.'));
    await tester.enterText(find.byType(TextField), 'The cell');
    await tester.tap(find.text('Check answer'));
    await pumpUntil(tester, find.text('Correct'));
    expect(find.text('Correct'), findsOneWidget);
    final stats = await LearningRepository(database).statsForQuestion(qid);
    expect(stats!.totalAttempts, 1);
    expect(stats.correctAttempts, 1);
  });
}
