import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:khiarati/app/app.dart';
import 'package:khiarati/app/providers.dart';
import 'package:khiarati/core/constants/app_constants.dart';
import 'package:khiarati/core/widgets/explanation_card.dart';
import 'package:khiarati/core/widgets/floating_nav_bar.dart';
import 'package:khiarati/core/widgets/segmented_progress_bar.dart';
import 'package:khiarati/core/widgets/stat_tile.dart';
import 'package:khiarati/data/database/app_database.dart';
import 'package:khiarati/data/repositories/bank_repository.dart';
import 'package:khiarati/data/repositories/learning_repository.dart';
import 'package:khiarati/data/repositories/question_repository.dart';
import 'package:khiarati/data/repositories/study_group_repository.dart';
import 'package:khiarati/domain/entities/app_preferences.dart';
import 'package:khiarati/domain/entities/app_settings.dart';
import 'package:khiarati/domain/entities/progress_breakdown.dart';
import 'package:khiarati/domain/entities/question.dart';
import 'package:khiarati/domain/entities/question_bank.dart';
import 'package:khiarati/domain/entities/study_group.dart';
import 'package:khiarati/domain/entities/study_mode.dart';
import 'package:khiarati/domain/services/question_prompt.dart';
import 'package:khiarati/features/import_questions/import_screen.dart';
import 'package:khiarati/features/prompts/prompt_screen.dart';
import 'package:khiarati/features/quiz/quiz_screen.dart';
import 'package:khiarati/features/question_banks/bank_study_screen.dart';
import 'package:khiarati/features/question_banks/question_picker_screen.dart';
import 'package:khiarati/l10n/app_localizations.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const List<LocalizationsDelegate<Object>> _localizationDelegates =
    <LocalizationsDelegate<Object>>[
  AppLocalizations.delegate,
  GlobalMaterialLocalizations.delegate,
  GlobalWidgetsLocalizations.delegate,
  GlobalCupertinoLocalizations.delegate,
];

