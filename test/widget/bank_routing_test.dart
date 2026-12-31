import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/app/providers.dart';
import 'package:khiarati/data/database/app_database.dart';
import 'package:khiarati/data/repositories/bank_repository.dart';
import 'package:khiarati/data/repositories/question_repository.dart';
import 'package:khiarati/domain/entities/ai_question_type.dart';
import 'package:khiarati/domain/entities/bank_overview.dart';
import 'package:khiarati/domain/entities/material.dart';
import 'package:khiarati/domain/entities/question.dart';
import 'package:khiarati/domain/entities/question_bank.dart';
import 'package:khiarati/domain/entities/question_type.dart';
import 'package:khiarati/features/question_banks/bank_routing.dart';
import 'package:khiarati/features/question_banks/bank_study_screen.dart';
import 'package:khiarati/features/study_tools/answer_bank_screen.dart';
import 'package:khiarati/features/study_tools/flashcard_manager_screen.dart';
import 'package:khiarati/features/study_tools/flashcards_screen.dart';
import 'package:khiarati/features/study_tools/true_false_manager_screen.dart';
import 'package:khiarati/features/study_tools/true_false_screen.dart';
import 'package:khiarati/features/subjects/kind_banks_screen.dart';
import 'package:khiarati/features/subjects/subject_style.dart';
import 'package:khiarati/features/workspace/workspace_screen.dart';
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

BankOverview overview({
  required int id,
  required AiQuestionType type,
  String resourceKind = 'questions',
  String title = 'Bank',
}) {
  return BankOverview(
    bankId: id,
    materialId: 1,
    materialTitle: 'Biology',
    questionType: type,
    resourceKind: resourceKind,
    title: title,
    language: 'en',
    totalQuestions: 2,
    masteredQuestions: 0,
    initialMasteryQuestions: 0,
    attemptedQuestions: 0,
    updatedAt: DateTime(2026, 12, 30),
  );
}

