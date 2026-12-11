import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/data/database/app_database.dart';
import 'package:khiarati/data/repositories/bank_repository.dart';
import 'package:khiarati/data/repositories/learning_repository.dart';
import 'package:khiarati/data/repositories/question_repository.dart';
import 'package:khiarati/data/repositories/statistics_repository.dart';
import 'package:khiarati/data/repositories/study_group_repository.dart';
import 'package:khiarati/data/services/import_service.dart';
import 'package:khiarati/domain/entities/question.dart';
import 'package:khiarati/domain/entities/question_bank.dart';
import 'package:khiarati/domain/services/import_models.dart';
import 'package:khiarati/domain/services/import_parser.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  const ImportParser parser = ImportParser();
  String fixture(String name) => File('test/fixtures/$name').readAsStringSync();

  late Directory dir;
  late AppDatabase database;
  late BankRepository banks;
  late QuestionRepository questions;
  late LearningRepository learning;
  late StatisticsRepository statistics;
  late StudyGroupRepository groups;
  late ImportService importService;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('khiarati_test');
    database = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: p.join(dir.path, 'khiarati.db'),
    );
    banks = BankRepository(database);
    questions = QuestionRepository(database);
    learning = LearningRepository(database);
    statistics = StatisticsRepository(database, banks);
    groups = StudyGroupRepository(database, learning);
    importService = ImportService(database, banks, questions, groups);
  });

  tearDown(() async {
    await database.close();
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  test('a bank can be created and read back', () async {
    final int id = await banks.create(
      const QuestionBank(title: 'Biology', language: 'en'),
    );
    final QuestionBank? bank = await banks.getById(id);
    expect(bank, isNotNull);
    expect(bank!.title, 'Biology');
    final List<dynamic> overviews = await banks.overviews();
    expect(overviews.length, 1);
  });

  test('importing stores questions and options', () async {
    final ImportPreview preview = parser.parse(fixture('valid_en.json'));
    final ImportReport report = await importService.commit(preview);

    expect(report.inserted, 3);
    expect(report.updated, 0);
    expect(report.skipped, 0);

    final List<Question> stored = await questions.getByBank(report.bankId);
    expect(stored.length, 3);
    expect(stored.first.options.length, 4);
    expect(stored.first.correctAnswerText, 'Heart');
    expect(stored[1].options.length, 3);
  });

  test('answering twice masters a question and records attempts', () async {
    final ImportReport report = await importService.commit(
      parser.parse(fixture('valid_en.json')),
    );
    final Question question = (await questions.getByBank(report.bankId)).first;

    final DateTime now = DateTime(2026, 3, 1);
    await learning.recordAnswer(
      questionId: question.id!,
      selectedIndex: question.correctAnswerIndex,
      correct: true,
      now: now,
      masteryThreshold: 2,
    );
    var stats = await learning.statsForQuestion(question.id!);
    expect(stats!.isMastered, isFalse);

    await learning.recordAnswer(
      questionId: question.id!,
      selectedIndex: question.correctAnswerIndex,
      correct: true,
      now: now,
      masteryThreshold: 2,
    );
    stats = await learning.statsForQuestion(question.id!);
    expect(stats!.isMastered, isTrue);
    expect(stats.totalAttempts, 2);

    final attempts = await learning.attemptsForQuestion(question.id!);
    expect(attempts.length, 2);
  });

  test(
      'reimporting preserves history, updates in place and revokes mastery '
      'only on a significant change', () async {
    final ImportReport first = await importService.commit(
      parser.parse(fixture('valid_en.json')),
    );
    final Question question = (await questions.getByBank(first.bankId)).first;

    // Master the question.
    for (int i = 0; i < 2; i++) {
      await learning.recordAnswer(
        questionId: question.id!,
        selectedIndex: question.correctAnswerIndex,
        correct: true,
        now: DateTime(2026, 3, 2),
        masteryThreshold: 2,
      );
    }

    // Identical reimport: nothing changes and mastery survives.
    final ImportReport identical = await importService.commit(
      parser.parse(fixture('valid_en.json')),
      existingBankId: first.bankId,
    );
    expect(identical.inserted, 0);
    expect(identical.skipped, 3);
    expect((await learning.statsForQuestion(question.id!))!.isMastered, isTrue);

    // Significant change: question text differs.
    final String changed = fixture('valid_en.json').replaceFirst(
      'Which organ pumps blood throughout the body?',
      'Which organ pumps blood around the whole body?',
    );
    final ImportReport update = await importService.commit(
      parser.parse(changed),
      existingBankId: first.bankId,
    );
    expect(update.updated, 1);
    expect(update.skipped, 2);

    final stats = await learning.statsForQuestion(question.id!);
    // Mastery revoked, but the full history is intact.
    expect(stats!.isMastered, isFalse);
    expect(stats.totalAttempts, 2);
    expect(stats.correctAttempts, 2);
    expect((await learning.attemptsForQuestion(question.id!)).length, 2);
  });

  test('deleting a bank removes only that bank', () async {
    final ImportReport a = await importService.commit(
      parser.parse(fixture('valid_en.json')),
    );
    final ImportReport b = await importService.commit(
      parser.parse(fixture('valid_ar.json')),
    );

    await banks.delete(a.bankId);

    expect(await banks.getById(a.bankId), isNull);
    expect(await banks.getById(b.bankId), isNotNull);
    expect((await questions.getByBank(a.bankId)).isEmpty, isTrue);
    expect((await questions.getByBank(b.bankId)).isNotEmpty, isTrue);
  });

  test('statistics are computed from stored rows', () async {
    final ImportReport report = await importService.commit(
      parser.parse(fixture('valid_en.json')),
    );
    final List<Question> stored = await questions.getByBank(report.bankId);

    await learning.recordAnswer(
      questionId: stored[0].id!,
      selectedIndex: stored[0].correctAnswerIndex,
      correct: true,
      now: DateTime.now(),
      masteryThreshold: 2,
    );
    await learning.recordAnswer(
      questionId: stored[1].id!,
      selectedIndex:
          (stored[1].correctAnswerIndex + 1) % stored[1].options.length,
      correct: false,
      now: DateTime.now(),
      masteryThreshold: 2,
    );

    final snapshot = await statistics.snapshot();
    expect(snapshot.global.totalQuestions, 3);
    expect(snapshot.global.totalAttempts, 2);
    expect(snapshot.global.correctAttempts, 1);
    expect(snapshot.global.incorrectAttempts, 1);
    expect(snapshot.global.accuracy, closeTo(0.5, 0.0001));
    expect(snapshot.weakQuestions.length, 1);
    expect(snapshot.banks.length, 1);
  });
}
