import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/data/database/app_database.dart';
import 'package:khiarati/data/repositories/bank_repository.dart';
import 'package:khiarati/data/repositories/exam_repository.dart';
import 'package:khiarati/data/repositories/statistics_repository.dart';
import 'package:khiarati/domain/entities/exam_record.dart';
import 'package:khiarati/domain/entities/material.dart';
import 'package:khiarati/domain/entities/question_bank.dart';
import 'package:khiarati/domain/entities/statistics.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late Directory dir;
  late AppDatabase database;
  late BankRepository banks;
  late ExamRepository exams;
  late StatisticsRepository statistics;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('khiarati_stats_exams');
    database = await AppDatabase.open(
      factory: databaseFactoryFfiNoIsolate,
      path: p.join(dir.path, 'stats_exams.db'),
    );
    banks = BankRepository(database);
    exams = ExamRepository(database);
    statistics = StatisticsRepository(database, banks);
  });

  tearDown(() async {
    await database.close();
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  test('completed exam count is exact and scoped, not capped by recent list',
      () async {
    final int biologyId =
        await banks.createMaterial(const StudyMaterial(title: 'Biology'));
    final int chemistryId =
        await banks.createMaterial(const StudyMaterial(title: 'Chemistry'));
    final int biologyBank = await banks.create(
      QuestionBank(title: 'Biology bank', materialId: biologyId),
    );
    final int chemistryBank = await banks.create(
      QuestionBank(title: 'Chemistry bank', materialId: chemistryId),
    );

    for (int i = 0; i < 12; i++) {
      final DateTime start = DateTime(2026, 12, 1, 10, i);
      await exams.saveExam(
        exam: ExamRecord(
          bankId: biologyBank,
          bankTitle: 'Biology bank',
          subjectScope: 'Biology',
          totalQuestions: 1,
          correctCount: 1,
          answeredCount: 1,
          durationSeconds: 60,
          startedAt: start,
          finishedAt: start.add(const Duration(minutes: 1)),
        ),
        questions: const <ExamQuestionRecord>[
          ExamQuestionRecord(
            questionId: null,
            questionText: 'Question',
            topic: '',
            selectedIndex: 0,
            correctIndex: 0,
            isCorrect: true,
            position: 0,
          ),
        ],
      );
    }
    final DateTime start = DateTime(2026, 12, 2, 10);
    await exams.saveExam(
      exam: ExamRecord(
        bankId: chemistryBank,
        bankTitle: 'Chemistry bank',
        subjectScope: 'Chemistry',
        totalQuestions: 1,
        correctCount: 0,
        answeredCount: 1,
        durationSeconds: 120,
        startedAt: start,
        finishedAt: start.add(const Duration(minutes: 2)),
      ),
      questions: const <ExamQuestionRecord>[
        ExamQuestionRecord(
          questionId: null,
          questionText: 'Question',
          topic: '',
          selectedIndex: 1,
          correctIndex: 0,
          isCorrect: false,
          position: 0,
        ),
      ],
    );

    final StatisticsSnapshot all = await statistics.snapshot();
    expect(all.completedExams, 13);
    final StatisticsSnapshot biology =
        await statistics.snapshot(bankId: biologyBank);
    expect(biology.completedExams, 12);
    expect((await exams.recentExams(bankId: biologyBank)).length, 10);
    final StatisticsSnapshot chemistry =
        await statistics.snapshot(bankId: chemistryBank);
    expect(chemistry.completedExams, 1);
  });
}
