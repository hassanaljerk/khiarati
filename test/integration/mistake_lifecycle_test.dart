import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/data/database/app_database.dart';
import 'package:khiarati/data/repositories/bank_repository.dart';
import 'package:khiarati/data/repositories/learning_repository.dart';
import 'package:khiarati/data/repositories/question_repository.dart';
import 'package:khiarati/data/repositories/statistics_repository.dart';
import 'package:khiarati/domain/entities/material.dart';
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
  late StatisticsRepository statistics;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('khiarati_mistake_lifecycle');
    database = await AppDatabase.open(
      factory: databaseFactoryFfiNoIsolate,
      path: p.join(dir.path, 'mistake_lifecycle.db'),
    );
    banks = BankRepository(database);
    questions = QuestionRepository(database);
    learning = LearningRepository(database);
    statistics = StatisticsRepository(database, banks);
  });

  tearDown(() async {
    await database.close();
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  test('resolving a mistake removes it from active count but keeps history',
      () async {
    final int materialId =
        await banks.createMaterial(const StudyMaterial(title: 'Biology'));
    final int bankId = await banks.create(
      QuestionBank(title: 'Biology bank', materialId: materialId),
    );
    final int wrongQuestion = await questions.insert(
      Question(
        bankId: bankId,
        externalId: 'q-wrong',
        text: 'Wrong question',
        options: const <QuestionOption>[
          QuestionOption(position: 0, text: 'A'),
          QuestionOption(position: 1, text: 'B'),
        ],
        correctAnswerIndex: 0,
      ),
    );
    await questions.insert(
      Question(
        bankId: bankId,
        externalId: 'q2',
        text: 'Question two',
        options: const <QuestionOption>[
          QuestionOption(position: 0, text: 'A'),
          QuestionOption(position: 1, text: 'B'),
        ],
        correctAnswerIndex: 0,
      ),
    );

    await learning.recordAnswer(
      questionId: wrongQuestion,
      selectedIndex: 1,
      correct: false,
      now: DateTime(2026, 12, 30, 10),
      masteryThreshold: 2,
    );
    var overviews = await banks.overviews(materialId: materialId);
    expect(overviews.single.totalQuestions, 2);
    expect(overviews.single.unreviewedMistakes, 1);
    var snapshot = await statistics.snapshot();
    expect(snapshot.global.incorrectAttempts, 1);
    expect(snapshot.global.totalAttempts, 1);

    await learning.recordAnswer(
      questionId: wrongQuestion,
      selectedIndex: 0,
      correct: true,
      now: DateTime(2026, 12, 30, 11),
      masteryThreshold: 2,
    );
    overviews = await banks.overviews(materialId: materialId);
    expect(overviews.single.unreviewedMistakes, 0);
    expect(overviews.single.totalQuestions, 2);
    snapshot = await statistics.snapshot();
    expect(snapshot.global.incorrectAttempts, 1);
    expect(snapshot.global.correctAttempts, 1);
    expect(snapshot.global.totalAttempts, 2);
    final attempts = await learning.attemptsForQuestion(wrongQuestion);
    expect(attempts, hasLength(2));
    expect(attempts.first.isCorrect, isFalse);
    expect(attempts.last.isCorrect, isTrue);
  });
}
