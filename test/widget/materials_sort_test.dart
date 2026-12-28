import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/app/providers.dart';
import 'package:khiarati/core/widgets/material_card.dart';
import 'package:khiarati/data/database/app_database.dart';
import 'package:khiarati/data/repositories/bank_repository.dart';
import 'package:khiarati/data/repositories/learning_repository.dart';
import 'package:khiarati/data/repositories/question_repository.dart';
import 'package:khiarati/domain/entities/app_preferences.dart';
import 'package:khiarati/domain/entities/app_settings.dart';
import 'package:khiarati/domain/entities/material.dart';
import 'package:khiarati/domain/entities/question.dart';
import 'package:khiarati/domain/entities/question_bank.dart';
import 'package:khiarati/features/materials/materials_screen.dart';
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
    dir = await Directory.systemTemp.createTemp('khiarati_materials_sort');
    database = await AppDatabase.open(
      factory: databaseFactoryFfiNoIsolate,
      path: p.join(dir.path, 'materials_sort.db'),
    );
    banks = BankRepository(database);
    questions = QuestionRepository(database);
    learning = LearningRepository(database);
  });

  tearDown(() async {
    await database.close();
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  Future<int> seedMaterial({
    required String title,
    required DateTime updatedAt,
    required int correctAnswers,
  }) async {
    final int materialId = await banks.createMaterial(
      StudyMaterial(title: title),
      now: updatedAt,
    );
    if (correctAnswers == 0) return materialId;
    final int bankId = await banks.create(
      QuestionBank(title: '$title bank', materialId: materialId),
      now: updatedAt,
    );
    final int questionId = await questions.insert(
      Question(
        bankId: bankId,
        externalId: 'q-${title.toLowerCase()}',
        text: '$title question',
        options: const <QuestionOption>[
          QuestionOption(position: 0, text: 'A'),
          QuestionOption(position: 1, text: 'B'),
        ],
        correctAnswerIndex: 0,
        explanation: '$title explanation',
      ),
      now: updatedAt,
    );
    for (int i = 0; i < correctAnswers; i++) {
      await learning.recordAnswer(
        questionId: questionId,
        selectedIndex: 0,
        correct: true,
        now: DateTime(2026, 6, 1, 10, i),
        masteryThreshold: 2,
      );
    }
    return materialId;
  }

  List<String> visibleTitles(WidgetTester tester) {
    return tester
        .widgetList<MaterialCard>(find.byType(MaterialCard))
        .map((MaterialCard card) => card.overview.material.title)
        .toList();
  }

  Future<void> selectSort(WidgetTester tester, String label) async {
    await tester.tap(find.byKey(const ValueKey<String>('materials-sort')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(label).last);
    await tester.pumpAndSettle();
  }

  testWidgets('materials keep legacy recent, name and progress sorting', (
    WidgetTester tester,
  ) async {
    await seedMaterial(
      title: 'Alpha',
      updatedAt: DateTime(2026, 5, 1),
      correctAnswers: 2,
    );
    await seedMaterial(
      title: 'Zeta',
      updatedAt: DateTime(2026, 5, 3),
      correctAnswers: 1,
    );
    await seedMaterial(
      title: 'Middle',
      updatedAt: DateTime(2026, 5, 2),
      correctAnswers: 0,
    );

    await tester.binding.setSurfaceSize(const Size(800, 2200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(database),
          bootstrapSettingsProvider.overrideWithValue(
            const AppSettings(language: AppLanguage.english),
          ),
        ],
        child: const MaterialApp(
          locale: Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: <LocalizationsDelegate<Object>>[
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: MaterialsScreen(),
        ),
      ),
    );
    await tester.pump();
    await pumpUntil(tester, find.text('Zeta'));

    expect(visibleTitles(tester), <String>['Zeta', 'Middle', 'Alpha']);

    await selectSort(tester, 'Name');
    expect(visibleTitles(tester), <String>['Alpha', 'Middle', 'Zeta']);

    await selectSort(tester, 'Progress');
    expect(visibleTitles(tester), <String>['Alpha', 'Zeta', 'Middle']);

    await tester.enterText(find.byType(TextField), 'middle');
    await tester.pump();
    expect(visibleTitles(tester), <String>['Middle']);
  });
}