Widget _localizedApp(Widget home, {Locale locale = const Locale('en')}) {
  return MaterialApp(
    locale: locale,
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: _localizationDelegates,
    home: home,
  );
}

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

  Future<void> pumpScreen(
    WidgetTester tester,
    Widget home,
    AppSettings settings,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          appDatabaseProvider.overrideWithValue(database),
          bootstrapSettingsProvider.overrideWithValue(settings),
        ],
        child: _localizedApp(home),
      ),
    );
    await tester.pump();
  }

  Future<_ModeFixture> seedModeFixture() async {
    final BankRepository banks = BankRepository(database);
    final QuestionRepository questions = QuestionRepository(database);
    final LearningRepository learning = LearningRepository(database);
    final StudyGroupRepository groups =
        StudyGroupRepository(database, learning);
    final int bankId =
        await banks.create(const QuestionBank(title: 'Mode Bank'));
    final List<int> ids = <int>[];
    final List<String> texts = <String>[
      'Mastered question',
      'Wrong question',
      'New question',
    ];
    for (int i = 0; i < texts.length; i++) {
      ids.add(
        await questions.insert(
          Question(
            bankId: bankId,
            externalId: 'mode-q$i',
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
    final int groupId =
        await groups.create(StudyGroup(bankId: bankId, name: 'Group'));
    await groups.addQuestions(groupId, ids);
    return _ModeFixture(bankId: bankId);
  }

  testWidgets('home renders in English with LTR direction', (
    WidgetTester tester,
  ) async {
    await pumpApp(tester, const AppSettings(language: AppLanguage.english));
    await pumpUntil(tester, find.text('Questions'));

    expect(find.text('Questions'), findsWidgets);
    expect(find.text('Home'), findsOneWidget);
    final TextDirection direction = Directionality.of(
      tester.element(find.byType(FloatingNavBar)),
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
      tester.element(find.byType(FloatingNavBar)),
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

    await tester.tap(find.byIcon(LucideIcons.settings));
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

    await tester.tap(find.byIcon(LucideIcons.settings));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('حسن الجرك'),
      300,
      scrollable: find.byType(Scrollable).last,
    );

    expect(find.text('حسن الجرك'), findsOneWidget);
    expect(find.text('Hassan Aljerk'), findsNothing);
  });

  testWidgets('the prompt screen shows the complete KQ2 prompt and format', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 4500));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(_localizedApp(const PromptScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Copy prompt'), findsOneWidget);
    expect(find.text('KQ2 JSON format'), findsOneWidget);
    expect(find.text('Format identifier: KQ2'), findsOneWidget);
    expect(find.text('Question bank name'), findsOneWidget);
    expect(find.text('Language: ar or en'), findsOneWidget);
    expect(find.text('Unique question ID'), findsOneWidget);
    expect(find.text('Question text'), findsOneWidget);
    expect(find.text('Answer options'), findsOneWidget);
    expect(find.text('Exact correct answer'), findsOneWidget);
    expect(find.text('Educational explanation'), findsOneWidget);
    expect(find.text('Small valid example'), findsOneWidget);
    expect(find.text('With explanations'), findsNothing);

    final List<String> blocks = tester
        .widgetList<SelectableText>(find.byType(SelectableText))
        .map((SelectableText widget) => widget.data ?? '')
        .toList();
    expect(blocks, contains(QuestionPrompt.text));
    expect(blocks.any((String text) => text.contains('"f": "KQ2"')), isTrue);
    expect(
      blocks.any((String text) => text.contains('"e": "Explanation of the '
          'correct answer."')),
      isTrue,
    );
  });

  testWidgets('the copy button copies the entire prompt', (
    WidgetTester tester,
  ) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (MethodCall call) async {
        if (call.method == 'Clipboard.setData') {
          final Map<Object?, Object?> args =
              call.arguments as Map<Object?, Object?>;
          copied = args['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    await tester.pumpWidget(_localizedApp(const PromptScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Copy prompt'));
    await tester.pump();

    expect(copied, isNotNull);
    expect(copied, QuestionPrompt.text);
    expect(copied!.length, QuestionPrompt.text.length);
  });

  testWidgets('the prompt and format cards follow Arabic RTL layout', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 4500));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      _localizedApp(const PromptScreen(), locale: const Locale('ar')),
    );
    await tester.pumpAndSettle();

    expect(find.text('نسخ البرومت'), findsOneWidget);
    expect(find.text('صيغة JSON المختصرة KQ2'), findsOneWidget);
    expect(find.text('معرّف الصيغة: KQ2'), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.byType(Scaffold))),
      TextDirection.rtl,
    );
    // The English prompt itself keeps LTR direction inside the RTL interface.
    final SelectableText promptBlock = tester
        .widgetList<SelectableText>(find.byType(SelectableText))
        .firstWhere(
          (SelectableText widget) => widget.data == QuestionPrompt.text,
        );
    expect(promptBlock.textDirection, TextDirection.ltr);
  });

  testWidgets('segmented learning progress uses the arithmetic average', (
    WidgetTester tester,
  ) async {
    final ProgressBreakdown breakdown = ProgressBreakdown.fromCounts(
      total: 100,
      mastered: 45,
      initialMastery: 25,
    );
    await tester.pumpWidget(
      _localizedApp(
        Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(20),
            child: LearningProgressSummary(breakdown: breakdown),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('35%'), findsOneWidget);
    expect(find.text('Completed mastery 45%'), findsOneWidget);
    expect(find.text('Initial mastery 25%'), findsOneWidget);

    final double trackWidth =
        tester.getSize(find.byKey(SegmentedProgressBar.trackKey)).width;
    final Size completed =
        tester.getSize(find.byKey(SegmentedProgressBar.completedKey));
    final Size initial =
        tester.getSize(find.byKey(SegmentedProgressBar.initialKey));
    expect(completed.width / trackWidth, closeTo(0.45, 0.01));
    expect(initial.width / trackWidth, closeTo(0.25, 0.01));
    expect(completed.height, initial.height);
    expect(completed.height, 10);
  });

  testWidgets('an empty bank renders a safe zero segmented progress bar', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _localizedApp(
        const Scaffold(
          body: Padding(
            padding: EdgeInsets.all(20),
            child: LearningProgressSummary(breakdown: ProgressBreakdown.empty),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('0%'), findsOneWidget);
    expect(find.text('Completed mastery 0%'), findsOneWidget);
    expect(find.text('Initial mastery 0%'), findsOneWidget);
    final double trackWidth =
        tester.getSize(find.byKey(SegmentedProgressBar.trackKey)).width;
    expect(trackWidth, greaterThan(0));
    expect(
      tester.getSize(find.byKey(SegmentedProgressBar.completedKey)).width,
      0,
    );
    expect(
      tester.getSize(find.byKey(SegmentedProgressBar.initialKey)).width,
      0,
    );
    expect(tester.takeException(), isNull);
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

  const Map<StudyMode, int> defaultModeExpectations = <StudyMode, int>{
    StudyMode.smartRetry: 2,
    StudyMode.fullReview: 3,
    StudyMode.wrongOnly: 1,
    StudyMode.allQuestions: 3,
    StudyMode.masteredOnly: 1,
    StudyMode.needsPractice: 2,
  };
  for (final MapEntry<StudyMode, int> expectation
      in defaultModeExpectations.entries) {
    testWidgets('bank session uses saved default mode ${expectation.key.name}',
        (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 3000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final _ModeFixture fixture = await seedModeFixture();
      await pumpScreen(
        tester,
        BankStudyScreen(
          bankId: fixture.bankId,
          bankTitle: 'Mode Bank',
        ),
        AppSettings(
          language: AppLanguage.english,
          defaultStudyMode: expectation.key,
        ),
      );
      await pumpUntil(tester, find.text('Start studying'));
      await tester.tap(find.text('Start studying'));
      await pumpUntil(
        tester,
        find.text('Question 1 of ${expectation.value}'),
      );
      expect(
        find.text('Question 1 of ${expectation.value}'),
        findsOneWidget,
      );
    });
  }

  testWidgets('explicit mode selection overrides saved default mode',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 3000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final _ModeFixture fixture = await seedModeFixture();
    await pumpScreen(
      tester,
      BankStudyScreen(
        bankId: fixture.bankId,
        bankTitle: 'Mode Bank',
      ),
      const AppSettings(
        language: AppLanguage.english,
        defaultStudyMode: StudyMode.wrongOnly,
      ),
    );
    await pumpUntil(tester, find.text('All Questions'));
    expect(find.text('Default study mode: Wrong Answers Only'), findsOneWidget);
    await tester.tap(find.text('All Questions'));
    await pumpUntil(tester, find.text('Question 1 of 3'));
    expect(find.text('Question 1 of 3'), findsOneWidget);
    expect(find.text('Mastered question'), findsOneWidget);
  });

  testWidgets('study group session uses saved default mode',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 3000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final _ModeFixture fixture = await seedModeFixture();
    await pumpScreen(
      tester,
      BankStudyScreen(
        bankId: fixture.bankId,
        bankTitle: 'Mode Bank',
      ),
      const AppSettings(
        language: AppLanguage.english,
        defaultStudyMode: StudyMode.wrongOnly,
      ),
    );
    await pumpUntil(tester, find.text('Study group'));
    await tester.tap(find.text('Study group'));
    await pumpUntil(tester, find.text('Wrong question'));
    expect(find.text('Question 1 of 1'), findsOneWidget);
    expect(find.text('Wrong question'), findsOneWidget);
    expect(find.text('Mastered question'), findsNothing);
    expect(find.text('New question'), findsNothing);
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

  testWidgets('answering shows the explanation in the reusable card', (
    WidgetTester tester,
  ) async {
    final BankRepository banks = BankRepository(database);
    final QuestionRepository questions = QuestionRepository(database);
    final int bankId = await banks.create(
      const QuestionBank(title: 'Geography'),
    );
    await questions.insert(
      Question(
        bankId: bankId,
        externalId: 'geo-1',
        text: 'What is the capital of Egypt?',
        options: const <QuestionOption>[
          QuestionOption(position: 0, text: 'Cairo'),
          QuestionOption(position: 1, text: 'Giza'),
        ],
        correctAnswerIndex: 0,
        explanation: 'Cairo is the capital of Egypt.',
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[appDatabaseProvider.overrideWithValue(database)],
        child: _localizedApp(
          QuizScreen(
            bankId: bankId,
            bankTitle: 'Geography',
            mode: StudyMode.allQuestions,
            randomOrder: false,
          ),
        ),
      ),
    );

    await pumpUntil(tester, find.text('Cairo'));
    await tester.tap(find.text('Cairo'));
    await tester.pump();
    await tester.tap(find.text('Check answer'));
    await pumpUntil(tester, find.text('Correct'));

    expect(find.byType(ExplanationCard), findsOneWidget);
    expect(find.text('Explanation'), findsOneWidget);
    expect(find.text('Cairo is the capital of Egypt.'), findsOneWidget);
  });

  testWidgets('KQ2 import previews everything and uses the edited bank name', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 3500));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final BankRepository banks = BankRepository(database);
    final QuestionRepository questions = QuestionRepository(database);
    final String payload =
        File('test/fixtures/valid_kq2.json').readAsStringSync();

    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[appDatabaseProvider.overrideWithValue(database)],
        child: _localizedApp(const ImportScreen()),
      ),
    );
    await pumpUntil(tester, find.text('Validate'));
    await tester.enterText(find.byType(TextField).first, payload);
    await tester.tap(find.text('Validate'));
    await pumpUntil(tester, find.text('Overview'));

    expect(
      find.text('Which organ pumps blood throughout the body?'),
      findsOneWidget,
    );
    expect(find.text('Heart'), findsOneWidget);
    expect(find.text('Liver'), findsOneWidget);
    expect(
      find.text(
        'The heart pumps blood throughout the body through the circulatory '
        'system.',
      ),
      findsOneWidget,
    );
    expect(find.byType(ExplanationCard), findsWidgets);

    final TextField nameField = tester.widget<TextField>(
      find.byKey(const ValueKey<String>('import-bank-name')),
    );
    expect(nameField.controller!.text, 'Human Anatomy');

    await tester.enterText(
      find.byKey(const ValueKey<String>('import-bank-name')),
      'My Custom Bank',
    );
    await tester.pump();
    await tester.ensureVisible(find.text('Import'));
    await tester.pump();
    await tester.tap(find.text('Import'));
    await pumpUntil(tester, find.text('Import complete'));

    final List<QuestionBank> all = await banks.getAll();
    expect(all.length, 1);
    expect(all.single.title, 'My Custom Bank');
    final List<Question> stored = await questions.getByBank(all.single.id!);
    expect(stored.length, 3);
    expect(stored.first.explanation, contains('circulatory system'));
    expect(stored.first.correctAnswerText, 'Heart');
  });

  testWidgets(
      'a duplicate bank title warns and can import into the existing '
      'bank', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 3500));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final BankRepository banks = BankRepository(database);
    final QuestionRepository questions = QuestionRepository(database);
    final int existingBankId =
        await banks.create(const QuestionBank(title: 'Human Anatomy'));
    final String payload =
        File('test/fixtures/valid_kq2.json').readAsStringSync();

    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[appDatabaseProvider.overrideWithValue(database)],
        child: _localizedApp(const ImportScreen()),
      ),
    );
    await pumpUntil(tester, find.text('Validate'));
    await tester.enterText(find.byType(TextField).first, payload);
    await tester.tap(find.text('Validate'));
    await pumpUntil(tester, find.text('Overview'));

    expect(
      find.text('A bank named “Human Anatomy” already exists.'),
      findsOneWidget,
    );

    await tester.ensureVisible(find.text('Import'));
    await tester.pump();
    await tester.tap(find.text('Import'));
    await pumpUntil(tester, find.text('Import into existing'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Import into existing'));
    await pumpUntil(tester, find.text('Import complete'));

    final List<QuestionBank> all = await banks.getAll();
    expect(all.length, 1);
    expect(all.single.id, existingBankId);
    expect(all.single.title, 'Human Anatomy');
    expect((await questions.getByBank(existingBankId)).length, 3);
  });
}

class _ModeFixture {
  const _ModeFixture({required this.bankId});

  final int bankId;
}
