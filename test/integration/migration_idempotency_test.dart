import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/core/constants/app_constants.dart';
import 'package:khiarati/data/database/app_database.dart';
import 'package:khiarati/data/repositories/bank_repository.dart';
import 'package:khiarati/data/repositories/learning_repository.dart';
import 'package:khiarati/data/repositories/question_repository.dart';
import 'package:khiarati/domain/entities/material.dart';
import 'package:khiarati/domain/entities/question.dart';
import 'package:khiarati/domain/entities/question_bank.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('khiarati_migration');
  });

  tearDown(() async {
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  Future<void> lowerUserVersion(String path, int version) async {
    final Database raw = await databaseFactoryFfi.openDatabase(path);
    try {
      await raw.execute('PRAGMA user_version = $version');
    } finally {
      await raw.close();
    }
  }

  test(
      'complete v9 schema with user_version lowered to 2 repairs null-material '
      'banks only and preserves materials, sources and history', () async {
    final String path = p.join(dir.path, 'downgraded_v9.db');
    AppDatabase database = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: path,
    );
    final BankRepository banks = BankRepository(database);
    final QuestionRepository questions = QuestionRepository(database);
    final LearningRepository learning = LearningRepository(database);

    final int material1 = await banks.createMaterial(
      const StudyMaterial(title: 'Existing material'),
    );
    final int bank1 = await banks.create(
      QuestionBank(title: 'Existing bank', materialId: material1),
    );
    final int source1 = await banks.addSource(
      SubjectSource(
        materialId: material1,
        title: 'Existing source',
        text: 'Already migrated source',
      ),
    );
    final int q1 = await questions.insert(
      Question(
        bankId: bank1,
        externalId: 'q1',
        text: 'Existing question?',
        options: const <QuestionOption>[
          QuestionOption(position: 0, text: 'A'),
          QuestionOption(position: 1, text: 'B'),
        ],
        correctAnswerIndex: 0,
      ),
    );
    for (int i = 0; i < 2; i++) {
      await learning.recordAnswer(
        questionId: q1,
        selectedIndex: 0,
        correct: true,
        now: DateTime(2026, 1, 1, 10, i),
        masteryThreshold: 2,
      );
    }

    // Legacy columns on a complete v9 material must not be replayed: this
    // material has no source row (for example, the user deleted it), so the
    // compatibility repair must never recreate a source for it.
    final int material2 = await banks.createMaterial(
      const StudyMaterial(title: 'Legacy source material'),
    );
    await database.db.update(
      'materials',
      <String, Object?>{
        'source_kind': 'text',
        'source_text': 'Legacy source text',
      },
      where: 'id = ?',
      whereArgs: <Object?>[material2],
    );
    // Existing v9 material with both legacy columns and an existing source:
    // replaying must not add a second copy.
    await database.db.update(
      'materials',
      <String, Object?>{
        'source_kind': 'text',
        'source_text': 'Already migrated source',
      },
      where: 'id = ?',
      whereArgs: <Object?>[material1],
    );

    // Simulate a bank created by v1.0.1 on this v9 schema: material_id is
    // NULL and the question history must survive.
    final int v101Bank = await database.db.insert('banks', <String, Object?>{
      'material_id': null,
      'title': 'Bank created under 1.0.1',
      'description': 'Legacy v1.0.1 bank',
      'language': 'en',
      'created_at': 1000,
      'updated_at': 1000,
    });
    final int v101Question = await database.db.insert(
      'questions',
      <String, Object?>{
        'bank_id': v101Bank,
        'external_id': 'v101-q',
        'text': 'Question created under 1.0.1',
        'correct_index': 1,
        'explanation': 'Legacy explanation',
        'topic': '',
        'difficulty': 'unspecified',
        'created_at': 1000,
        'updated_at': 1000,
      },
    );
    await database.db.insert('options', <String, Object?>{
      'question_id': v101Question,
      'position': 0,
      'text': 'A',
    });
    await database.db.insert('options', <String, Object?>{
      'question_id': v101Question,
      'position': 1,
      'text': 'B',
    });
    await learning.recordAnswer(
      questionId: v101Question,
      selectedIndex: 1,
      correct: true,
      now: DateTime(2026, 1, 2),
      masteryThreshold: 2,
    );
    await database.close();

    expect(await _rawScalar(path, 'SELECT COUNT(*) FROM materials'), 2);
    expect(await _rawScalar(path, 'SELECT COUNT(*) FROM sources'), 1);

    await lowerUserVersion(path, 2);
    database = await AppDatabase.open(factory: databaseFactoryFfi, path: path);
    final LearningRepository migratedLearning = LearningRepository(database);
    expect(AppConstants.databaseVersion, 9);

    final List<Map<String, Object?>> materialRows = await database.db.query(
      'materials',
      orderBy: 'id ASC',
    );
    expect(materialRows, hasLength(3));
    expect(materialRows[0]['id'], material1);
    expect(materialRows[1]['id'], material2);

    final List<Map<String, Object?>> bankRows = await database.db.query(
      'banks',
      orderBy: 'id ASC',
    );
    expect(bankRows, hasLength(2));
    expect(bankRows[0]['material_id'], material1);
    final int backfilledMaterial = bankRows[1]['material_id']! as int;
    expect(backfilledMaterial, isNot(material1));
    expect(backfilledMaterial, isNot(material2));
    final Map<String, Object?> backfilledRow = materialRows.firstWhere(
      (Map<String, Object?> row) => row['id'] == backfilledMaterial,
    );
    expect(backfilledRow['title'], 'Bank created under 1.0.1');

    final List<Map<String, Object?>> sourceRows = await database.db.query(
      'sources',
      orderBy: 'id ASC',
    );
    expect(sourceRows, hasLength(1));
    expect(sourceRows.single['id'], source1);
    expect(sourceRows.single['material_id'], material1);
    expect(
      await _dbScalar(
        database.db,
        'SELECT COUNT(*) FROM sources WHERE material_id = ?',
        <Object?>[material2],
      ),
      0,
    );
    expect(
      await database.db.rawQuery('PRAGMA foreign_key_check'),
      isEmpty,
    );

    final stats1 = await migratedLearning.statsForQuestion(q1);
    expect(stats1!.totalAttempts, 2);
    expect(stats1.isMastered, isTrue);
    final stats2 = await migratedLearning.statsForQuestion(v101Question);
    expect(stats2!.totalAttempts, 1);
    expect(stats2.correctAttempts, 1);
    expect(await migratedLearning.attemptsForQuestion(q1), hasLength(2));
    expect(
      await migratedLearning.attemptsForQuestion(v101Question),
      hasLength(1),
    );
    expect(
      await _dbScalar(database.db, 'PRAGMA user_version'),
      AppConstants.databaseVersion,
    );

    // Replaying the downgrade + migration a second time must be a no-op for
    // materials, sources and material_id assignments.
    await database.close();
    await lowerUserVersion(path, 2);
    database = await AppDatabase.open(factory: databaseFactoryFfi, path: path);
    expect(await _dbScalar(database.db, 'SELECT COUNT(*) FROM materials'), 3);
    expect(await _dbScalar(database.db, 'SELECT COUNT(*) FROM sources'), 1);
    final List<Map<String, Object?>> banksAgain = await database.db.query(
      'banks',
      orderBy: 'id ASC',
    );
    expect(banksAgain[0]['material_id'], material1);
    expect(banksAgain[1]['material_id'], backfilledMaterial);
    expect(
      await _dbScalar(
        database.db,
        'SELECT COUNT(*) FROM sources WHERE material_id = ?',
        <Object?>[material1],
      ),
      1,
    );
    expect(
      await _dbScalar(
        database.db,
        'SELECT COUNT(*) FROM sources WHERE material_id = ?',
        <Object?>[material2],
      ),
      0,
    );
    await database.close();
  });

  test(
      'a genuine schema v2 database upgrades to v9, gives every bank a '
      'material and keeps all learning history', () async {
    final String path = p.join(dir.path, 'legacy_v2.db');
    final Database raw = await databaseFactoryFfi.openDatabase(path);
    await raw.execute('''
      CREATE TABLE banks (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        language TEXT NOT NULL DEFAULT 'en',
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');
    await raw.execute('''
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
    await raw.execute('''
      CREATE TABLE options (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        question_id INTEGER NOT NULL REFERENCES questions(id) ON DELETE CASCADE,
        position INTEGER NOT NULL,
        text TEXT NOT NULL,
        UNIQUE(question_id, position)
      )
    ''');
    await raw.execute('''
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
    await raw.execute('''
      CREATE TABLE attempts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        question_id INTEGER NOT NULL REFERENCES questions(id) ON DELETE CASCADE,
        selected_index INTEGER NOT NULL,
        is_correct INTEGER NOT NULL,
        attempted_at INTEGER NOT NULL
      )
    ''');
    await raw.execute('''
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
    await raw.execute('''
      CREATE TABLE group_questions (
        group_id INTEGER NOT NULL REFERENCES study_groups(id) ON DELETE CASCADE,
        question_id INTEGER NOT NULL REFERENCES questions(id) ON DELETE CASCADE,
        position INTEGER NOT NULL DEFAULT 0,
        PRIMARY KEY (group_id, question_id)
      )
    ''');
    await raw.execute('CREATE INDEX idx_questions_bank ON questions(bank_id)');
    await raw
        .execute('CREATE INDEX idx_options_question ON options(question_id)');
    await raw.execute(
      'CREATE INDEX idx_attempts_question ON attempts(question_id)',
    );
    await raw.execute(
      'CREATE INDEX idx_attempts_time ON attempts(attempted_at)',
    );
    await raw.execute(
      'CREATE INDEX idx_study_groups_bank ON study_groups(bank_id)',
    );
    await raw.execute(
      'CREATE INDEX idx_group_questions_question '
      'ON group_questions(question_id)',
    );

    final int bankA = await raw.insert('banks', <String, Object?>{
      'title': 'Bank A',
      'description': 'First',
      'language': 'en',
      'created_at': 100,
      'updated_at': 100,
    });
    final int bankB = await raw.insert('banks', <String, Object?>{
      'title': 'Bank B',
      'description': 'Second',
      'language': 'ar',
      'created_at': 200,
      'updated_at': 200,
    });
    final int questionA = await raw.insert('questions', <String, Object?>{
      'bank_id': bankA,
      'external_id': 'a1',
      'text': 'Question A',
      'correct_index': 0,
      'explanation': 'Because',
      'topic': '',
      'difficulty': 'unspecified',
      'created_at': 100,
      'updated_at': 100,
    });
    await raw.insert('questions', <String, Object?>{
      'bank_id': bankB,
      'external_id': 'b1',
      'text': 'Question B',
      'correct_index': 0,
      'explanation': '',
      'topic': '',
      'difficulty': 'unspecified',
      'created_at': 200,
      'updated_at': 200,
    });
    await raw.insert('options', <String, Object?>{
      'question_id': questionA,
      'position': 0,
      'text': 'A',
    });
    await raw.insert('options', <String, Object?>{
      'question_id': questionA,
      'position': 1,
      'text': 'B',
    });
    await raw.insert('question_stats', <String, Object?>{
      'question_id': questionA,
      'total_attempts': 1,
      'correct_attempts': 1,
      'incorrect_attempts': 0,
      'consecutive_correct': 1,
      'consecutive_incorrect': 0,
      'is_mastered': 0,
      'last_attempted_at': 100,
      'last_selected_index': 0,
      'first_attempted_at': 100,
    });
    await raw.insert('attempts', <String, Object?>{
      'question_id': questionA,
      'selected_index': 0,
      'is_correct': 1,
      'attempted_at': 100,
    });
    await raw.insert('study_groups', <String, Object?>{
      'bank_id': bankA,
      'name': 'Group A',
      'created_at': 100,
      'updated_at': 100,
    });
    await raw.execute('PRAGMA user_version = 2');
    await raw.close();

    AppDatabase database = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: path,
    );
    final BankRepository banks = BankRepository(database);
    final LearningRepository learning = LearningRepository(database);

    final List<Map<String, Object?>> bankRows = await database.db.query(
      'banks',
      orderBy: 'id ASC',
    );
    expect(bankRows, hasLength(2));
    expect(bankRows[0]['material_id'], isNotNull);
    expect(bankRows[1]['material_id'], isNotNull);
    expect(bankRows[0]['material_id'], isNot(bankRows[1]['material_id']));

    final List<Map<String, Object?>> materials = await database.db.query(
      'materials',
      orderBy: 'id ASC',
    );
    expect(materials, hasLength(2));
    expect(
      materials.map((Map<String, Object?> m) => m['title']).toSet(),
      <String>{'Bank A', 'Bank B'},
    );
    expect(await _dbScalar(database.db, 'SELECT COUNT(*) FROM sources'), 0);

    expect(
      (await banks.getById(bankA))!.materialId,
      bankRows[0]['material_id'],
    );
    expect(
      (await banks.getById(bankB))!.materialId,
      bankRows[1]['material_id'],
    );
    final List<Question> questionsA =
        await QuestionRepository(database).getByBank(bankA);
    expect(questionsA, hasLength(1));
    expect(questionsA.single.id, questionA);
    final stats = await learning.statsForQuestion(questionA);
    expect(stats!.totalAttempts, 1);
    expect(stats.correctAttempts, 1);
    expect(await learning.attemptsForQuestion(questionA), hasLength(1));
    expect(
      await _dbScalar(database.db, 'PRAGMA user_version'),
      AppConstants.databaseVersion,
    );

    // Replaying again keeps one material per bank and the same material ids.
    await database.close();
    await lowerUserVersion(path, 2);
    database = await AppDatabase.open(factory: databaseFactoryFfi, path: path);
    expect(await _dbScalar(database.db, 'SELECT COUNT(*) FROM materials'), 2);
    final List<Map<String, Object?>> bankRowsAgain = await database.db.query(
      'banks',
      orderBy: 'id ASC',
    );
    expect(bankRowsAgain[0]['material_id'], bankRows[0]['material_id']);
    expect(bankRowsAgain[1]['material_id'], bankRows[1]['material_id']);
    await database.close();
  });
}

Future<int> _dbScalar(
  Database db,
  String sql, [
  List<Object?>? args,
]) async {
  final List<Map<String, Object?>> rows = await db.rawQuery(sql, args);
  return rows.first.values.first as int;
}

Future<int> _rawScalar(String path, String sql, [List<Object?>? args]) async {
  final Database raw = await databaseFactoryFfi.openDatabase(path);
  try {
    final List<Map<String, Object?>> rows = await raw.rawQuery(sql, args);
    return rows.first.values.first as int;
  } finally {
    await raw.close();
  }
}
