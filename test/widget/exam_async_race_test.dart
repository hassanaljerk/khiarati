import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/app/providers.dart';
import 'package:khiarati/data/database/app_database.dart';
import 'package:khiarati/data/repositories/exam_repository.dart';
import 'package:khiarati/domain/entities/app_preferences.dart';
import 'package:khiarati/domain/entities/app_settings.dart';
import 'package:khiarati/domain/entities/exam_record.dart';
import 'package:khiarati/domain/entities/question.dart';
import 'package:khiarati/features/exam/exam_result_screen.dart';
import 'package:khiarati/features/exam/exam_screen.dart';
import 'package:khiarati/l10n/app_localizations.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late Directory dir;
  late AppDatabase database;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('khiarati_exam_race');
    database = await AppDatabase.open(
      factory: databaseFactoryFfiNoIsolate,
      path: p.join(dir.path, 'exam_race.db'),
    );
  });

  tearDown(() async {
    await database.close();
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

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

  testWidgets(
    'confirming exam finish after timer expiry saves exactly once',
    (WidgetTester tester) async {
      final _ControlledExamRepository exams =
          _ControlledExamRepository(database);
      const Question question = Question(
        id: 1,
        bankId: 1,
        externalId: 'exam-q1',
        text: 'Exam question',
        options: <QuestionOption>[
          QuestionOption(position: 0, text: 'A'),
          QuestionOption(position: 1, text: 'B'),
        ],
        correctAnswerIndex: 0,
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(database),
            examRepositoryProvider.overrideWithValue(exams),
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
            home: const ExamScreen(
              bankId: 1,
              bankTitle: 'Exam Bank',
              questions: <Question>[question],
              durationMinutes: 1,
            ),
          ),
        ),
      );
      await tester.pump();
      await pumpUntil(tester, find.text('Exam question'));

      await tester.tap(find.text('A'));
      await tester.pump();
      await tester.tap(find.text('Finish exam'));
      await tester.pump();
      expect(find.text('Finish exam?'), findsOneWidget);

      // The countdown must stay paused while the confirmation dialog is open;
      // otherwise expiry would race with the manual finish action.
      await tester.pump(const Duration(seconds: 65));
      expect(exams.saveCalls, 0);
      expect(find.text('Finish exam?'), findsOneWidget);

      await tester.tap(find.text('Finish'));
      await tester.pump();
      await pumpUntil(tester, find.byType(ExamResultScreen));
      expect(exams.saveCalls, 1);

      await tester.pump(const Duration(seconds: 2));
      expect(exams.saveCalls, 1);
    },
  );
}

class _ControlledExamRepository extends ExamRepository {
  _ControlledExamRepository(super.database);

  int saveCalls = 0;

  @override
  Future<int> saveExam({
    required ExamRecord exam,
    required List<ExamQuestionRecord> questions,
  }) {
    saveCalls++;
    return super.saveExam(exam: exam, questions: questions);
  }
}
