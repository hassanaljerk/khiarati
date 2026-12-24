import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/app/providers.dart';
import 'package:khiarati/data/database/app_database.dart';
import 'package:khiarati/data/repositories/bank_repository.dart';
import 'package:khiarati/data/repositories/question_repository.dart';
import 'package:khiarati/domain/entities/app_preferences.dart';
import 'package:khiarati/domain/entities/app_settings.dart';
import 'package:khiarati/domain/entities/material.dart';
import 'package:khiarati/domain/entities/question.dart';
import 'package:khiarati/domain/entities/question_bank.dart';
import 'package:khiarati/features/home/home_screen.dart';
import 'package:khiarati/features/subjects/subject_widgets.dart';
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

  testWidgets('home shows the last bank and unfinished banks', (
    WidgetTester tester,
  ) async {
    final BankRepository banks = BankRepository(database);
    final QuestionRepository questions = QuestionRepository(database);
    final int materialId =
        await banks.createMaterial(const StudyMaterial(title: 'Physics'));
    final int lastBank = await banks.create(
      QuestionBank(
        title: 'Last active bank',
        materialId: materialId,
      ),
      now: DateTime(2026, 5, 2),
    );
    final int unfinishedBank = await banks.create(
      QuestionBank(
        title: 'Unfinished bank',
        materialId: materialId,
        targetCount: 10,
      ),
      now: DateTime(2026, 5, 1),
    );
    for (final int bankId in <int>[lastBank, unfinishedBank]) {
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
    await banks.touch(lastBank, now: DateTime(2026, 5, 2));
    await banks.touch(unfinishedBank, now: DateTime(2026, 5, 1));

    await tester.binding.setSurfaceSize(const Size(800, 2600));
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
          home: const HomeScreen(),
        ),
      ),
    );
    await tester.pump();
    await pumpUntil(tester, find.text('Last Activity'));

    expect(find.text('Last active bank'), findsWidgets);
    expect(find.text('Unfinished banks'), findsOneWidget);
    expect(find.text('Unfinished bank'), findsWidgets);
    expect(find.byType(SubjectBankTile), findsWidgets);
  });
}
