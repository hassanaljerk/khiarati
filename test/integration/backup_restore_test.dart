import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/data/database/app_database.dart';
import 'package:khiarati/data/repositories/bank_repository.dart';
import 'package:khiarati/data/repositories/learning_repository.dart';
import 'package:khiarati/data/repositories/question_repository.dart';
import 'package:khiarati/data/repositories/study_group_repository.dart';
import 'package:khiarati/data/services/backup_service.dart';
import 'package:khiarati/domain/entities/attempt.dart';
import 'package:khiarati/domain/entities/question.dart';
import 'package:khiarati/domain/entities/question_bank.dart';
import 'package:khiarati/domain/entities/question_stats.dart';
import 'package:khiarati/domain/entities/study_group.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  Future<_TestDb> openDb() async {
    final _TestDb db = await _TestDb.open();
    addTearDown(db.close);
    return db;
  }

  test('restore into an empty database restores all tables and relationships',
      () async {
    final _TestDb source = await openDb();
    final int bankId = await source.addBank('Biology');
    final int q1 = await source.addQuestion(
      bankId,
      'q1',
      text: 'What is a cell?',
      options: <String>['A', 'B', 'C'],
      correct: 1,
      explanation: 'Cell theory.',
    );
    final int q2 = await source.addQuestion(bankId, 'q2');
    await source.answer(
      q1,
      correct: true,
      selected: 1,
      at: DateTime(2026, 1, 1),
    );
    await source.answer(
      q1,
      correct: true,
      selected: 1,
      at: DateTime(2026, 1, 2),
    );
    await source.answer(
      q2,
      correct: false,
      selected: 0,
      at: DateTime(2026, 1, 3),
    );
    final int groupId = await source.addGroup(bankId, 'Cells');
    await source.addMember(groupId, q1);
    await source.addMember(groupId, q2);

    final String exported = await source.backup.export();
    final Map<String, Object?> root = _decodeRoot(exported);
    final Map<String, List<Map<String, Object?>>> tables = _tablesOf(root);
    expect(
      tables.keys,
      containsAll(<String>[
        'banks',
        'questions',
        'options',
        'question_stats',
        'attempts',
        'study_groups',
        'group_questions',
      ]),
    );
    expect(tables['study_groups'], hasLength(1));
    expect(tables['group_questions'], hasLength(2));

    final _TestDb target = await openDb();
    await target.backup.restore(exported);

    final QuestionBank? bank = await target.banks.getById(bankId);
    expect(bank, isNotNull);
    expect(bank!.title, 'Biology');

    final List<Question> stored = await target.questions.getByBank(bankId);
    expect(stored, hasLength(2));
    expect(stored.first.id, q1);
    expect(stored.first.externalId, 'q1');
    expect(stored.first.correctAnswerText, 'B');
    expect(stored.first.options, hasLength(3));
    expect(stored.first.explanation, 'Cell theory.');

    final QuestionStats? stats1 = await target.learning.statsForQuestion(q1);
    expect(stats1, isNotNull);
    expect(stats1!.totalAttempts, 2);
    expect(stats1.correctAttempts, 2);
    expect(stats1.isMastered, isTrue);
    expect(stats1.lastSelectedIndex, 1);
    expect(await target.learning.attemptsForQuestion(q1), hasLength(2));

    final QuestionStats? stats2 = await target.learning.statsForQuestion(q2);
    expect(stats2!.totalAttempts, 1);
    expect(stats2.incorrectAttempts, 1);
    expect(stats2.isMastered, isFalse);
    expect(await target.learning.attemptsForQuestion(q2), hasLength(1));

    final List<StudyGroup> restoredGroups = await target.groups.forBank(bankId);
    expect(restoredGroups, hasLength(1));
    expect(restoredGroups.single.id, groupId);
    expect(restoredGroups.single.name, 'Cells');
    expect(
      await target.groups.questionIds(restoredGroups.single.id!),
      <int>[q1, q2],
    );
  });

  test('restore adds backup banks beside existing local banks without loss',
      () async {
    final _TestDb source = await openDb();
    final int backupBankId = await source.addBank('Backup Bank');
    final int backupQuestionId =
        await source.addQuestion(backupBankId, 'backup-q');
    await source.answer(
      backupQuestionId,
      correct: true,
      at: DateTime(2025, 12, 1),
    );
    final int backupGroupId =
        await source.addGroup(backupBankId, 'Backup Group');
    await source.addMember(backupGroupId, backupQuestionId);
    final String exported = await source.backup.export();

    final _TestDb local = await openDb();
    final int localBankId = await local.addBank('Local Bank');
    final int localQuestionId = await local.addQuestion(localBankId, 'local-q');
    await local.answer(
      localQuestionId,
      correct: true,
      at: DateTime(2026, 1, 1),
    );
    await local.answer(
      localQuestionId,
      correct: true,
      at: DateTime(2026, 1, 2),
    );
    final int localGroupId = await local.addGroup(localBankId, 'Local Group');
    await local.addMember(localGroupId, localQuestionId);

    await local.backup.restore(exported);

    final List<QuestionBank> allBanks = await local.banks.getAll();
    expect(allBanks, hasLength(2));
    expect(
      allBanks.map((QuestionBank b) => b.title).toSet(),
      <String>{'Local Bank', 'Backup Bank'},
    );
    expect((await local.banks.getById(localBankId))!.title, 'Local Bank');
    expect(
      (await local.questions.getByBank(localBankId))
          .map((Question q) => q.externalId),
      <String>['local-q'],
    );

    final QuestionStats? localStats =
        await local.learning.statsForQuestion(localQuestionId);
    expect(localStats!.totalAttempts, 2);
    expect(localStats.correctAttempts, 2);
    expect(localStats.isMastered, isTrue);
    expect(
      await local.learning.attemptsForQuestion(localQuestionId),
      hasLength(2),
    );

    final List<StudyGroup> localGroups =
        await local.groups.forBank(localBankId);
    expect(localGroups, hasLength(1));
    expect(localGroups.single.name, 'Local Group');
    expect(
      await local.groups.questionIds(localGroups.single.id!),
      <int>[localQuestionId],
    );

    final QuestionBank backupBank =
        allBanks.firstWhere((QuestionBank b) => b.title == 'Backup Bank');
    final List<Question> backupQuestions =
        await local.questions.getByBank(backupBank.id!);
    expect(backupQuestions, hasLength(1));
    expect(backupQuestions.single.externalId, 'backup-q');
    final QuestionStats? backupStats =
        await local.learning.statsForQuestion(backupQuestions.single.id!);
    expect(backupStats!.totalAttempts, 1);
    expect(backupStats.correctAttempts, 1);

    final List<StudyGroup> backupGroups =
        await local.groups.forBank(backupBank.id!);
    expect(backupGroups, hasLength(1));
    expect(backupGroups.single.name, 'Backup Group');
    expect(
      await local.groups.questionIds(backupGroups.single.id!),
      <int>[backupQuestions.single.id!],
    );
  });

  test('restoring the same backup twice creates no duplicate records',
      () async {
    final _TestDb source = await openDb();
    final int bankId = await source.addBank('Duplicate Check');
    final int q1 = await source.addQuestion(bankId, 'q1');
    final int q2 = await source.addQuestion(bankId, 'q2');
    await source.answer(q1, correct: true, at: DateTime(2026, 2, 1));
    await source.answer(q2, correct: false, at: DateTime(2026, 2, 2));
    final int groupId = await source.addGroup(bankId, 'Group');
    await source.addMember(groupId, q1);
    await source.addMember(groupId, q2);
    final String exported = await source.backup.export();

    final _TestDb local = await openDb();
    final int localBankId = await local.addBank('Local');
    final int localQuestionId = await local.addQuestion(localBankId, 'local-q');
    await local.answer(
      localQuestionId,
      correct: true,
      at: DateTime(2026, 2, 3),
    );
    final int localGroupId = await local.addGroup(localBankId, 'Local Group');
    await local.addMember(localGroupId, localQuestionId);

    await local.backup.restore(exported);
    final Map<String, int> firstCounts = await local.allCounts();
    final int firstQ1Total =
        (await local.learning.statsForQuestion(q1))!.totalAttempts;

    await local.backup.restore(exported);
    final Map<String, int> secondCounts = await local.allCounts();

    expect(secondCounts, equals(firstCounts));
    expect(firstCounts['banks'], 2);
    expect(firstCounts['questions'], 3);
    expect(firstCounts['study_groups'], 2);
    expect(firstCounts['group_questions'], 3);
    expect(firstCounts['attempts'], 3);
    expect((await local.learning.statsForQuestion(q1))!.totalAttempts,
        firstQ1Total);
    expect(await local.learning.attemptsForQuestion(q1), hasLength(1));
    expect(await local.learning.attemptsForQuestion(q2), hasLength(1));
    expect(
      await local.learning.attemptsForQuestion(localQuestionId),
      hasLength(1),
    );
  });

  test('independent attempts with identical timestamp and answer are preserved',
      () async {
    final _TestDb source = await openDb();
    final int bankId = await source.addBank('Same Timestamp');
    final int questionId = await source.addQuestion(bankId, 'q1');
    final DateTime at = DateTime(2026, 6, 1, 12);
    await source.answer(questionId, correct: true, selected: 0, at: at);
    await source.answer(questionId, correct: true, selected: 0, at: at);
    expect(await source.learning.attemptsForQuestion(questionId), hasLength(2));
    final String exported = await source.backup.export();

    final _TestDb target = await openDb();
    await target.backup.restore(exported);
    final QuestionBank targetBank = (await target.banks.getAll()).single;
    final Question targetQuestion =
        (await target.questions.getByBank(targetBank.id!)).single;
    expect(
      await target.learning.attemptsForQuestion(targetQuestion.id!),
      hasLength(2),
    );
    final QuestionStats? stats =
        await target.learning.statsForQuestion(targetQuestion.id!);
    expect(stats!.totalAttempts, 2);
    expect(stats.correctAttempts, 2);
    expect(stats.isMastered, isTrue);

    await target.backup.restore(exported);
    expect(
      await target.learning.attemptsForQuestion(targetQuestion.id!),
      hasLength(2),
    );
    expect(
      (await target.learning.statsForQuestion(targetQuestion.id!))!
          .totalAttempts,
      2,
    );
  });

  test('identical local and backup attempts merge by multiplicity', () async {
    final DateTime at = DateTime(2026, 6, 2, 12);
    final _TestDb source = await openDb();
    final int sourceBankId = await source.addBank('Overlap');
    final int sourceQuestionId = await source.addQuestion(sourceBankId, 'q1');
    await source.answer(sourceQuestionId, correct: true, selected: 0, at: at);
    await source.answer(sourceQuestionId, correct: true, selected: 0, at: at);
    final String exported = await source.backup.export();

    final _TestDb local = await openDb();
    final int localBankId = await local.addBank('Overlap');
    final int localQuestionId = await local.addQuestion(localBankId, 'q1');
    await local.answer(localQuestionId, correct: true, selected: 0, at: at);

    await local.backup.restore(exported);
    expect(
      await local.learning.attemptsForQuestion(localQuestionId),
      hasLength(2),
    );
    final QuestionStats? stats =
        await local.learning.statsForQuestion(localQuestionId);
    expect(stats!.totalAttempts, 2);
    expect(stats.correctAttempts, 2);
    expect(stats.isMastered, isTrue);

    await local.backup.restore(exported);
    expect(
      await local.learning.attemptsForQuestion(localQuestionId),
      hasLength(2),
    );
    expect(
      (await local.learning.statsForQuestion(localQuestionId))!.totalAttempts,
      2,
    );
  });

  test('conflicting ids for different records are remapped consistently',
      () async {
    final _TestDb local = await openDb();
    final int localBankId = await local.addBank('Local Bank');
    final int localQuestionId = await local.addQuestion(localBankId, 'local-q');
    await local.answer(
      localQuestionId,
      correct: true,
      at: DateTime(2026, 1, 1),
    );
    final int localGroupId = await local.addGroup(localBankId, 'Local Group');
    await local.addMember(localGroupId, localQuestionId);

    final _TestDb source = await openDb();
    final int backupBankId = await source.addBank('Backup Bank');
    final int backupQuestionId = await source.addQuestion(
      backupBankId,
      'backup-q',
      options: <String>['A', 'B'],
      correct: 1,
    );
    await source.answer(
      backupQuestionId,
      correct: true,
      selected: 1,
      at: DateTime(2025, 5, 5),
    );
    final int backupGroupId =
        await source.addGroup(backupBankId, 'Backup Group');
    await source.addMember(backupGroupId, backupQuestionId);
    final String exported = await source.backup.export();

    // Both databases independently generated ids 1 for different records.
    expect(localBankId, 1);
    expect(localQuestionId, 1);
    expect(localGroupId, 1);
    expect(backupBankId, 1);
    expect(backupQuestionId, 1);
    expect(backupGroupId, 1);

    await local.backup.restore(exported);

    final QuestionBank localBank = (await local.banks.getById(1))!;
    expect(localBank.title, 'Local Bank');
    final List<Question> localQuestions =
        await local.questions.getByBank(localBankId);
    expect(localQuestions, hasLength(1));
    expect(localQuestions.single.id, localQuestionId);
    expect(localQuestions.single.externalId, 'local-q');

    final List<QuestionBank> allBanks = await local.banks.getAll();
    expect(allBanks, hasLength(2));
    final QuestionBank backupBank =
        allBanks.firstWhere((QuestionBank b) => b.title == 'Backup Bank');
    expect(backupBank.id, isNot(1));

    final List<Question> backupQuestions =
        await local.questions.getByBank(backupBank.id!);
    expect(backupQuestions, hasLength(1));
    final Question backupQuestion = backupQuestions.single;
    expect(backupQuestion.externalId, 'backup-q');
    expect(backupQuestion.id, isNot(1));
    expect(backupQuestion.bankId, backupBank.id);

    final QuestionStats? backupStats =
        await local.learning.statsForQuestion(backupQuestion.id!);
    expect(backupStats!.totalAttempts, 1);
    expect(backupStats.correctAttempts, 1);
    expect(backupStats.lastSelectedIndex, 1);
    final List<Attempt> backupAttempts =
        await local.learning.attemptsForQuestion(backupQuestion.id!);
    expect(backupAttempts, hasLength(1));
    expect(backupAttempts.single.selectedIndex, 1);
    expect(backupAttempts.single.attemptedAt, DateTime(2025, 5, 5));

    final List<StudyGroup> backupGroups =
        await local.groups.forBank(backupBank.id!);
    expect(backupGroups, hasLength(1));
    final StudyGroup backupGroup = backupGroups.single;
    expect(backupGroup.name, 'Backup Group');
    expect(backupGroup.id, isNot(1));
    expect(
      await local.groups.questionIds(backupGroup.id!),
      <int>[backupQuestion.id!],
    );

    // The original local group and its membership are untouched.
    final List<StudyGroup> localGroups =
        await local.groups.forBank(localBankId);
    expect(localGroups, hasLength(1));
    expect(localGroups.single.id, 1);
    expect(localGroups.single.name, 'Local Group');
    expect(
      await local.groups.questionIds(1),
      <int>[localQuestionId],
    );
    expect(await local.count('attempts'), 2);
  });

  test('merges older and newer backup attempts without overwriting progress',
      () async {
    final _TestDb source = await openDb();
    final int sourceBankId = await source.addBank('Shared');
    final int sourceQ1 = await source.addQuestion(sourceBankId, 'q1');
    final int sourceQ2 = await source.addQuestion(sourceBankId, 'q2');
    // q1: older history than local.
    await source.answer(
      sourceQ1,
      correct: false,
      selected: 1,
      at: DateTime(2026, 1, 1),
    );
    await source.answer(
      sourceQ1,
      correct: true,
      selected: 0,
      at: DateTime(2026, 1, 2),
    );
    // q2: newer history than local.
    await source.answer(
      sourceQ2,
      correct: true,
      selected: 0,
      at: DateTime(2026, 1, 5),
    );
    await source.answer(
      sourceQ2,
      correct: true,
      selected: 0,
      at: DateTime(2026, 1, 6),
    );
    final String exported = await source.backup.export();

    final _TestDb local = await openDb();
    final int localBankId = await local.addBank('Shared');
    final int localQ1 = await local.addQuestion(
      localBankId,
      'q1',
      text: 'Local content stays',
      options: <String>['Local A', 'Local B', 'Local C'],
      correct: 2,
    );
    final int localQ2 = await local.addQuestion(localBankId, 'q2');
    // q1 local progress is newer and already mastered.
    await local.answer(
      localQ1,
      correct: true,
      selected: 2,
      at: DateTime(2026, 1, 10),
    );
    await local.answer(
      localQ1,
      correct: true,
      selected: 2,
      at: DateTime(2026, 1, 11),
    );
    // q2 local progress is older and not yet mastered.
    await local.answer(
      localQ2,
      correct: true,
      selected: 0,
      at: DateTime(2026, 1, 3),
    );

    await local.backup.restore(exported);

    final List<Question> storedLocalQuestions =
        await local.questions.getByBank(localBankId);
    expect(storedLocalQuestions, hasLength(2));
    final Question preserved =
        storedLocalQuestions.firstWhere((Question q) => q.externalId == 'q1');
    expect(preserved.id, localQ1);
    expect(preserved.text, 'Local content stays');
    expect(preserved.options, hasLength(3));
    expect(preserved.correctAnswerText, 'Local C');

    final QuestionStats? q1Stats =
        await local.learning.statsForQuestion(localQ1);
    expect(q1Stats!.totalAttempts, 4);
    expect(q1Stats.correctAttempts, 3);
    expect(q1Stats.incorrectAttempts, 1);
    expect(q1Stats.consecutiveCorrect, 2);
    expect(q1Stats.isMastered, isTrue);
    expect(q1Stats.lastAttemptedAt, DateTime(2026, 1, 11));
    expect(q1Stats.firstAttemptedAt, DateTime(2026, 1, 1));
    expect(q1Stats.lastSelectedIndex, 2);
    final List<Attempt> q1Attempts =
        await local.learning.attemptsForQuestion(localQ1);
    expect(q1Attempts, hasLength(4));
    expect(
      q1Attempts.map((Attempt a) => a.attemptedAt).toList(),
      <DateTime>[
        DateTime(2026, 1, 1),
        DateTime(2026, 1, 2),
        DateTime(2026, 1, 10),
        DateTime(2026, 1, 11),
      ],
    );

    final QuestionStats? q2Stats =
        await local.learning.statsForQuestion(localQ2);
    expect(q2Stats!.totalAttempts, 3);
    expect(q2Stats.correctAttempts, 3);
    expect(q2Stats.incorrectAttempts, 0);
    expect(q2Stats.consecutiveCorrect, 3);
    expect(q2Stats.isMastered, isTrue);
    expect(q2Stats.lastAttemptedAt, DateTime(2026, 1, 6));
    expect(await local.learning.attemptsForQuestion(localQ2), hasLength(3));

    final Map<String, int> firstCounts = await local.allCounts();
    await local.backup.restore(exported);
    expect(await local.allCounts(), equals(firstCounts));
    expect((await local.learning.statsForQuestion(localQ1))!.totalAttempts, 4);
    expect((await local.learning.statsForQuestion(localQ2))!.totalAttempts, 3);
    expect(await local.learning.attemptsForQuestion(localQ1), hasLength(4));
    expect(await local.learning.attemptsForQuestion(localQ2), hasLength(3));
  });

  test('restore merges memberships into an existing group without removal',
      () async {
    final _TestDb local = await openDb();
    final int localBankId = await local.addBank('Shared');
    final int localQuestionId = await local.addQuestion(localBankId, 'local-q');
    final int groupId = await local.addGroup(localBankId, 'Group A');
    await local.addMember(groupId, localQuestionId);

    final _TestDb source = await openDb();
    final int sourceBankId = await source.addBank('Shared');
    final int sourceQuestionId =
        await source.addQuestion(sourceBankId, 'backup-q');
    final int sourceGroupId = await source.addGroup(sourceBankId, 'Group A');
    await source.addMember(sourceGroupId, sourceQuestionId);
    final String exported = await source.backup.export();

    await local.backup.restore(exported);
    final List<StudyGroup> groups = await local.groups.forBank(localBankId);
    expect(groups, hasLength(1));
    expect(groups.single.id, groupId);
    final List<int> memberIds = await local.groups.questionIds(groupId);
    expect(memberIds, hasLength(2));
    expect(memberIds, contains(localQuestionId));
    final Question backupQuestion = (await local.questions.getByBank(
      localBankId,
    ))
        .firstWhere((Question q) => q.externalId == 'backup-q');
    expect(memberIds, contains(backupQuestion.id));

    await local.backup.restore(exported);
    expect(await local.groups.questionIds(groupId), hasLength(2));
  });

  test('an older backup missing group tables preserves local groups', () async {
    final _TestDb source = await openDb();
    final int sourceBankId = await source.addBank('Legacy Bank');
    final int sourceQuestionId =
        await source.addQuestion(sourceBankId, 'legacy-q');
    await source.answer(
      sourceQuestionId,
      correct: true,
      at: DateTime(2025, 8, 1),
    );
    final String exported = await source.backup.export();
    final Map<String, Object?> root = _decodeRoot(exported);
    final Map<String, List<Map<String, Object?>>> tables = _tablesOf(root);
    tables.remove('study_groups');
    tables.remove('group_questions');
    root['version'] = 1;
    root['tables'] = tables;
    final String legacyBackup = jsonEncode(root);

    final _TestDb local = await openDb();
    final int localBankId = await local.addBank('Local Bank');
    final int localQuestionId = await local.addQuestion(localBankId, 'local-q');
    final int localGroupId = await local.addGroup(localBankId, 'Keep Me');
    await local.addMember(localGroupId, localQuestionId);

    await local.backup.restore(legacyBackup);

    final List<QuestionBank> banks = await local.banks.getAll();
    expect(banks, hasLength(2));
    final List<StudyGroup> localGroups =
        await local.groups.forBank(localBankId);
    expect(localGroups, hasLength(1));
    expect(localGroups.single.name, 'Keep Me');
    expect(
      await local.groups.questionIds(localGroupId),
      <int>[localQuestionId],
    );
    final QuestionBank legacyBank =
        banks.firstWhere((QuestionBank b) => b.title == 'Legacy Bank');
    final List<Question> legacyQuestions =
        await local.questions.getByBank(legacyBank.id!);
    expect(legacyQuestions, hasLength(1));
    expect(legacyQuestions.single.externalId, 'legacy-q');
    final QuestionStats? stats =
        await local.learning.statsForQuestion(legacyQuestions.single.id!);
    expect(stats!.totalAttempts, 1);
    expect(stats.correctAttempts, 1);
  });

  test('corrupted or structurally invalid backups are rejected safely',
      () async {
    final _TestDb source = await openDb();
    final int bankId = await source.addBank('Valid');
    final int questionId = await source.addQuestion(bankId, 'q1');
    await source.answer(questionId, correct: true, at: DateTime(2026, 3, 1));
    final String valid = await source.backup.export();

    final _TestDb local = await openDb();
    final int localBankId = await local.addBank('Local');
    final int localQuestionId = await local.addQuestion(localBankId, 'local-q');
    await local.answer(
      localQuestionId,
      correct: true,
      at: DateTime(2026, 3, 2),
    );
    final Map<String, int> before = await local.allCounts();

    final List<String> invalidBackups = <String>['not json at all', '{'];
    invalidBackups.add(jsonEncode(<String, Object?>{
      'format': 'WRONG_FORMAT',
      'version': 2,
      'tables': <String, Object?>{},
    }));

    final Map<String, Object?> badVersion = _decodeRoot(valid);
    badVersion['version'] = 999;
    invalidBackups.add(jsonEncode(badVersion));

    final Map<String, Object?> missingCore = _decodeRoot(valid);
    final Map<String, List<Map<String, Object?>>> missingCoreTables =
        _tablesOf(missingCore);
    missingCoreTables.remove('banks');
    missingCore['tables'] = missingCoreTables;
    invalidBackups.add(jsonEncode(missingCore));

    final Map<String, Object?> badType = _decodeRoot(valid);
    final Map<String, List<Map<String, Object?>>> badTypeTables =
        _tablesOf(badType);
    badTypeTables['questions']!.first['text'] = 42;
    badType['tables'] = badTypeTables;
    invalidBackups.add(jsonEncode(badType));

    final Map<String, Object?> orphan = _decodeRoot(valid);
    final Map<String, List<Map<String, Object?>>> orphanTables =
        _tablesOf(orphan);
    orphanTables['questions']!.first['bank_id'] = 9999;
    orphan['tables'] = orphanTables;
    invalidBackups.add(jsonEncode(orphan));

    final Map<String, Object?> duplicate = _decodeRoot(valid);
    final Map<String, List<Map<String, Object?>>> duplicateTables =
        _tablesOf(duplicate);
    duplicateTables['options']!.add(
      Map<String, Object?>.of(duplicateTables['options']!.first),
    );
    duplicate['tables'] = duplicateTables;
    invalidBackups.add(jsonEncode(duplicate));

    for (final String invalid in invalidBackups) {
      await expectLater(
        local.backup.restore(invalid),
        throwsA(isA<BackupException>()),
      );
    }

    expect(await local.allCounts(), equals(before));
    expect((await local.banks.getById(localBankId))!.title, 'Local');
    expect(
      (await local.questions.getByBank(localBankId)).single.externalId,
      'local-q',
    );
  });

  test('a failure during restore rolls back every insertion', () async {
    final _TestDb source = await openDb();
    final int sourceBankId = await source.addBank('Backup Bank');
    final int sourceQuestionId =
        await source.addQuestion(sourceBankId, 'backup-q');
    await source.answer(
      sourceQuestionId,
      correct: true,
      at: DateTime(2026, 4, 1),
    );
    final int sourceGroupId =
        await source.addGroup(sourceBankId, 'Backup Group');
    await source.addMember(sourceGroupId, sourceQuestionId);
    final String exported = await source.backup.export();

    final _TestDb local = await openDb();
    final int localBankId = await local.addBank('Local Bank');
    final int localQuestionId = await local.addQuestion(localBankId, 'local-q');
    await local.answer(
      localQuestionId,
      correct: true,
      at: DateTime(2026, 4, 2),
    );
    final Map<String, int> before = await local.allCounts();

    await local.database.db.execute('''
      CREATE TRIGGER fail_restore BEFORE INSERT ON group_questions
      BEGIN
        SELECT RAISE(ABORT, 'forced failure');
      END
    ''');

    await expectLater(
      local.backup.restore(exported),
      throwsA(isA<BackupException>()),
    );

    expect(await local.allCounts(), equals(before));
    final List<QuestionBank> banks = await local.banks.getAll();
    expect(banks, hasLength(1));
    expect(banks.single.title, 'Local Bank');
    expect(
      await local.questions.getByBank(localBankId),
      hasLength(1),
    );
    final QuestionStats? stats =
        await local.learning.statsForQuestion(localQuestionId);
    expect(stats!.totalAttempts, 1);
    expect(stats.correctAttempts, 1);
    expect(before['study_groups'], 0);
  });
}

