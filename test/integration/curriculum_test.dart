import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/core/constants/app_constants.dart';
import 'package:khiarati/data/database/app_database.dart';
import 'package:khiarati/data/repositories/bank_repository.dart';
import 'package:khiarati/data/repositories/curriculum_repository.dart';
import 'package:khiarati/data/repositories/learning_repository.dart';
import 'package:khiarati/data/repositories/question_repository.dart';
import 'package:khiarati/domain/entities/curriculum.dart';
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
  late CurriculumRepository curriculum;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('khiarati_curriculum');
    database = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: p.join(dir.path, 'curriculum.db'),
    );
    banks = BankRepository(database);
    questions = QuestionRepository(database);
    learning = LearningRepository(database);
    curriculum = CurriculumRepository(database, questions, learning);
  });

  tearDown(() async {
    await database.close();
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  Future<int> addQuestion(int bankId, String externalId, {int? lectureId}) {
    return questions.insert(
      Question(
        bankId: bankId,
        externalId: externalId,
        text: 'Question $externalId',
        options: const <QuestionOption>[
          QuestionOption(position: 0, text: 'A'),
          QuestionOption(position: 1, text: 'B'),
        ],
        correctAnswerIndex: 0,
        explanation: 'Because A.',
        lectureId: lectureId,
      ),
    );
  }

  test('chapters and lectures organize questions without touching history',
      () async {
    final int bankId =
        await banks.create(const QuestionBank(title: 'Chemistry'));
    final int chapterId = await curriculum.createChapter(
      bankId,
      'Chapter 1',
      description: 'Basics',
    );
    final int lectureId =
        await curriculum.createLecture(chapterId, 'Matter and states');
    final int q1 = await addQuestion(bankId, 'q1', lectureId: lectureId);
    final int q2 = await addQuestion(bankId, 'q2');
    await addQuestion(bankId, 'q3', lectureId: lectureId);

    // Master one question twice; history must survive lecture deletion.
    for (int i = 0; i < 2; i++) {
      await learning.recordAnswer(
        questionId: q1,
        selectedIndex: 0,
        correct: true,
        now: DateTime(2026, 1, 1, 10, i),
        masteryThreshold: 2,
      );
    }

    SubjectCurriculum tree = await curriculum.curriculumForBank(bankId);
    expect(tree.chapterCount, 1);
    expect(tree.lectureCount, 1);
    expect(tree.totalQuestions, 3);
    expect(tree.unassignedQuestionIds, <int>[q2]);
    final LectureSummary lecture = tree.chapters.single.lectures.single;
    expect(lecture.lecture.title, 'Matter and states');
    expect(lecture.questionCount, 2);
    expect(lecture.questionIds.length, 2);
    expect(lecture.progressBreakdown.total, 2);
    expect(lecture.progressBreakdown.mastered, 1);
    expect(tree.chapters.single.progressBreakdown.total, 2);

    // Unassigning one question keeps it in the bank and keeps its progress.
    await curriculum.assignQuestionsToLecture(<int>[q1], null);
    final Question? unassigned = await questions.getById(q1);
    expect(unassigned, isNotNull);
    expect(unassigned!.lectureId, isNull);
    expect((await learning.statsForQuestion(q1))!.isMastered, isTrue);

    // Deleting the lecture keeps questions and statistics.
    await curriculum.assignQuestionsToLecture(<int>[q1], lectureId);
    await curriculum.deleteLecture(lectureId);
    expect(await curriculum.lectureById(lectureId), isNull);
    expect((await questions.getById(q1))!.lectureId, isNull);
    expect((await questions.getByBank(bankId)).length, 3);
    expect((await learning.statsForQuestion(q1))!.isMastered, isTrue);

    // Deleting the chapter keeps its questions too.
    await curriculum.deleteChapter(chapterId);
    expect(await curriculum.chaptersForBank(bankId), isEmpty);
    expect((await questions.getByBank(bankId)).length, 3);
    expect((await learning.statsForQuestion(q1))!.totalAttempts, 2);
  });

  test('assigning a question from another subject is rejected', () async {
    final int bankA = await banks.create(const QuestionBank(title: 'A'));
    final int bankB = await banks.create(const QuestionBank(title: 'B'));
    final int chapterB = await curriculum.createChapter(bankB, 'Ch');
    final int lectureB = await curriculum.createLecture(chapterB, 'Lec');
    final int questionA = await addQuestion(bankA, 'a1');

    expect(
      () => curriculum.assignQuestionsToLecture(<int>[questionA], lectureB),
      throwsArgumentError,
    );
  });

  test('v2 database migrates additively to v3 keeping banks and history',
      () async {
    final String legacyPath = p.join(dir.path, 'legacy.db');
    final Database legacy = await databaseFactoryFfi.openDatabase(
      legacyPath,
      options: OpenDatabaseOptions(
        version: 2,
        onCreate: (Database db, int version) async {
          await db.execute('''
            CREATE TABLE banks (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              title TEXT NOT NULL,
              description TEXT NOT NULL DEFAULT '',
              language TEXT NOT NULL DEFAULT 'en',
              created_at INTEGER NOT NULL,
              updated_at INTEGER NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE questions (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              bank_id INTEGER NOT NULL REFERENCES banks(id) ON DELETE CASCADE,
              external_id TEXT NOT NULL,
              text TEXT NOT NULL,
              correct_index INTEGER NOT NULL DEFAULT 0,
              explanation TEXT NOT NULL DEFAULT '',
              topic TEXT NOT NULL DEFAULT '',
              difficulty TEXT NOT NULL DEFAULT 'unspecified',
              created_at INTEGER NOT NULL,
              updated_at INTEGER NOT NULL,
              UNIQUE(bank_id, external_id)
            )
          ''');
          await db.execute('''
            CREATE TABLE options (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              question_id INTEGER NOT NULL REFERENCES questions(id) ON DELETE CASCADE,
              position INTEGER NOT NULL,
              text TEXT NOT NULL,
              UNIQUE(question_id, position)
            )
          ''');
          await db.execute('''
            CREATE TABLE question_stats (
              question_id INTEGER PRIMARY KEY REFERENCES questions(id) ON DELETE CASCADE,
              total_attempts INTEGER NOT NULL DEFAULT 0,
              correct_attempts INTEGER NOT NULL DEFAULT 0,
              incorrect_attempts INTEGER NOT NULL DEFAULT 0,
              consecutive_correct INTEGER NOT NULL DEFAULT 0,
              consecutive_incorrect INTEGER NOT NULL DEFAULT 0,
              is_mastered INTEGER NOT NULL DEFAULT 0,
              last_attempted_at INTEGER,
              last_selected_index INTEGER,
              first_attempted_at INTEGER
            )
          ''');
          await db.execute('''
            CREATE TABLE attempts (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              question_id INTEGER NOT NULL REFERENCES questions(id) ON DELETE CASCADE,
              selected_index INTEGER NOT NULL,
              is_correct INTEGER NOT NULL,
              attempted_at INTEGER NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE study_groups (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              bank_id INTEGER NOT NULL REFERENCES banks(id) ON DELETE CASCADE,
              name TEXT NOT NULL,
              description TEXT NOT NULL DEFAULT '',
              color INTEGER,
              icon TEXT,
              position INTEGER NOT NULL DEFAULT 0,
              session_count INTEGER NOT NULL DEFAULT 0,
              last_studied_at INTEGER,
              created_at INTEGER NOT NULL,
              updated_at INTEGER NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE group_questions (
              group_id INTEGER NOT NULL REFERENCES study_groups(id) ON DELETE CASCADE,
              question_id INTEGER NOT NULL REFERENCES questions(id) ON DELETE CASCADE,
              position INTEGER NOT NULL DEFAULT 0,
              PRIMARY KEY (group_id, question_id)
            )
          ''');
          await db.execute(
            'CREATE INDEX idx_questions_bank ON questions(bank_id)',
          );
          await db.execute(
            'CREATE INDEX idx_options_question ON options(question_id)',
          );
          await db.execute(
            'CREATE INDEX idx_attempts_question ON attempts(question_id)',
          );
          await db.execute(
            'CREATE INDEX idx_attempts_time ON attempts(attempted_at)',
          );
          await db.execute(
            'CREATE INDEX idx_study_groups_bank ON study_groups(bank_id)',
          );
          await db.execute(
            'CREATE INDEX idx_group_questions_question '
            'ON group_questions(question_id)',
          );
          final int stamp = DateTime(2026, 1, 1).millisecondsSinceEpoch;
          final int bankId = await db.insert('banks', <String, Object?>{
            'title': 'Legacy subject',
            'created_at': stamp,
            'updated_at': stamp,
          });
          final int questionId = await db.insert('questions', <String, Object?>{
            'bank_id': bankId,
            'external_id': 'legacy-1',
            'text': 'Legacy question',
            'correct_index': 0,
            'explanation': 'Legacy explanation',
            'created_at': stamp,
            'updated_at': stamp,
          });
          await db.insert('options', <String, Object?>{
            'question_id': questionId,
            'position': 0,
            'text': 'Yes',
          });
          await db.insert('options', <String, Object?>{
            'question_id': questionId,
            'position': 1,
            'text': 'No',
          });
          await db.insert('question_stats', <String, Object?>{
            'question_id': questionId,
            'total_attempts': 2,
            'correct_attempts': 2,
            'consecutive_correct': 2,
            'is_mastered': 1,
            'last_selected_index': 0,
            'last_attempted_at': stamp,
            'first_attempted_at': stamp,
          });
          await db.insert('attempts', <String, Object?>{
            'question_id': questionId,
            'selected_index': 0,
            'is_correct': 1,
            'attempted_at': stamp,
          });
        },
      ),
    );
    await legacy.close();

    final AppDatabase migrated = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: legacyPath,
    );
    try {
      final Database db = migrated.db;
      expect(AppConstants.databaseVersion, 9);
      final List<Map<String, Object?>> versionRows =
          await db.rawQuery('PRAGMA user_version');
      expect(versionRows.first.values.first, 9);

      final BankRepository migratedBanks = BankRepository(migrated);
      final QuestionRepository migratedQuestions = QuestionRepository(migrated);
      final LearningRepository migratedLearning = LearningRepository(migrated);
      final CurriculumRepository migratedCurriculum = CurriculumRepository(
        migrated,
        migratedQuestions,
        migratedLearning,
      );

      final List<Question> all = await migratedQuestions.getByBank(1);
      expect(all.length, 1);
      expect(all.single.text, 'Legacy question');
      expect(all.single.lectureId, isNull);
      final stats = await migratedLearning.statsForQuestion(all.single.id!);
      expect(stats!.isMastered, isTrue);
      expect(stats.correctAttempts, 2);
      expect(
        (await migratedLearning.attemptsForQuestion(all.single.id!)).length,
        1,
      );

      final int chapterId =
          await migratedCurriculum.createChapter(1, 'Added chapter');
      final int lectureId =
          await migratedCurriculum.createLecture(chapterId, 'Added lecture');
      await migratedCurriculum.assignQuestionsToLecture(
        <int>[all.single.id!],
        lectureId,
      );
      final SubjectCurriculum tree =
          await migratedCurriculum.curriculumForBank(1);
      expect(tree.chapterCount, 1);
      expect(tree.lectureCount, 1);
      expect(tree.chapters.single.lectures.single.questionIds,
          <int>[all.single.id!]);
      expect((await migratedBanks.getById(1))!.title, 'Legacy subject');
    } finally {
      await migrated.close();
    }
  });
}