void main() {
  sqfliteFfiInit();

  test('each bank type maps to the screen that supports it', () {
    expect(
      bankDestinationFor(overview(id: 1, type: AiQuestionType.multipleChoice)),
      isA<BankStudyScreen>(),
    );
    expect(
      bankDestinationFor(overview(id: 2, type: AiQuestionType.trueFalse)),
      isA<BankStudyScreen>(),
    );
    for (final AiQuestionType type in <AiQuestionType>[
      AiQuestionType.fillBlank,
      AiQuestionType.questionAnswer,
      AiQuestionType.translationWriting,
      AiQuestionType.definitions,
      AiQuestionType.understandingAnalysis,
    ]) {
      expect(
        bankDestinationFor(overview(id: 3, type: type)),
        isA<AnswerBankScreen>(),
        reason: type.name,
      );
    }
    expect(
      bankDestinationFor(
        overview(
          id: 4,
          type: AiQuestionType.multipleChoice,
          resourceKind: 'flashcards',
        ),
      ),
      isA<FlashcardsScreen>(),
    );
  });

  late Directory dir;
  late AppDatabase database;
  late BankRepository banks;
  late QuestionRepository questions;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('khiarati_bank_routing');
    database = await AppDatabase.open(
      factory: databaseFactoryFfiNoIsolate,
      path: p.join(dir.path, 'routing.db'),
    );
    banks = BankRepository(database);
    questions = QuestionRepository(database);
  });

  Future<void> seedQuestionFor(
    int bankId,
    AiQuestionType type, {
    String prefix = 'Question',
  }) async {
    if (type == AiQuestionType.multipleChoice) {
      await questions.insert(
        Question(
          bankId: bankId,
          externalId: '$prefix-mcq',
          text: '$prefix text',
          options: const <QuestionOption>[
            QuestionOption(position: 0, text: 'A'),
            QuestionOption(position: 1, text: 'B'),
          ],
          correctAnswerIndex: 0,
          explanation: 'Because A.',
        ),
      );
      return;
    }
    if (type == AiQuestionType.trueFalse) {
      await questions.insert(
        Question(
          bankId: bankId,
          externalId: '$prefix-tf',
          text: '$prefix statement',
          options: const <QuestionOption>[
            QuestionOption(position: 0, text: 'True'),
            QuestionOption(position: 1, text: 'False'),
          ],
          correctAnswerIndex: 0,
          explanation: 'Because true.',
          type: QuestionType.trueFalse,
        ),
      );
      return;
    }
    await questions.insert(
      Question(
        bankId: bankId,
        externalId: '$prefix-answer',
        text: '$prefix text',
        answerText: 'Model answer',
        type: type.storedType,
      ),
    );
  }

  tearDown(() async {
    await database.close();
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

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

  Future<void> pumpScreen(WidgetTester tester, Widget home) async {
    await tester.binding.setSurfaceSize(const Size(800, 3000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(database)],
        child: localized(home),
      ),
    );
    await tester.pump();
  }

  testWidgets('workspace opens every bank type in its supported screen', (
    WidgetTester tester,
  ) async {
    final int materialId =
        await banks.createMaterial(const StudyMaterial(title: 'Biology'));
    final Map<AiQuestionType, String> titles = <AiQuestionType, String>{};
    for (final AiQuestionType type in AiQuestionType.values) {
      final String title = 'Biology ${type.name}';
      titles[type] = title;
      final int bankId = await banks.create(
        QuestionBank(
          title: title,
          materialId: materialId,
          questionType: type,
        ),
      );
      await seedQuestionFor(bankId, type, prefix: title);
    }
    await banks.create(
      QuestionBank(
        title: 'Biology flashcards',
        materialId: materialId,
        resourceKind: 'flashcards',
      ),
    );

    await pumpScreen(
      tester,
      WorkspaceScreen(
        materialId: materialId,
        initialTitle: 'Biology',
        initialTab: 3,
      ),
    );
    await pumpUntil(tester, find.text(titles[AiQuestionType.multipleChoice]!));

    for (final AiQuestionType type in AiQuestionType.values) {
      final String title = titles[type]!;
      final Type destination = bankDestinationFor(
        overview(id: 1, type: type, title: title),
      ).runtimeType;
      await tester.tap(find.text(title));
      await tester.pump();
      await pumpUntil(tester, find.byType(destination));
      expect(find.byType(destination), findsOneWidget, reason: type.name);
      if (type == AiQuestionType.multipleChoice) {
        await pumpUntil(tester, find.text('Import questions'));
        expect(find.text('Start studying'), findsOneWidget);
        expect(find.text('Browse all questions'), findsOneWidget);
        expect(find.text('Import questions'), findsOneWidget);
      } else if (type == AiQuestionType.trueFalse) {
        await pumpUntil(tester, find.text('Browse all questions'));
        expect(find.text('Browse all questions'), findsOneWidget);
        expect(find.text('True / False'), findsWidgets);
        expect(find.text('Import questions'), findsNothing);
      } else {
        await pumpUntil(tester, find.byTooltip('Edit question'));
        expect(find.text('Practice answers'), findsOneWidget);
        expect(find.text('Add question'), findsOneWidget);
        expect(find.byTooltip('Edit question'), findsOneWidget);
        expect(find.text('$title text'), findsOneWidget);
      }
      await tester.binding.handlePopRoute();
      await tester.pump();
      for (int i = 0; i < 300; i++) {
        if (find.byType(destination).evaluate().isEmpty &&
            find.text(title).evaluate().isNotEmpty) {
          break;
        }
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(find.byType(destination), findsNothing, reason: type.name);
    }

    await tester.tap(find.text('Flashcards'));
    await tester.pump();
    await pumpUntil(tester, find.byType(FlashcardsScreen));
    expect(find.byType(FlashcardsScreen), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pump();
    await pumpUntil(tester, find.text('Manage cards'));

    await tester.tap(find.text('Manage cards'));
    await tester.pump();
    await pumpUntil(tester, find.byType(FlashcardManagerScreen));
    expect(find.byType(FlashcardManagerScreen), findsOneWidget);
  });

  testWidgets('subject type bank list routes answer type', (
    WidgetTester tester,
  ) async {
    final int materialId =
        await banks.createMaterial(const StudyMaterial(title: 'Science'));
    final int bankId = await banks.create(
      QuestionBank(
        title: 'Science fill blank',
        materialId: materialId,
        questionType: AiQuestionType.fillBlank,
      ),
    );
    await seedQuestionFor(bankId, AiQuestionType.fillBlank,
        prefix: 'Science fill blank');
    final StudyMaterial material = (await banks.materialById(materialId))!;

    await pumpScreen(
      tester,
      KindBanksScreen(material: material, kind: SubjectKind.fillBlank),
    );
    await pumpUntil(tester, find.text('Science fill blank'));
    await tester.tap(find.text('Science fill blank'));
    await tester.pump();
    await pumpUntil(tester, find.byType(AnswerBankScreen));
    expect(find.byType(AnswerBankScreen), findsOneWidget);
    await pumpUntil(tester, find.text('Practice answers'));
    expect(find.text('Add question'), findsOneWidget);
    expect(find.byTooltip('Edit question'), findsOneWidget);
  });

  testWidgets('subject type bank list routes flashcard collection and manager',
      (WidgetTester tester) async {
    final int materialId =
        await banks.createMaterial(const StudyMaterial(title: 'Science'));
    await banks.create(
      QuestionBank(
        title: 'Science cards',
        materialId: materialId,
        resourceKind: 'flashcards',
      ),
    );
    final StudyMaterial material = (await banks.materialById(materialId))!;

    await pumpScreen(
      tester,
      KindBanksScreen(material: material, kind: SubjectKind.flashcards),
    );
    await pumpUntil(tester, find.text('Science cards'));
    await tester.tap(find.text('Science cards'));
    await tester.pump();
    await pumpUntil(tester, find.byType(FlashcardsScreen));
    expect(find.byType(FlashcardsScreen), findsOneWidget);
    await pumpUntil(tester, find.byTooltip('Manage cards'));
    expect(find.byTooltip('Manage cards'), findsOneWidget);
    await tester.tap(find.byTooltip('Manage cards'));
    await tester.pump();
    await pumpUntil(tester, find.byType(FlashcardManagerScreen));
    expect(find.byType(FlashcardManagerScreen), findsOneWidget);
  });

  testWidgets('true/false bank tool opens its manager for editing and review',
      (WidgetTester tester) async {
    final int materialId =
        await banks.createMaterial(const StudyMaterial(title: 'History'));
    final int bankId = await banks.create(
      QuestionBank(
        title: 'History true false',
        materialId: materialId,
        questionType: AiQuestionType.trueFalse,
      ),
    );
    await seedQuestionFor(bankId, AiQuestionType.trueFalse,
        prefix: 'History true false');
    final StudyMaterial material = (await banks.materialById(materialId))!;

    await pumpScreen(
      tester,
      KindBanksScreen(material: material, kind: SubjectKind.trueFalse),
    );
    await pumpUntil(tester, find.text('History true false'));
    await tester.tap(find.text('History true false'));
    await tester.pump();
    await pumpUntil(tester, find.byType(BankStudyScreen));
    await pumpUntil(tester, find.text('True / False'));
    expect(find.text('Import questions'), findsNothing);

    await tester.tap(find.text('True / False').last);
    await tester.pump();
    await pumpUntil(tester, find.byType(TrueFalseScreen));
    await pumpUntil(tester, find.byTooltip('Manage questions'));
    expect(find.byType(TrueFalseScreen), findsOneWidget);
    expect(find.byTooltip('Manage questions'), findsOneWidget);
    await tester.tap(find.byTooltip('Manage questions'));
    await tester.pump();
    await pumpUntil(tester, find.byType(TrueFalseManagerScreen));
    await pumpUntil(tester, find.byTooltip('Add question'));
    expect(find.byType(TrueFalseManagerScreen), findsOneWidget);
    expect(find.byTooltip('Add question'), findsOneWidget);
  });
}
