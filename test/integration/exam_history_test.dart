import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/data/database/app_database.dart';
import 'package:khiarati/data/repositories/bank_repository.dart';
import 'package:khiarati/data/repositories/exam_repository.dart';
import 'package:khiarati/data/repositories/learning_repository.dart';
import 'package:khiarati/data/repositories/question_repository.dart';
import 'package:khiarati/domain/entities/exam_record.dart';
import 'package:khiarati/domain/entities/question.dart';
import 'package:khiarati/domain/entities/question_bank.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late Directory dir;
  late AppDatabase database;
  late BankRepository banks;
  late QuestionRepository questions;
  late LearningRepository learning;
  late ExamRepository exams;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('khiarati_exams');
    database = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: p.join(dir.path, 'exams.db'),
    );
    banks = BankRepository(database);
    questions = QuestionRepository(database);
    learning = LearningRepository(database);
    exams = ExamRepository(database);
  });

  tearDown(() async {
    await database.close();
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  test('exam history is stored separately and survives question soft delete',
      () async {
    final int bankId = await banks.create(const QuestionBank(title: 'Physics'));
    final int q1 = await questions.insert(
      const Question(
        bankId: 1,
        externalId: 'q1',
        text: 'Unit of force?',
        options: <QuestionOption>[
          QuestionOption(position: 0, text: 'Newton'),
          QuestionOption(position: 1, text: 'Joule'),
        ],
        correctAnswerIndex: 0,
      ),
    );
    final DateTime start = DateTime(2026, 1, 1, 10);
    final DateTime end = DateTime(2026, 1, 1, 10, 20);
    final int examId = await exams.saveExam(
      exam: ExamRecord(
        bankId: bankId,
        bankTitle: 'Physics',
        subjectScope: 'subject',
        totalQuestions: 1,
        correctCount: 1,
        answeredCount: 1,
        durationSeconds: 1200,
        startedAt: start,
        finishedAt: end,
      ),
      questions: <ExamQuestionRecord>[
        ExamQuestionRecord(
          questionId: q1,
          questionText: 'Unit of force?',
          topic: 'Mechanics',
          selectedIndex: 0,
          correctIndex: 0,
          isCorrect: true,
          position: 0,
        ),
      ],
    );
    expect(examId, isPositive);

    // Ordinary practice history was not touched by the exam.
    expect(await learning.statsForQuestion(q1), isNull);
    expect(await learning.statsForBank(bankId), isEmpty);

    final List<ExamRecord> recent = await exams.recentExams(bankId: bankId);
    expect(recent.length, 1);
    expect(recent.single.correctCount, 1);
    expect(recent.single.accuracy, 1);
    final List<ExamQuestionRecord> rows = await exams.questionsForExam(examId);
    expect(rows.single.questionText, 'Unit of force?');

    // Soft-deleting the question preserves the exam snapshot.
    await questions.softDeleteInBank(bankId, <int>[q1]);
    expect((await exams.recentExams(bankId: bankId)).length, 1);
    expect((await exams.questionsForExam(examId)).single.questionText,
        'Unit of force?');
  });
}
