import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/data/database/app_database.dart';
import 'package:khiarati/data/repositories/bank_repository.dart';
import 'package:khiarati/data/repositories/learning_repository.dart';
import 'package:khiarati/data/repositories/question_repository.dart';
import 'package:khiarati/data/repositories/statistics_repository.dart';
import 'package:khiarati/data/repositories/study_group_repository.dart';
import 'package:khiarati/data/services/backup_service.dart';
import 'package:khiarati/data/services/import_service.dart';
import 'package:khiarati/domain/entities/group_summary.dart';
import 'package:khiarati/domain/entities/question.dart';
import 'package:khiarati/domain/entities/question_bank.dart';
import 'package:khiarati/domain/entities/statistics.dart';
import 'package:khiarati/domain/entities/study_group.dart';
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
  late BackupService backup;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('khiarati_kq2');
    database = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: p.join(dir.path, 'kq2.db'),
    );
    banks = BankRepository(database);
    questions = QuestionRepository(database);
    learning = LearningRepository(database);
    statistics = StatisticsRepository(database, banks);
    groups = StudyGroupRepository(database, learning);
    importService = ImportService(database, banks, questions, groups);
    backup = BackupService(database);
  });

  tearDown(() async {
    await database.close();
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  Future<void> answer(
    int questionId, {
    required bool correct,
    DateTime? now,
  }) async {
    await learning.recordAnswer(
      questionId: questionId,
      selectedIndex: 0,
      correct: correct,
      now: now ?? DateTime(2026, 6, 1),
      masteryThreshold: 2,
    );
  }

  test('a KQ2 import stores the bank name, questions and explanations',
      () async {
    final ImportPreview preview = parser.parse(fixture('valid_kq2.json'));
    final ImportReport report = await importService.commit(preview);

    expect(report.bankTitle, 'Human Anatomy');
    expect(report.inserted, 3);
    expect(report.updated, 0);
    expect(report.invalid, 0);

    final QuestionBank? bank = await banks.getById(report.bankId);
    expect(bank!.title, 'Human Anatomy');
    expect(bank.language, 'en');

    final List<Question> stored = await questions.getByBank(report.bankId);
    expect(stored.length, 3);
    expect(stored.first.externalId, '1');
    expect(stored.first.correctAnswerText, 'Heart');
    expect(stored.first.options.length, 4);
    expect(stored.first.explanation, isNotEmpty);
    expect(stored[1].correctAnswerText, 'Exchange oxygen and carbon dioxide');
    expect(stored[2].correctAnswerText, 'Four');
  });

  test('the approved bank name overrides the suggested name', () async {
    final ImportPreview preview = parser.parse(fixture('valid_kq2.json'));
    final ImportResolution resolution = await importService.resolve(
      preview,
      newBankTitle: '  My Approved Name  ',
    );
    expect(resolution.bankTitle, 'My Approved Name');

    final ImportReport report = await importService.commit(
      preview,
      newBankTitle: '  My Approved Name  ',
    );
    expect(report.bankTitle, 'My Approved Name');
    expect((await banks.getById(report.bankId))!.title, 'My Approved Name');
  });

  test('duplicate bank titles are detected case-insensitively', () async {
    await banks.create(const QuestionBank(title: 'Human Anatomy'));
    expect(await banks.findByTitle('human anatomy'), isNotNull);
    expect(await banks.findByTitle('  HUMAN ANATOMY  '), isNotNull);
    expect(await banks.findByTitle('Other'), isNull);
    expect(await banks.findByTitle('   '), isNull);
  });

  test('renaming a bank preserves questions, ids and learning history',
      () async {
    final ImportReport report = await importService.commit(
      parser.parse(fixture('valid_kq2.json')),
    );
    final List<Question> before = await questions.getByBank(report.bankId);
    await answer(before[0].id!, correct: true);
    await answer(before[0].id!, correct: true);
    await answer(before[1].id!, correct: false, now: DateTime(2026, 6, 2));
    final GlobalStatistics statsBefore = (await statistics.snapshot()).global;

    await banks.rename(report.bankId, 'Renamed Anatomy');

    final QuestionBank? renamed = await banks.getById(report.bankId);
    expect(renamed!.title, 'Renamed Anatomy');
    final List<Question> after = await questions.getByBank(report.bankId);
    expect(after.length, before.length);
    for (int i = 0; i < before.length; i++) {
      expect(after[i].id, before[i].id);
      expect(after[i].text, before[i].text);
      expect(after[i].correctAnswerText, before[i].correctAnswerText);
      expect(after[i].explanation, before[i].explanation);
    }

    final stats0 = await learning.statsForQuestion(before[0].id!);
    expect(stats0!.isMastered, isTrue);
    expect(stats0.totalAttempts, 2);
    expect(stats0.correctAttempts, 2);
    final attempts0 = await learning.attemptsForQuestion(before[0].id!);
    expect(attempts0.length, 2);
    final stats1 = await learning.statsForQuestion(before[1].id!);
    expect(stats1!.incorrectAttempts, 1);
    expect(stats1.totalAttempts, 1);

    final GlobalStatistics statsAfter = (await statistics.snapshot()).global;
    expect(statsAfter.totalQuestions, statsBefore.totalQuestions);
    expect(statsAfter.masteredQuestions, statsBefore.masteredQuestions);
    expect(
      statsAfter.initialMasteryQuestions,
      statsBefore.initialMasteryQuestions,
    );
    expect(statsAfter.totalAttempts, statsBefore.totalAttempts);
    expect(statsAfter.correctAttempts, statsBefore.correctAttempts);
  });

  test(
      're-importing KQ2 preserves history and revokes mastery only on '
      'a significant change', () async {
    final ImportReport first = await importService.commit(
      parser.parse(fixture('valid_kq2.json')),
    );
    final Question question = (await questions.getByBank(first.bankId)).first;
    await answer(question.id!, correct: true);
    await answer(question.id!, correct: true);

    final ImportReport identical = await importService.commit(
      parser.parse(fixture('valid_kq2.json')),
      existingBankId: first.bankId,
    );
    expect(identical.inserted, 0);
    expect(identical.skipped, 3);
    expect((await learning.statsForQuestion(question.id!))!.isMastered, isTrue);

    final String changed = fixture('valid_kq2.json').replaceFirst(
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
    expect(stats!.isMastered, isFalse);
    expect(stats.totalAttempts, 2);
    expect(stats.correctAttempts, 2);
    expect(await learning.attemptsForQuestion(question.id!), hasLength(2));
    final stored = (await questions.getByBank(first.bankId)).first;
    expect(stored.id, question.id);
  });

  test('progress counts, segmented breakdown and arithmetic average', () async {
    final Map<String, Object?> payload = <String, Object?>{
      'f': 'KQ2',
      'n': 'Progress bank',
      'l': 'en',
      'q': <Map<String, Object?>>[
        for (int i = 1; i <= 5; i++)
          <String, Object?>{
            'i': '$i',
            't': 'Question $i?',
            'o': <String>['A', 'B', 'C', 'D'],
            'a': 'A',
            'e': 'Explanation $i.',
          },
      ],
    };
    final ImportReport report =
        await importService.commit(parser.parse(jsonEncode(payload)));
    final List<Question> stored = await questions.getByBank(report.bankId);

    // q1, q2: correct twice -> mastered (2/5 = 40%).
    await answer(stored[0].id!, correct: true);
    await answer(stored[0].id!, correct: true);
    await answer(stored[1].id!, correct: true);
    await answer(stored[1].id!, correct: true);
    // q3: correct once, not mastered -> principle mastery (3/5 = 60%
    // including the two mastered questions, which are independent).
    await answer(stored[2].id!, correct: true);
    // q4: wrong only -> counts neither mastery nor initial mastery.
    await answer(stored[3].id!, correct: false);
    // q5: untouched.

    final overview = (await banks.overviews()).single;
    expect(overview.totalQuestions, 5);
    expect(overview.masteredQuestions, 2);
    expect(overview.initialMasteryQuestions, 3);
    expect(overview.attemptedQuestions, 4);
    expect(overview.progressBreakdown.completedMasteryPercent, 40);
    expect(overview.progressBreakdown.initialMasteryPercent, 60);
    expect(overview.progressBreakdown.overallPercent, 50);
    expect(overview.progressBreakdown.remaining, 3);
    expect(overview.progress, closeTo(0.50, 0.0001));

    final GlobalStatistics global = (await statistics.snapshot()).global;
    expect(global.totalQuestions, 5);
    expect(global.masteredQuestions, 2);
    expect(global.initialMasteryQuestions, 3);
    expect(global.unmasteredQuestions, 3);
    expect(global.unansweredQuestions, 1);
    expect(global.totalAttempts, 6);
    expect(global.correctAttempts, 5);
    expect(global.incorrectAttempts, 1);
    expect(global.progressBreakdown.overallPercent, 50);

    final int groupId =
        await groups.create(StudyGroup(bankId: report.bankId, name: 'G'));
    await groups.addQuestions(groupId, <int>[
      stored[0].id!,
      stored[1].id!,
      stored[2].id!,
      stored[3].id!,
    ]);
    final GroupSummary summary =
        (await groups.summariesForBank(report.bankId)).single;
    expect(summary.total, 4);
    expect(summary.mastered, 2);
    expect(summary.initialMastery, 3);
    expect(summary.attempted, 4);
    expect(summary.progressBreakdown.completedMasteryPercent, 50);
    expect(summary.progressBreakdown.initialMasteryPercent, 75);
    expect(summary.progressBreakdown.overallPercent, 62.5);
  });

  test('backup and restore keep KQ2 banks and learning history', () async {
    final ImportReport report = await importService.commit(
      parser.parse(fixture('valid_kq2.json')),
    );
    final List<Question> stored = await questions.getByBank(report.bankId);
    await answer(stored[0].id!, correct: true);
    await answer(stored[0].id!, correct: true);
    await answer(stored[1].id!, correct: false);

    final String exported = await backup.export();
    await backup.wipe();
    expect(await banks.getAll(), isEmpty);
    expect(await questions.getByBank(report.bankId), isEmpty);

    await backup.restore(exported);
    final QuestionBank? restoredBank = await banks.getById(report.bankId);
    expect(restoredBank!.title, 'Human Anatomy');
    final List<Question> restored = await questions.getByBank(report.bankId);
    expect(restored.length, 3);
    expect(restored.first.explanation, stored.first.explanation);
    expect(restored.first.correctAnswerText, 'Heart');
    final stats = await learning.statsForQuestion(stored[0].id!);
    expect(stats!.isMastered, isTrue);
    expect(stats.totalAttempts, 2);
    expect(await learning.attemptsForQuestion(stored[0].id!), hasLength(2));
    expect(
      (await learning.statsForQuestion(stored[1].id!))!.incorrectAttempts,
      1,
    );
  });

  test('commit rejects malformed previews and unknown banks without writes',
      () async {
    const ImportPreview malformed = ImportPreview(
      title: 'Malformed',
      language: 'en',
      description: '',
      totalQuestions: 1,
      validQuestions: <ParsedQuestion>[
        ParsedQuestion(
          externalId: 'bad',
          text: 'Question?',
          options: <String>['A', 'A'],
          correctAnswerIndex: 0,
          explanation: 'Because.',
          sourceIndex: 1,
        ),
      ],
      issues: <ImportIssue>[],
      duplicateIds: <String>[],
      hasFatal: false,
    );
    expect(malformed.canImport, isTrue);
    await expectLater(
      importService.commit(malformed),
      throwsArgumentError,
    );
    expect(await banks.getAll(), isEmpty);
    expect(await database.db.query('questions'), isEmpty);

    final ImportPreview valid = parser.parse(fixture('valid_kq2.json'));
    await expectLater(
      importService.resolve(valid, existingBankId: 999999),
      throwsArgumentError,
    );
    await expectLater(
      importService.commit(valid, existingBankId: 999999),
      throwsArgumentError,
    );
    expect(await banks.getAll(), isEmpty);
    expect(await database.db.query('questions'), isEmpty);
  });

  test('failed question persistence rolls back the new bank and material',
      () async {
    await database.db.execute('''
      CREATE TRIGGER fail_question BEFORE INSERT ON questions
      BEGIN
        SELECT RAISE(ABORT, 'forced failure');
      END
    ''');
    await expectLater(
      importService.commit(parser.parse(fixture('valid_kq2.json'))),
      throwsA(isA<DatabaseException>()),
    );
    expect(await banks.getAll(), isEmpty);
    expect(await database.db.query('questions'), isEmpty);
    expect(await database.db.query('materials'), isEmpty);
  });
}
