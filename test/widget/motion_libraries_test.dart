import 'dart:convert';
import 'dart:io';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/app/providers.dart';
import 'package:khiarati/data/database/app_database.dart';
import 'package:khiarati/data/repositories/bank_repository.dart';
import 'package:khiarati/data/repositories/learning_repository.dart';
import 'package:khiarati/data/repositories/question_repository.dart';
import 'package:khiarati/domain/entities/app_preferences.dart';
import 'package:khiarati/domain/entities/app_settings.dart';
import 'package:khiarati/domain/entities/question.dart';
import 'package:khiarati/domain/entities/question_bank.dart';
import 'package:khiarati/features/onboarding/onboarding_screen.dart';
import 'package:khiarati/features/statistics/statistics_screen.dart';
import 'package:khiarati/l10n/app_localizations.dart';
import 'package:khiarati/ui/motion/app_skeleton.dart';
import 'package:path/path.dart' as p;
import 'package:shimmer/shimmer.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';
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
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  testWidgets('skeleton uses shimmer', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: AppSkeleton(height: 80))),
    );
    await tester.pump();
    expect(find.byType(Shimmer), findsOneWidget);
  });

  testWidgets('onboarding uses a smooth page indicator', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      localized(OnboardingScreen(onDone: () {})),
    );
    await tester.pump();
    expect(find.byType(SmoothPageIndicator), findsOneWidget);
  });

  late Directory chartDir;
  late AppDatabase chartDb;

  setUp(() async {
    chartDir = await Directory.systemTemp.createTemp('khiarati_chart');
    chartDb = await AppDatabase.open(
      factory: databaseFactoryFfiNoIsolate,
      path: p.join(chartDir.path, 'chart.db'),
    );
  });

  tearDown(() async {
    await chartDb.close();
    if (chartDir.existsSync()) await chartDir.delete(recursive: true);
  });

  testWidgets('statistics activity chart uses fl_chart', (
    WidgetTester tester,
  ) async {
    final BankRepository banks = BankRepository(chartDb);
    final QuestionRepository questions = QuestionRepository(chartDb);
    final LearningRepository learning = LearningRepository(chartDb);
    final int bankId =
        await banks.create(const QuestionBank(title: 'Chart bank'));
    final int questionId = await questions.insert(
      Question(
        bankId: bankId,
        externalId: 'q1',
        text: 'Chart question',
        options: const <QuestionOption>[
          QuestionOption(position: 0, text: 'A'),
          QuestionOption(position: 1, text: 'B'),
        ],
        correctAnswerIndex: 0,
      ),
    );
    await learning.recordAnswer(
      questionId: questionId,
      selectedIndex: 0,
      correct: true,
      now: DateTime.now(),
      masteryThreshold: 2,
    );

    await tester.binding.setSurfaceSize(const Size(800, 3000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(chartDb),
          bootstrapSettingsProvider.overrideWithValue(
            const AppSettings(language: AppLanguage.english),
          ),
        ],
        child: localized(const StatisticsScreen()),
      ),
    );
    await tester.pump();
    await pumpUntil(tester, find.byType(BarChart));
    expect(find.byType(BarChart), findsOneWidget);
    expect(find.text('Create'), findsNothing);
    expect(find.text('Delete'), findsNothing);
  });

  test('bundled Rive and Lottie assets are present and valid JSON', () async {
    final ByteData riv = await rootBundle.load('assets/animations/rocket.riv');
    expect(riv.lengthInBytes, greaterThan(100));
    final String lottie =
        await rootBundle.loadString('assets/animations/success.json');
    final Map<String, dynamic> decoded =
        jsonDecode(lottie) as Map<String, dynamic>;
    expect(decoded['layers'], isA<List<dynamic>>());
  });
}
