import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/app/providers.dart';
import 'package:khiarati/core/widgets/segmented_progress_bar.dart';
import 'package:khiarati/data/database/app_database.dart';
import 'package:khiarati/data/repositories/bank_repository.dart';
import 'package:khiarati/data/repositories/learning_repository.dart';
import 'package:khiarati/data/repositories/question_repository.dart';
import 'package:khiarati/domain/entities/ai_question_type.dart';
import 'package:khiarati/domain/entities/app_preferences.dart';
import 'package:khiarati/domain/entities/app_settings.dart';
import 'package:khiarati/domain/entities/material.dart';
import 'package:khiarati/domain/entities/question.dart';
import 'package:khiarati/domain/entities/question_bank.dart';
import 'package:khiarati/features/materials/materials_screen.dart';
import 'package:khiarati/features/subjects/kind_banks_screen.dart';
import 'package:khiarati/features/subjects/subject_style.dart';
import 'package:khiarati/features/subjects/subject_view_screen.dart';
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
    dir = await Directory.systemTemp.createTemp('khiarati_overall_progress');
    database = await AppDatabase.open(
      factory: databaseFactoryFfiNoIsolate,
      path: p.join(dir.path, 'progress.db'),
    );
    banks = BankRepository(database);
    questions = QuestionRepository(database);
    learning = LearningRepository(database);
  });

  tearDown(() async {
    await database.close();
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  Future<int> seedMaterial() async {
    final int materialId =
        await banks.createMaterial(const StudyMaterial(title: 'Biology'));
    final int bankId = await banks.create(
      QuestionBank(
        title: 'Biology MCQ',
        materialId: materialId,
        questionType: AiQuestionType.multipleChoice,
      ),
    );
    final int mastered = await questions.insert(
      Question(
        bankId: bankId,
        externalId: 'q1',
        text: 'Mastered question',
        options: const <QuestionOption>[
          QuestionOption(position: 0, text: 'A'),
          QuestionOption(position: 1, text: 'B'),
        ],
        correctAnswerIndex: 0,
      ),
    );
    final int initial = await questions.insert(
      Question(
        bankId: bankId,
        externalId: 'q2',
        text: 'Initial mastery question',
        options: const <QuestionOption>[
          QuestionOption(position: 0, text: 'A'),
          QuestionOption(position: 1, text: 'B'),
        ],
        correctAnswerIndex: 0,
      ),
    );
    for (int i = 0; i < 2; i++) {
      await learning.recordAnswer(
        questionId: mastered,
        selectedIndex: 0,
        correct: true,
        now: DateTime(2026, 6, 1, 10, i),
        masteryThreshold: 2,
      );
    }
    await learning.recordAnswer(
      questionId: initial,
      selectedIndex: 0,
      correct: true,
      now: DateTime(2026, 6, 1, 11),
      masteryThreshold: 2,
    );
    return materialId;
  }

  Future<void> pumpScreen(WidgetTester tester, Widget home) async {
    await tester.binding.setSurfaceSize(const Size(800, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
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
          home: home,
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('Materials and subject screens show overall progress at top', (
    WidgetTester tester,
  ) async {
    final int materialId = await seedMaterial();
    await pumpScreen(tester, const MaterialsScreen());
    final Finder materialsCard =
        find.byKey(const ValueKey<String>('materials-overall-progress'));
    await pumpUntil(tester, materialsCard);
    expect(materialsCard, findsOneWidget);
    final LearningProgressSummary materialsSummary =
        tester.widget<LearningProgressSummary>(
      find.descendant(
        of: materialsCard,
        matching: find.byType(LearningProgressSummary),
      ),
    );
    expect(materialsSummary.breakdown.total, 2);
    expect(materialsSummary.breakdown.mastered, 1);
    expect(materialsSummary.breakdown.initialMastery, 2);
    expect(materialsSummary.breakdown.overallPercent, closeTo(75, 0.001));

    // SubjectViewScreen already had a material overall progress card on main;
    // verify it remains present with the same aggregate.
    await pumpScreen(
      tester,
      SubjectViewScreen(materialId: materialId, initialTitle: 'Biology'),
    );
    await pumpUntil(tester, find.text('Overall progress'));
    final LearningProgressSummary subjectSummary =
        tester.widget<LearningProgressSummary>(
      find.byType(LearningProgressSummary).first,
    );
    expect(subjectSummary.breakdown.total, 2);
    expect(subjectSummary.breakdown.mastered, 1);
    expect(subjectSummary.breakdown.initialMastery, 2);
  });

  testWidgets('material banks screen shows overall progress for its banks', (
    WidgetTester tester,
  ) async {
    final int materialId = await seedMaterial();
    final StudyMaterial material = (await banks.materialById(materialId))!;
    await pumpScreen(
      tester,
      KindBanksScreen(material: material, kind: SubjectKind.multipleChoice),
    );
    final Finder progressCard =
        find.byKey(const ValueKey<String>('kind-banks-overall-progress'));
    await pumpUntil(tester, progressCard);
    expect(progressCard, findsOneWidget);
    final LearningProgressSummary summary =
        tester.widget<LearningProgressSummary>(
      find.descendant(
        of: progressCard,
        matching: find.byType(LearningProgressSummary),
      ),
    );
    expect(summary.breakdown.total, 2);
    expect(summary.breakdown.mastered, 1);
    expect(summary.breakdown.initialMastery, 2);
  });
}