class _TestDb {
  _TestDb._(this.dir, this.database) {
    banks = BankRepository(database);
    questions = QuestionRepository(database);
    learning = LearningRepository(database);
    groups = StudyGroupRepository(database, learning);
    backup = BackupService(database);
  }

  final Directory dir;
  final AppDatabase database;
  late final BankRepository banks;
  late final QuestionRepository questions;
  late final LearningRepository learning;
  late final StudyGroupRepository groups;
  late final BackupService backup;

  static Future<_TestDb> open() async {
    final Directory dir =
        await Directory.systemTemp.createTemp('khiarati_backup');
    final AppDatabase database = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: p.join(dir.path, 'backup.db'),
    );
    return _TestDb._(dir, database);
  }

  Future<void> close() async {
    await database.close();
    if (dir.existsSync()) await dir.delete(recursive: true);
  }

  Future<int> addBank(String title) => banks.create(QuestionBank(title: title));

  Future<int> addQuestion(
    int bankId,
    String externalId, {
    String text = 'Question?',
    List<String> options = const <String>['A', 'B'],
    int correct = 0,
    String explanation = 'Because.',
  }) {
    return questions.insert(
      Question(
        bankId: bankId,
        externalId: externalId,
        text: text,
        options: <QuestionOption>[
          for (int i = 0; i < options.length; i++)
            QuestionOption(position: i, text: options[i]),
        ],
        correctAnswerIndex: correct,
        explanation: explanation,
      ),
    );
  }

  Future<void> answer(
    int questionId, {
    required bool correct,
    int selected = 0,
    required DateTime at,
    int threshold = 2,
  }) {
    return learning.recordAnswer(
      questionId: questionId,
      selectedIndex: selected,
      correct: correct,
      now: at,
      masteryThreshold: threshold,
    );
  }

  Future<int> addGroup(int bankId, String name) =>
      groups.create(StudyGroup(bankId: bankId, name: name));

  Future<void> addMember(int groupId, int questionId) =>
      groups.addQuestions(groupId, <int>[questionId]);

  Future<int> count(String table) async {
    final List<Map<String, Object?>> rows =
        await database.db.rawQuery('SELECT COUNT(*) AS c FROM $table');
    return rows.first['c'] as int;
  }

  Future<Map<String, int>> allCounts() async {
    return <String, int>{
      'materials': await count('materials'),
      'sources': await count('sources'),
      'banks': await count('banks'),
      'chapters': await count('chapters'),
      'lectures': await count('lectures'),
      'questions': await count('questions'),
      'options': await count('options'),
      'question_stats': await count('question_stats'),
      'attempts': await count('attempts'),
      'study_groups': await count('study_groups'),
      'group_questions': await count('group_questions'),
      'notes': await count('notes'),
      'bookmarks': await count('bookmarks'),
      'terms': await count('terms'),
      'flashcards': await count('flashcards'),
      'flashcard_reviews': await count('flashcard_reviews'),
      'exams': await count('exams'),
      'exam_questions': await count('exam_questions'),
    };
  }
}

Map<String, Object?> _decodeRoot(String raw) =>
    Map<String, Object?>.from(jsonDecode(raw) as Map);

Map<String, List<Map<String, Object?>>> _tablesOf(
  Map<String, Object?> root,
) {
  final Map<Object?, Object?> rawTables =
      Map<Object?, Object?>.from(root['tables']! as Map);
  final Map<String, List<Map<String, Object?>>> tables =
      <String, List<Map<String, Object?>>>{};
  rawTables.forEach((Object? key, Object? value) {
    tables[key! as String] = (value! as List<Object?>)
        .map((Object? row) => Map<String, Object?>.from(row! as Map))
        .toList();
  });
  return tables;
}
