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
import 'package:khiarati/domain/entities/material.dart';
import 'package:khiarati/domain/entities/question.dart';
import 'package:khiarati/domain/entities/question_bank.dart';
import 'package:khiarati/domain/services/prompt_templates.dart';
import 'package:khiarati/features/generation/generate_questions_screen.dart';
import 'package:khiarati/features/generation/manual_json_screen.dart';
import 'package:khiarati/features/home/home_screen.dart';
import 'package:khiarati/features/study_tools/daily_review_screen.dart';
import 'package:khiarati/features/study_tools/mistakes_notebook_screen.dart';
import 'package:khiarati/features/study_tools/study_tools_screen.dart';
import 'package:khiarati/features/subjects/choose_subject_screen.dart';
import 'package:khiarati/features/subjects/kind_banks_screen.dart';
import 'package:khiarati/features/subjects/setup_screen.dart';
import 'package:khiarati/features/subjects/source_pick_screen.dart';
import 'package:khiarati/features/subjects/subject_style.dart';
import 'package:khiarati/features/subjects/type_grid_screen.dart';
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
    dir = await Directory.systemTemp.createTemp('khiarati_ia');
    database = await AppDatabase.open(
      factory: databaseFactoryFfiNoIsolate,
      path: p.join(dir.path, 'ia.db'),
    );
    banks = BankRepository(database);
    questions = QuestionRepository(database);
    learning = LearningRepository(database);
  });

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
        child: localized(home),
      ),
    );
    await tester.pump();
  }

  Future<int> seedQuestion(int bankId, String externalId) {
    return questions.insert(
      Question(
        bankId: bankId,
        externalId: externalId,
        text: 'Question $externalId',
        options: const <QuestionOption>[
          QuestionOption(position: 0, text: 'A'),
          QuestionOption(position: 1, text: 'B'),
        ],
        correctAnswerIndex: 0,
        explanation: 'Explanation',
      ),
    );
  }

  testWidgets('home four primary entries open their destinations', (
    WidgetTester tester,
  ) async {
    await pumpScreen(tester, const HomeScreen());
    await pumpUntil(
      tester,
      find.byKey(const ValueKey<String>('home-progress-card')),
    );

    Future<void> openAndBack(String key, Type destination) async {
      await tester.tap(find.byKey(ValueKey<String>(key)));
      await tester.pump();
      await pumpUntil(tester, find.byType(destination));
      expect(find.byType(destination), findsOneWidget, reason: key);
      await tester.binding.handlePopRoute();
      await tester.pump();
      await pumpUntil(
        tester,
        find.byKey(const ValueKey<String>('home-progress-card')),
      );
    }

    await openAndBack('home-study-tools', StudyToolsScreen);
    await openAndBack('home-generate-questions', GenerateQuestionsScreen);
    await openAndBack('home-mistakes', MistakesNotebookScreen);
    await openAndBack('home-daily-review', DailyReviewScreen);
  });

  testWidgets('mistakes notebook filters active subjects and banks', (
    WidgetTester tester,
  ) async {
    final int chemistryId = await banks.createMaterial(
      const StudyMaterial(title: 'Chemistry'),
    );
    final int anatomyId = await banks.createMaterial(
      const StudyMaterial(title: 'Anatomy'),
    );
    await banks.createMaterial(const StudyMaterial(title: 'Empty Subject'));

    final int chemActive = await banks.create(
      QuestionBank(title: 'Chemistry active', materialId: chemistryId),
    );
    final int chemResolved = await banks.create(
      QuestionBank(title: 'Chemistry clean', materialId: chemistryId),
    );
    final int anatomyActive = await banks.create(
      QuestionBank(title: 'Anatomy active', materialId: anatomyId),
    );

    final int wrongQ = await seedQuestion(chemActive, 'wrong');
    await seedQuestion(chemActive, 'clean');
    final int resolvedQ = await seedQuestion(chemResolved, 'resolved');
    final int anatomyQ = await seedQuestion(anatomyActive, 'anatomy');
    await learning.recordAnswer(
      questionId: wrongQ,
      selectedIndex: 1,
      correct: false,
      now: DateTime(2026, 12, 30, 9),
      masteryThreshold: 2,
    );
    await learning.recordAnswer(
      questionId: resolvedQ,
      selectedIndex: 1,
      correct: false,
      now: DateTime(2026, 12, 30, 9),
      masteryThreshold: 2,
    );
    await learning.recordAnswer(
      questionId: resolvedQ,
      selectedIndex: 0,
      correct: true,
      now: DateTime(2026, 12, 30, 10),
      masteryThreshold: 2,
    );
    await learning.recordAnswer(
      questionId: anatomyQ,
      selectedIndex: 1,
      correct: false,
      now: DateTime(2026, 12, 30, 11),
      masteryThreshold: 2,
    );

    await pumpScreen(tester, const MistakesNotebookScreen());
    await pumpUntil(tester, find.text('Chemistry'));

    expect(find.text('Chemistry'), findsOneWidget);
    expect(find.text('Anatomy'), findsOneWidget);
    expect(find.text('Empty Subject'), findsNothing);

    await tester.tap(find.text('Chemistry'));
    await tester.pump();
    await pumpUntil(tester, find.text('Chemistry active'));

    expect(find.text('Chemistry active'), findsOneWidget);
    expect(find.text('Chemistry clean'), findsNothing);
    expect(find.text('Anatomy active'), findsNothing);
    expect(find.text('50% mistakes'), findsOneWidget);
    expect(find.text('1 unreviewed mistakes'), findsOneWidget);
    expect(find.text('50%'), findsNothing);
  });

  testWidgets('question-type bank list never mixes subject or type', (
    WidgetTester tester,
  ) async {
    final int anatomyId =
        await banks.createMaterial(const StudyMaterial(title: 'Anatomy'));
    final int chemistryId =
        await banks.createMaterial(const StudyMaterial(title: 'Chemistry'));
    final StudyMaterial anatomy = (await banks.materialById(anatomyId))!;
    await banks.create(
      QuestionBank(
        title: 'Anatomy True False',
        materialId: anatomyId,
        questionType: AiQuestionType.trueFalse,
      ),
    );
    await banks.create(
      QuestionBank(
        title: 'Anatomy MCQ',
        materialId: anatomyId,
        questionType: AiQuestionType.multipleChoice,
      ),
    );
    await banks.create(
      QuestionBank(
        title: 'Chemistry True False',
        materialId: chemistryId,
        questionType: AiQuestionType.trueFalse,
      ),
    );

    await pumpScreen(
      tester,
      KindBanksScreen(material: anatomy, kind: SubjectKind.trueFalse),
    );
    await pumpUntil(tester, find.text('Anatomy True False'));
    expect(find.text('Anatomy True False'), findsOneWidget);
    expect(find.text('Anatomy MCQ'), findsNothing);
    expect(find.text('Chemistry True False'), findsNothing);
    expect(find.byKey(const ValueKey<String>('kind-create-bank-fab')),
        findsOneWidget);
  });

  testWidgets('empty type bank list carries context into source picker', (
    WidgetTester tester,
  ) async {
    final int anatomyId =
        await banks.createMaterial(const StudyMaterial(title: 'Anatomy'));
    final StudyMaterial anatomy = (await banks.materialById(anatomyId))!;
    await pumpScreen(
      tester,
      KindBanksScreen(material: anatomy, kind: SubjectKind.fillBlank),
    );
    await pumpUntil(
      tester,
      find.byKey(const ValueKey<String>('kind-empty-create')),
    );
    expect(find.text('Create Questions'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('kind-empty-create')));
    await tester.pump();
    await pumpUntil(tester, find.byType(SourcePickScreen));
    expect(find.byType(SourcePickScreen), findsOneWidget);
    expect(find.textContaining('Anatomy'), findsWidgets);
  });

  testWidgets('generate questions offers exactly AI and manual paths', (
    WidgetTester tester,
  ) async {
    await pumpScreen(tester, const GenerateQuestionsScreen());
    expect(find.byKey(const ValueKey<String>('generate-ai')), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('generate-manual')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey<String>('generate-manual')));
    await tester.pump();
    await pumpUntil(tester, find.text('Select a question type'));
    expect(find.byKey(const ValueKey<String>('manual-type-multipleChoice')),
        findsOneWidget);
    await tester.tap(
      find.byKey(const ValueKey<String>('manual-type-multipleChoice')),
    );
    await tester.pump();
    await pumpUntil(tester, find.byType(ManualJsonScreen));
    final SelectableText prompt = tester.widget<SelectableText>(
      find.byKey(const ValueKey<String>('manual-json-prompt')),
    );
    expect(prompt.data, contains('expert academic assessment'));
    expect(find.byKey(const ValueKey<String>('manual-json-input')),
        findsOneWidget);
  });

  testWidgets('manual JSON non-MCQ type cannot silently create an MCQ bank', (
    WidgetTester tester,
  ) async {
    await pumpScreen(
      tester,
      const ManualJsonScreen(contentType: PromptContentType.trueFalse),
    );
    await pumpUntil(
      tester,
      find.byKey(const ValueKey<String>('manual-json-type-notice')),
    );
    expect(find.textContaining('multiple-choice format only'), findsOneWidget);
    final AppButton validate = tester.widget<AppButton>(
      find.byKey(const ValueKey<String>('manual-json-validate')),
    );
    expect(validate.onPressed, isNull);
  });

  testWidgets('AI generation flow follows subject, type, sources, settings', (
    WidgetTester tester,
  ) async {
    final int biologyId =
        await banks.createMaterial(const StudyMaterial(title: 'Biology'));
    await banks.addSource(
      SubjectSource(
        materialId: biologyId,
        title: 'Biology notes',
        text: 'The cell is the basic unit of life.',
      ),
    );
    await banks.addSource(
      SubjectSource(
        materialId: biologyId,
        title: 'Unused notes',
        text: 'Another source.',
      ),
    );

    await pumpScreen(tester, const GenerateQuestionsScreen());
    await tester.tap(find.byKey(const ValueKey<String>('generate-ai')));
    await tester.pump();
    await pumpUntil(tester, find.byType(ChooseSubjectScreen));
    await tester.tap(find.text('Biology').first);
    await tester.pump();
    await pumpUntil(tester, find.byType(TypeGridScreen));
    await tester.tap(
      find.byKey(const ValueKey<String>('generation-type-multipleChoice')),
    );
    await tester.pump();
    await pumpUntil(tester, find.byType(SourcePickScreen));
    expect(find.text('Biology notes'), findsOneWidget);
    expect(find.text('Unused notes'), findsOneWidget);
    await tester.tap(find.text('Biology notes'));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey<String>('source-pick-next')));
    await tester.pump();
    await pumpUntil(tester, find.byType(SetupScreen));
    expect(find.byKey(const ValueKey<String>('setup-language-source')),
        findsOneWidget);
    expect(find.text('Same as Source'), findsOneWidget);
  });
}
