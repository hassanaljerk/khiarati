import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/data/database/app_database.dart';
import 'package:khiarati/data/repositories/bank_repository.dart';
import 'package:khiarati/data/repositories/curriculum_repository.dart';
import 'package:khiarati/data/repositories/learning_repository.dart';
import 'package:khiarati/data/repositories/question_repository.dart';
import 'package:khiarati/data/repositories/statistics_repository.dart';
import 'package:khiarati/domain/entities/question.dart';
import 'package:khiarati/domain/entities/question_bank.dart';
import 'package:khiarati/domain/entities/statistics.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late Directory dir;
  late AppDatabase database;
  late BankRepository banks;
  late QuestionRepository questions;
  late LearningRepository learning;
  late CurriculumRepository curriculum;
  late StatisticsRepository statistics;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('khiarati_progress');
    database = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: p.join(dir.path, 'progress.db'),
    );
    banks = BankRepository(database);
    questions = QuestionRepository(database);
    learning = LearningRepository(database);
    curriculum = CurriculumRepository(database, questions, learning);
    statistics = StatisticsRepository(database, banks);
  });

  tearDown(() async {
    await database.close();
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  test('weak topics group by topic or lecture and keep real counts', () async {
    final int bankId =
        await banks.create(const QuestionBank(title: 'Chemistry'));
    final int chapterId = await curriculum.createChapter(bankId, 'Atoms');
    final int lectureId = await curriculum.createLecture(chapterId, 'Bonding');
    final int q1 = await questions.insert(
      Question(
        bankId: bankId,
        externalId: 'q1',
        text: 'Bond question',
        options: const <QuestionOption>[
          QuestionOption(position: 0, text: 'A'),
          QuestionOption(position: 1, text: 'B'),
        ],
        correctAnswerIndex: 0,
        lectureId: lectureId,
      ),
    );
    final int q2 = await questions.insert(
      Question(
        bankId: bankId,
        externalId: 'q2',
        text: 'Topic question',
        topic: 'Atomic structure',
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
        externalId: 'q3',
        text: 'Never missed',
        options: const <QuestionOption>[
          QuestionOption(position: 0, text: 'A'),
          QuestionOption(position: 1, text: 'B'),
        ],
        correctAnswerIndex: 0,
      ),
    );

    await learning.recordAnswer(
      questionId: q1,
      selectedIndex: 1,
      correct: false,
      now: DateTime(2026, 1, 1),
      masteryThreshold: 2,
    );
    await learning.recordAnswer(
      questionId: q1,
      selectedIndex: 1,
      correct: false,
      now: DateTime(2026, 1, 2),
      masteryThreshold: 2,
    );
    await learning.recordAnswer(
      questionId: q2,
      selectedIndex: 0,
      correct: true,
      now: DateTime(2026, 1, 2),
      masteryThreshold: 2,
    );

    final StatisticsSnapshot snapshot = await statistics.snapshot(
      now: DateTime(2026, 1, 3),
    );
    expect(snapshot.weakTopics.length, 1);
    final WeakTopic topic = snapshot.weakTopics.single;
    expect(topic.topic, 'Bonding');
    expect(topic.bankId, bankId);
    expect(topic.questionIds, <int>[q1]);
    expect(topic.incorrectAttempts, 2);
    expect(topic.totalAttempts, 2);
    expect(topic.progressBreakdown.total, 1);
    expect(snapshot.global.readiness.readiness, greaterThan(0));
    expect(snapshot.global.readiness.readiness, lessThanOrEqualTo(1));
  });
}
