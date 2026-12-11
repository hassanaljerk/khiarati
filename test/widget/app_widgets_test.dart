import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/app/app.dart';
import 'package:khiarati/app/providers.dart';
import 'package:khiarati/core/constants/app_constants.dart';
import 'package:khiarati/core/widgets/stat_tile.dart';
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
import 'package:khiarati/features/import_questions/import_screen.dart';
import 'package:khiarati/features/prompts/prompt_screen.dart';
import 'package:khiarati/features/quiz/quiz_screen.dart';
import 'package:khiarati/features/question_banks/question_picker_screen.dart';
import 'package:khiarati/l10n/app_localizations.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Pumps frames until [finder] matches or a frame budget is exhausted. Unlike
/// pumpAndSettle this tolerates the indeterminate loading spinner.
Future<void> pumpUntil(
  WidgetTester tester,
  Finder finder, {
  int maxFrames = 200,
  Duration step = const Duration(milliseconds: 16),
}) async {
  for (int i = 0; i < maxFrames; i++) {
    if (finder.evaluate().isNotEmpty) return;
    await tester.pump(step);
  }
}

void main() {
  sqfliteFfiInit();

  late Directory dir;
  late AppDatabase database;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('khiarati_widget');
    database = await AppDatabase.open(
      // The no-isolate factory runs SQLite on the test isolate, so its futures
      // resolve under the widget tester's fake async. The default
      // databaseFactoryFfi uses a background isolate and deadlocks here.
      factory: databaseFactoryFfiNoIsolate,
      path: p.join(dir.path, 'widget.db'),
    );
  });

  tearDown(() async {
    await database.close();
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  Future<void> pumpApp(WidgetTester tester, AppSettings settings) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          appDatabaseProvider.overrideWithValue(database),
          bootstrapSettingsProvider.overrideWithValue(settings),
        ],
        child: const KhiaratiApp(),
      ),
    );
    await tester.pump();
  }

  testWidgets('home renders in English with LTR direction', (
    WidgetTester tester,
  ) async {
    await pumpApp(tester, const AppSettings(language: AppLanguage.english));
    await pumpUntil(tester, find.text('Questions'));

    expect(find.text('Questions'), findsWidgets);
    expect(find.text('Home'), findsOneWidget);
    final TextDirection direction = Directionality.of(
      tester.element(find.byType(NavigationBar)),
    );
    expect(direction, TextDirection.ltr);
  });

  testWidgets('interface switches to Arabic with RTL direction', (
    WidgetTester tester,
  ) async {
    await pumpApp(tester, const AppSettings(language: AppLanguage.arabic));
    await pumpUntil(tester, find.text('الرئيسية'));

    expect(find.text('الرئيسية'), findsOneWidget);
    final TextDirection direction = Directionality.of(
      tester.element(find.byType(NavigationBar)),
    );
    expect(direction, TextDirection.rtl);
  });

  testWidgets('the home dashboard survives a large system text size', (
    WidgetTester tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await pumpApp(tester, const AppSettings(language: AppLanguage.english));
    await pumpUntil(tester, find.text('Questions'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('stat tiles keep their value and label at a large text size', (
    WidgetTester tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: EdgeInsets.all(20),
            child: StatTileRow(
              children: <Widget>[
                StatTile(
                  icon: Icons.help_outline_rounded,
                  label: 'Total questions',
                  value: '128',
                ),
                StatTile(
                  icon: Icons.verified_outlined,
                  label: 'Mastered',
                  value: '64',
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('128'), findsOneWidget);
    expect(find.text('Total questions'), findsOneWidget);
    expect(find.text('64'), findsOneWidget);
    expect(find.text('Mastered'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('first launch shows the welcome tour and skipping opens the app',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await pumpApp(
      tester,
      const AppSettings(
        language: AppLanguage.english,
        showOnboarding: true,
      ),
    );
    await pumpUntil(tester, find.text('Welcome to Khiarati'));

    expect(find.text('Skip'), findsOneWidget);
    expect(find.text('Built by Hassan Aljerk'), findsOneWidget);

    await tester.tap(find.text('Skip'));
    await tester.pump();
    await pumpUntil(tester, find.text('Questions'));

    expect(find.text('Home'), findsOneWidget);
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(AppConstants.prefOnboardingDone), isTrue);
  });

  testWidgets('the welcome tour advances to the final page and starts', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await pumpApp(
      tester,
      const AppSettings(
        language: AppLanguage.english,
        showOnboarding: true,
      ),
    );
    await pumpUntil(tester, find.text('Welcome to Khiarati'));

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Study smarter'), findsOneWidget);

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Organize and progress'), findsOneWidget);
    expect(find.text('Get started'), findsOneWidget);
    expect(find.text('Skip'), findsNothing);

    await tester.tap(find.text('Get started'));
    await tester.pump();
    await pumpUntil(tester, find.text('Questions'));

    final SharedPreferences prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(AppConstants.prefOnboardingDone), isTrue);
  });

  testWidgets('the Arabic welcome tour is RTL with the Arabic name', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await pumpApp(
      tester,
      const AppSettings(
        language: AppLanguage.arabic,
        showOnboarding: true,
      ),
    );
    await pumpUntil(tester, find.text('مرحبًا بك في خياراتي'));

    expect(find.text('من تطوير حسن الجرك'), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.byType(PageView))),
      TextDirection.rtl,
    );
  });

  testWidgets('About shows only the English developer name in English', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await pumpApp(tester, const AppSettings(language: AppLanguage.english));
    await pumpUntil(tester, find.text('Home'));

    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Hassan Aljerk'),
      300,
      scrollable: find.byType(Scrollable).last,
    );

    expect(find.text('Hassan Aljerk'), findsOneWidget);
    expect(find.text('حسن الجرك'), findsNothing);
  });

  testWidgets('About shows only the Arabic developer name in Arabic', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await pumpApp(tester, const AppSettings(language: AppLanguage.arabic));
    await pumpUntil(tester, find.text('الرئيسية'));

    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('حسن الجرك'),
      300,
      scrollable: find.byType(Scrollable).last,
    );

    expect(find.text('حسن الجرك'), findsOneWidget);
    expect(find.text('Hassan Aljerk'), findsNothing);
  });

  testWidgets('the prompt screen switches between both variants', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: <LocalizationsDelegate<Object>>[
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: PromptScreen(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(SelectableText), findsNothing);
    expect(
      find.text('Smallest output: the explanation field is always empty.'),
      findsOneWidget,
    );

    await tester.tap(find.text('With explanations'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Every answer carries a short explanation supported by the source.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('answering a question reveals feedback and persists history', (
    WidgetTester tester,
  ) async {
    final BankRepository banks = BankRepository(database);
    final QuestionRepository questions = QuestionRepository(database);
    final int bankId = await banks.create(
      const QuestionBank(title: 'Geography'),
    );
    final int questionId = await questions.insert(
      Question(
        bankId: bankId,
        externalId: 'geo-1',
        text: 'What is the capital of Egypt?',
        options: const <QuestionOption>[
          QuestionOption(position: 0, text: 'Cairo'),
          QuestionOption(position: 1, text: 'Giza'),
        ],
        correctAnswerIndex: 0,
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[appDatabaseProvider.overrideWithValue(database)],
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
            bankTitle: 'Geography',
            mode: StudyMode.allQuestions,
            randomOrder: false,
          ),
        ),
      ),
    );

    await pumpUntil(tester, find.text('Cairo'));
    expect(find.text('What is the capital of Egypt?'), findsOneWidget);

    await tester.tap(find.text('Cairo'));
    await tester.pump();
    await tester.tap(find.text('Check answer'));
    await pumpUntil(tester, find.text('Correct'));

    expect(find.text('Correct'), findsOneWidget);

    // Options are shuffled for display, but history stores the canonical index
    // so the browse screen and future sessions agree on the selected answer.
    final stats =
        await LearningRepository(database).statsForQuestion(questionId);
    expect(stats!.lastSelectedIndex, 0);
    expect(stats.correctAttempts, 1);
  });

  testWidgets('a group-scoped session contains only the group questions',
      (WidgetTester tester) async {
    final BankRepository banks = BankRepository(database);
    final QuestionRepository questions = QuestionRepository(database);
    final int bankId = await banks.create(const QuestionBank(title: 'Bank'));
    final List<int> ids = <int>[];
    for (int i = 0; i < 3; i++) {
      ids.add(await questions.insert(Question(
        bankId: bankId,
        externalId: 'q$i',
        text: 'Question number $i',
        options: const <QuestionOption>[
          QuestionOption(position: 0, text: 'a'),
          QuestionOption(position: 1, text: 'b'),
        ],
        correctAnswerIndex: 0,
      )));
    }

    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[appDatabaseProvider.overrideWithValue(database)],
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
            bankTitle: 'Group',
            mode: StudyMode.allQuestions,
            randomOrder: false,
            restrictToQuestionIds: <int>[ids[1]],
          ),
        ),
      ),
    );

    await pumpUntil(tester, find.text('Question number 1'));
    expect(find.text('Question number 1'), findsOneWidget);
    expect(find.text('Question number 0'), findsNothing);
    expect(find.text('Question number 2'), findsNothing);
    // Exactly one question in the session.
    expect(find.text('Question 1 of 1'), findsOneWidget);
  });

  testWidgets('the question picker returns an empty list when skipped',
      (WidgetTester tester) async {
    final BankRepository banks = BankRepository(database);
    final int bankId = await banks.create(const QuestionBank(title: 'B'));

    List<int>? result;
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[appDatabaseProvider.overrideWithValue(database)],
        child: MaterialApp(
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const <LocalizationsDelegate<Object>>[
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: Builder(
            builder: (BuildContext context) => Scaffold(
              body: Center(
                child: FilledButton(
                  onPressed: () async {
                    result = await Navigator.of(context).push<List<int>>(
                      MaterialPageRoute<List<int>>(
                        builder: (_) => QuestionPickerScreen(
                          bankId: bankId,
                          groupId: 1,
                          alreadyInGroup: const <int>[],
                          allowSkip: true,
                        ),
                      ),
                    );
                  },
                  child: const Text('open-picker'),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await pumpUntil(tester, find.text('open-picker'));
    await tester.tap(find.text('open-picker'));
    await tester.pump();
    await pumpUntil(tester, find.text('Skip'));
    await tester.tap(find.text('Skip'));
    await tester.pump();
    await pumpUntil(tester, find.text('open-picker'));

    expect(result, isNotNull);
    expect(result, isEmpty);
  });

  testWidgets('importing into a group links questions and opens the group',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final BankRepository banks = BankRepository(database);
    final QuestionRepository questions = QuestionRepository(database);
    final LearningRepository learning = LearningRepository(database);
    final StudyGroupRepository groups =
        StudyGroupRepository(database, learning);

    final int bankId = await banks.create(const QuestionBank(title: 'Bio'));
    final int existingId = await questions.insert(
      Question(
        bankId: bankId,
        externalId: 'existing-1',
        text: 'Existing question',
        options: const <QuestionOption>[
          QuestionOption(position: 0, text: 'a'),
          QuestionOption(position: 1, text: 'b'),
        ],
        correctAnswerIndex: 0,
      ),
    );
    final int groupId =
        await groups.create(StudyGroup(bankId: bankId, name: 'Cardio'));
    await groups.addQuestions(groupId, <int>[existingId]);

    const String payload = '''
{
  "format": "KHIARATI_MCQ_V1",
  "title": "Bio",
  "language": "en",
  "questions": [
    {"id": "existing-1", "question": "Existing question", "options": ["a", "b"], "correctAnswerIndex": 0},
    {"id": "new-1", "question": "New question one", "options": ["a", "b"], "correctAnswerIndex": 0},
    {"id": "new-2", "question": "New question two", "options": ["a", "b"], "correctAnswerIndex": 1},
    {"id": "bad-1", "question": "Broken", "options": ["a", "b"], "correctAnswerIndex": 7}
  ]
}
''';

    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[appDatabaseProvider.overrideWithValue(database)],
        child: MaterialApp(
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const <LocalizationsDelegate<Object>>[
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: ImportScreen(existingBankId: bankId, existingBankTitle: 'Bio'),
        ),
      ),
    );

    await pumpUntil(tester, find.text('Validate'));
    await tester.enterText(find.byType(TextField).first, payload);
    await tester.tap(find.text('Validate'));
    await pumpUntil(tester, find.text('Overview'));

    // Switch the destination to a study group and pick it from the list.
    await tester.tap(find.text('Study group'));
    await tester.pump();
    await pumpUntil(tester, find.text('Choose a study group'));
    await tester.tap(find.text('Choose a study group'));
    await pumpUntil(tester, find.text('Cardio'));
    // The sheet is in the tree before its slide-up animation ends; let it
    // settle so the tile can receive the tap.
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Cardio'));
    await tester.pump();
    await pumpUntil(tester, find.text('To add to the group'));

    expect(find.text('Already in the group'), findsWidgets);

    await tester.ensureVisible(find.text('Import'));
    await tester.pump();
    await tester.tap(find.text('Import'));
    await pumpUntil(tester, find.text('Import complete'));

    // Real database state: three questions in the bank (no duplicate for the
    // existing question) and all three linked to the group.
    expect((await questions.getByBank(bankId)).length, 3);
    expect((await groups.questionIds(groupId)).length, 3);

    // The report opens the destination group in one tap.
    await tester.ensureVisible(find.text('Open the group'));
    await tester.pump();
    await tester.tap(find.text('Open the group'));
    await pumpUntil(tester, find.text('Edit study group'));
    expect(find.text('Edit study group'), findsOneWidget);
  });
}
