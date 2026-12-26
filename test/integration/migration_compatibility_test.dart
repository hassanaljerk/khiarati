import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/data/database/app_database.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('khiarati_migration_policy');
  });

  tearDown(() async {
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  for (int version = 1; version <= 8; version++) {
    test('genuine historical schema v$version upgrades to exact v9 schema',
        () async {
      final String path = p.join(dir.path, 'legacy_v$version.db');
      final Database raw = await databaseFactoryFfi.openDatabase(path);
      await _createLegacySchemaAtVersion(raw, version);
      await _seedLegacyFixture(raw, version);
      await raw.execute('PRAGMA user_version = $version');
      await raw.close();

      final AppDatabase migrated = await AppDatabase.open(
        factory: databaseFactoryFfi,
        path: path,
      );
      try {
        final Database db = migrated.db;
        final Map<String, Object?> expectedSchema =
            await _freshV9Schema(dir, 'fresh_v$version.db');
        expect(await _schemaSnapshot(db), equals(expectedSchema));
        expect(await _dbScalar(db, 'PRAGMA user_version'), 9);
        expect(await _foreignKeyErrors(db), isEmpty);
        expect(await _integrityOk(db), isTrue);

        final List<Map<String, Object?>> banks =
            await db.query('banks', orderBy: 'id ASC');
        expect(banks, hasLength(2));
        expect(banks[0]['title'], 'Legacy Subject One');
        expect(banks[0]['description'], 'First subject');
        expect(banks[0]['language'], 'en');
        expect(banks[0]['created_at'], 1000);
        expect(banks[0]['updated_at'], 1001);
        expect(banks[1]['title'], 'Legacy Subject Two');
        expect(banks[1]['description'], 'Second subject');
        expect(banks[1]['language'], 'ar');
        expect(banks[0]['material_id'], isNotNull);
        expect(banks[1]['material_id'], isNotNull);
        expect(banks[0]['material_id'], isNot(banks[1]['material_id']));
        expect(
          banks[1]['question_type'],
          version >= 7 ? 'trueFalse' : 'multipleChoice',
        );
        expect(
          banks[1]['resource_kind'],
          version >= 8 ? 'flashcards' : 'questions',
        );
        expect(banks[1]['target_count'], 0);

        final List<Map<String, Object?>> materials =
            await db.query('materials', orderBy: 'id ASC');
        expect(materials, hasLength(2));
        expect(
          materials[0]['id'],
          version >= 7 ? 1 : banks[0]['material_id'],
        );
        expect(
          materials[1]['id'],
          version >= 7 ? 2 : banks[1]['material_id'],
        );
        if (version >= 7) {
          expect(materials[0]['title'], 'Legacy Material One');
          expect(materials[0]['description'], 'First material');
          expect(materials[0]['created_at'], 500);
          expect(materials[0]['updated_at'], 501);
          expect(materials[1]['title'], 'Legacy Material Two');
          expect(materials[1]['description'], 'Second material');
          expect(materials[1]['created_at'], 600);
          expect(materials[1]['updated_at'], 601);
        } else {
          expect(materials[0]['title'], 'Legacy Subject One');
          expect(materials[0]['description'], 'First subject');
          expect(materials[0]['created_at'], 1000);
          expect(materials[0]['updated_at'], 1001);
          expect(materials[1]['title'], 'Legacy Subject Two');
          expect(materials[1]['description'], 'Second subject');
          expect(materials[1]['created_at'], 2000);
          expect(materials[1]['updated_at'], 2001);
        }
        expect(materials[0]['icon'], '');
        expect(materials[1]['icon'], '');

        final List<Map<String, Object?>> sources =
            await db.query('sources', orderBy: 'id ASC');
        if (version == 8) {
          expect(sources, hasLength(2));
          expect(sources[0]['material_id'], 1);
          expect(sources[0]['kind'], 'text');
          expect(sources[0]['title'], 'Text source');
          expect(sources[0]['text'], 'Legacy text source');
          expect(sources[0]['file_name'], '');
          expect(sources[0]['file_path'], '');
          expect(sources[0]['created_at'], 500);
          expect(sources[0]['updated_at'], 501);
          expect(sources[1]['material_id'], 2);
          expect(sources[1]['kind'], 'pdf');
          expect(sources[1]['title'], 'legacy.pdf');
          expect(sources[1]['text'], '');
          expect(sources[1]['file_name'], 'legacy.pdf');
          expect(sources[1]['file_path'], '/files/legacy.pdf');
          expect(sources[1]['created_at'], 600);
          expect(sources[1]['updated_at'], 601);
        } else {
          expect(sources, isEmpty);
        }

        final List<QuestionRow> questions = await _questionsByExternalId(db);
        expect(questions, hasLength(2));
        final QuestionRow q1 = questions.firstWhere(
          (QuestionRow q) => q.externalId == 'legacy-q1',
        );
        final QuestionRow q2 = questions.firstWhere(
          (QuestionRow q) => q.externalId == 'legacy-q2',
        );
        expect(q1.text, 'Legacy question one');
        expect(q1.correctIndex, 1);
        expect(q1.explanation, 'Legacy explanation one');
        expect(q1.topic, 'topic-a');
        expect(q1.difficulty, 'medium');
        expect(q1.createdAt, 1100);
        expect(q1.updatedAt, 1101);
        expect(q1.lectureId, version >= 3 ? isNotNull : isNull);
        expect(q1.questionType, 'mcq');
        expect(q1.isDeleted, 0);
        expect(q1.answerText, version >= 7 ? 'Answer one' : '');
        expect(
          q1.acceptedAnswers,
          version >= 7 ? '["Answer one","Alternative"]' : '[]',
        );
        expect(q1.learningObjective, version >= 7 ? 'Objective one' : '');
        expect(q1.sourceLanguage, version >= 7 ? 'ar' : '');
        expect(q1.targetLanguage, version >= 7 ? 'en' : '');
        expect(q1.dedupeKey, version >= 7 ? 'legacy-dedupe-q1' : '');
        expect(q2.questionType, version >= 6 ? 'trueFalse' : 'mcq');
        expect(q2.isDeleted, version >= 6 ? 1 : 0);
        expect(q2.text, 'Legacy question two');
        expect(q2.correctIndex, 0);
        expect(q2.createdAt, 1200);
        expect(q2.updatedAt, 1201);
        expect(q2.lectureId, isNull);

        expect(await _dbScalar(db, 'SELECT COUNT(*) FROM options'), 4);
        expect(
          await _dbScalar(db, 'SELECT COUNT(*) FROM question_stats'),
          2,
        );
        final List<Map<String, Object?>> stats = await db.query(
          'question_stats',
          where: 'question_id = ?',
          whereArgs: <Object?>[q1.id],
        );
        expect(stats, hasLength(1));
        expect(stats.single['total_attempts'], 2);
        expect(stats.single['correct_attempts'], 1);
        expect(stats.single['incorrect_attempts'], 1);
        expect(stats.single['consecutive_correct'], 1);
        expect(stats.single['consecutive_incorrect'], 0);
        expect(stats.single['is_mastered'], 0);
        expect(stats.single['last_attempted_at'], 1301);
        expect(stats.single['last_selected_index'], 1);
        expect(stats.single['first_attempted_at'], 1250);

        final List<Map<String, Object?>> q1Attempts = await db.query(
          'attempts',
          where: 'question_id = ?',
          whereArgs: <Object?>[q1.id],
          orderBy: 'attempted_at ASC',
        );
        expect(q1Attempts, hasLength(2));
        expect(q1Attempts[0]['selected_index'], 1);
        expect(q1Attempts[0]['is_correct'], 1);
        expect(q1Attempts[0]['attempted_at'], 1250);
        expect(q1Attempts[1]['selected_index'], 0);
        expect(q1Attempts[1]['is_correct'], 0);
        expect(q1Attempts[1]['attempted_at'], 1301);
        expect(await _dbScalar(db, 'SELECT COUNT(*) FROM attempts'), 3);

        if (version >= 2) {
          final List<Map<String, Object?>> groupRows =
              await db.query('study_groups');
          expect(groupRows, hasLength(1));
          expect(groupRows.single['name'], 'Legacy Group');
          expect(groupRows.single['description'], 'Group desc');
          expect(groupRows.single['color'], 0xFF00FF);
          expect(groupRows.single['icon'], 'folder');
          expect(groupRows.single['position'], 2);
          expect(groupRows.single['session_count'], 3);
          expect(groupRows.single['last_studied_at'], 1500);
          expect(
            await _dbScalar(db, 'SELECT COUNT(*) FROM group_questions'),
            2,
          );
        } else {
          expect(await _dbScalar(db, 'SELECT COUNT(*) FROM study_groups'), 0);
          expect(
            await _dbScalar(db, 'SELECT COUNT(*) FROM group_questions'),
            0,
          );
        }

        if (version >= 3) {
          final List<Map<String, Object?>> chapters =
              await db.query('chapters');
          final List<Map<String, Object?>> lectures =
              await db.query('lectures');
          expect(chapters, hasLength(1));
          expect(chapters.single['title'], 'Legacy Chapter');
          expect(chapters.single['description'], 'Chapter desc');
          expect(chapters.single['position'], 1);
          expect(lectures, hasLength(1));
          expect(lectures.single['title'], 'Legacy Lecture');
          expect(lectures.single['description'], 'Lecture desc');
          expect(lectures.single['position'], 2);
          expect(q1.lectureId, lectures.single['id']);
        } else {
          expect(await _dbScalar(db, 'SELECT COUNT(*) FROM chapters'), 0);
          expect(await _dbScalar(db, 'SELECT COUNT(*) FROM lectures'), 0);
          expect(q1.lectureId, isNull);
        }

        if (version >= 4) {
          final List<Map<String, Object?>> notes = await db.query('notes');
          expect(notes, hasLength(1));
          expect(notes.single['title'], 'Legacy note');
          expect(notes.single['body'], 'Note body');
          expect(notes.single['lecture_id'], isNotNull);
          expect(notes.single['created_at'], 1800);
          expect(notes.single['updated_at'], 1801);
          expect(notes.single['chapter_id'], version >= 6 ? 1 : isNull);
          expect(notes.single['question_id'], version >= 6 ? q1.id : isNull);
          final List<Map<String, Object?>> bookmarks =
              await db.query('bookmarks');
          expect(bookmarks, hasLength(1));
          expect(bookmarks.single['question_id'], q1.id);
          expect(bookmarks.single['created_at'], 1802);
        } else {
          expect(await _dbScalar(db, 'SELECT COUNT(*) FROM notes'), 0);
          expect(await _dbScalar(db, 'SELECT COUNT(*) FROM bookmarks'), 0);
        }

        if (version >= 5) {
          final List<Map<String, Object?>> terms = await db.query('terms');
          expect(terms, hasLength(1));
          expect(terms.single['term_ar'], 'مصطلح');
          expect(terms.single['term_en'], 'Term');
          expect(terms.single['note'], 'Term note');
          expect(terms.single['lecture_id'], isNotNull);
          expect(terms.single['created_at'], 1900);
          expect(terms.single['updated_at'], 1901);
        } else {
          expect(await _dbScalar(db, 'SELECT COUNT(*) FROM terms'), 0);
        }

        if (version >= 6) {
          final List<Map<String, Object?>> cards = await db.query('flashcards');
          expect(cards, hasLength(1));
          expect(cards.single['front'], 'Front');
          expect(cards.single['back'], 'Back');
          expect(cards.single['explanation'], 'Card explanation');
          final List<Map<String, Object?>> reviews =
              await db.query('flashcard_reviews');
          expect(reviews, hasLength(1));
          expect(reviews.single['flashcard_id'], cards.single['id']);
          expect(reviews.single['known_count'], 2);
          expect(reviews.single['unknown_count'], 1);
          expect(reviews.single['consecutive_known'], 1);
          expect(reviews.single['is_mastered'], 0);
          expect(reviews.single['last_reviewed_at'], 2100);
          final List<Map<String, Object?>> exams = await db.query('exams');
          expect(exams, hasLength(1));
          expect(exams.single['bank_title'], 'Legacy Subject One');
          expect(exams.single['total_questions'], 1);
          expect(exams.single['correct_count'], 1);
          expect(exams.single['duration_seconds'], 120);
          expect(exams.single['started_at'], 2200);
          expect(exams.single['finished_at'], 2320);
          final List<Map<String, Object?>> examQuestions =
              await db.query('exam_questions');
          expect(examQuestions, hasLength(1));
          expect(examQuestions.single['exam_id'], exams.single['id']);
          expect(examQuestions.single['question_id'], q1.id);
          expect(examQuestions.single['question_text'], 'Legacy question one');
          expect(examQuestions.single['selected_index'], 1);
          expect(examQuestions.single['correct_index'], 1);
          expect(examQuestions.single['is_correct'], 1);
        } else {
          expect(await _dbScalar(db, 'SELECT COUNT(*) FROM flashcards'), 0);
          expect(
            await _dbScalar(db, 'SELECT COUNT(*) FROM flashcard_reviews'),
            0,
          );
          expect(await _dbScalar(db, 'SELECT COUNT(*) FROM exams'), 0);
          expect(
            await _dbScalar(db, 'SELECT COUNT(*) FROM exam_questions'),
            0,
          );
        }

        if (version >= 7) {
          final List<Map<String, Object?>> ops = await db.query(
            'ai_generation_operations',
          );
          expect(ops, hasLength(1));
          expect(ops.single['id'], 'legacy-ai-op');
          expect(ops.single['material_id'], 1);
          expect(ops.single['bank_id'], 1);
          expect(ops.single['bank_title'], 'Legacy Subject One');
          expect(ops.single['requested_count'], 5);
          expect(ops.single['generated_count'], 2);
          expect(ops.single['completed_batches'], 1);
          expect(ops.single['rejected_duplicates'], 1);
          expect(ops.single['stage'], 'done');
          expect(ops.single['model'], 'gemini-3.8-flash');
          expect(ops.single['source_text'], 'AI source');
          expect(
            ops.single['source_remote_uri'],
            version >= 8 ? 'files/remote-uri' : '',
          );
          expect(
            ops.single['resource_kind'],
            version >= 8 ? 'flashcards' : 'questions',
          );
          expect(ops.single['created_at'], 2400);
          expect(ops.single['started_at'], 2401);
          expect(ops.single['finished_at'], 2500);
        } else {
          expect(
            await _dbScalar(
              db,
              'SELECT COUNT(*) FROM ai_generation_operations',
            ),
            0,
          );
        }
      } finally {
        await migrated.close();
      }
    });
  }

  test('opening an unchanged v9 database does not migrate or mutate data',
      () async {
    final String path = p.join(dir.path, 'unchanged_v9.db');
    AppDatabase db = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: path,
    );
    await _seedLegacyFixture(db.db, 8);
    await _addExistingSources(db.db);
    final Map<String, Object?> schemaBefore = await _schemaSnapshot(db.db);
    final Map<String, List<String>> dataBefore = await _dataSnapshot(db.db);
    await db.close();

    db = await AppDatabase.open(factory: databaseFactoryFfi, path: path);
    try {
      expect(await _dbScalar(db.db, 'PRAGMA user_version'), 9);
      expect(await _schemaSnapshot(db.db), equals(schemaBefore));
      expect(await _dataSnapshot(db.db), equals(dataBefore));
    } finally {
      await db.close();
    }
  });

  test(
      'lowered complete v9 repairs only null-material banks and preserves all '
      'tables, IDs, relationships, history and AI records', () async {
    final String path = p.join(dir.path, 'repair_full.db');
    AppDatabase db = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: path,
    );
    await _seedLegacyFixture(db.db, 8);
    await _addExistingSources(db.db);
    final int nullBank = await db.db.insert('banks', <String, Object?>{
      'material_id': null,
      'title': 'v1.0.1 Bank',
      'description': 'Created by the v1.0.1 APK',
      'language': 'en',
      'question_type': 'multipleChoice',
      'resource_kind': 'questions',
      'target_count': 0,
      'created_at': 3000,
      'updated_at': 3001,
    });
    final int nullQuestion = await db.db.insert('questions', <String, Object?>{
      'bank_id': nullBank,
      'external_id': 'v101-q',
      'text': 'Question created under v1.0.1',
      'correct_index': 1,
      'explanation': 'v1.0.1 explanation',
      'answer_text': '',
      'accepted_answers': '[]',
      'learning_objective': '',
      'source_language': '',
      'target_language': '',
      'dedupe_key': '',
      'topic': '',
      'difficulty': 'unspecified',
      'lecture_id': null,
      'question_type': 'mcq',
      'is_deleted': 0,
      'created_at': 3000,
      'updated_at': 3001,
    });
    await db.db.insert('options', <String, Object?>{
      'question_id': nullQuestion,
      'position': 0,
      'text': 'A',
    });
    await db.db.insert('options', <String, Object?>{
      'question_id': nullQuestion,
      'position': 1,
      'text': 'B',
    });
    await db.db.insert('question_stats', <String, Object?>{
      'question_id': nullQuestion,
      'total_attempts': 1,
      'correct_attempts': 1,
      'incorrect_attempts': 0,
      'consecutive_correct': 1,
      'consecutive_incorrect': 0,
      'is_mastered': 0,
      'last_attempted_at': 3100,
      'last_selected_index': 1,
      'first_attempted_at': 3100,
    });
    await db.db.insert('attempts', <String, Object?>{
      'question_id': nullQuestion,
      'selected_index': 1,
      'is_correct': 1,
      'attempted_at': 3100,
    });
    final int nullGroup = await db.db.insert('study_groups', <String, Object?>{
      'bank_id': nullBank,
      'name': 'v1.0.1 Group',
      'description': '',
      'position': 0,
      'session_count': 1,
      'created_at': 3000,
      'updated_at': 3000,
    });
    await db.db.insert('group_questions', <String, Object?>{
      'group_id': nullGroup,
      'question_id': nullQuestion,
      'position': 0,
    });
    final Map<String, Object?> schemaBefore = await _schemaSnapshot(db.db);
    final Map<String, List<String>> dataBefore = await _dataSnapshot(db.db);
    final List<Map<String, Object?>> banksBefore = await db.db.query(
      'banks',
      orderBy: 'id ASC',
    );
    final List<Map<String, Object?>> materialsBefore = await db.db.query(
      'materials',
      orderBy: 'id ASC',
    );
    await db.close();

    await _lowerUserVersion(path, 2);
    db = await AppDatabase.open(factory: databaseFactoryFfi, path: path);
    late final Map<String, List<String>> dataAfter;
    late final int newMaterialId;
    try {
      expect(await _dbScalar(db.db, 'PRAGMA user_version'), 9);
      expect(await _schemaSnapshot(db.db), equals(schemaBefore));
      expect(await _foreignKeyErrors(db.db), isEmpty);
      expect(await _integrityOk(db.db), isTrue);

      dataAfter = await _dataSnapshot(db.db);
      for (final String table in _migrationTables) {
        if (table == 'banks' || table == 'materials') continue;
        expect(dataAfter[table], equals(dataBefore[table]), reason: table);
      }

      final List<Map<String, Object?>> materialsAfter = await db.db.query(
        'materials',
        orderBy: 'id ASC',
      );
      expect(materialsAfter, hasLength(materialsBefore.length + 1));
      for (final Map<String, Object?> oldMaterial in materialsBefore) {
        expect(
          materialsAfter.any((Map<String, Object?> row) =>
              row['id'] == oldMaterial['id'] &&
              _canonicalJson(row) == _canonicalJson(oldMaterial)),
          isTrue,
          reason: 'existing material ${oldMaterial['id']} preserved',
        );
      }
      final List<Map<String, Object?>> newMaterials = materialsAfter
          .where((Map<String, Object?> row) => !materialsBefore
              .any((Map<String, Object?> old) => old['id'] == row['id']))
          .toList(growable: false);
      expect(newMaterials, hasLength(1));
      final Map<String, Object?> newMaterial = newMaterials.single;
      newMaterialId = newMaterial['id']! as int;
      expect(newMaterial['title'], 'v1.0.1 Bank');
      expect(newMaterial['description'], 'Created by the v1.0.1 APK');
      expect(newMaterial['created_at'], 3000);
      expect(newMaterial['updated_at'], 3001);
      expect(newMaterial['source_kind'], '');
      expect(newMaterial['source_text'], '');
      expect(newMaterial['source_file_name'], '');
      expect(newMaterial['source_file_path'], '');
      expect(newMaterial['icon'], '');

      final List<Map<String, Object?>> banksAfter = await db.db.query(
        'banks',
        orderBy: 'id ASC',
      );
      expect(banksAfter, hasLength(banksBefore.length));
      for (int i = 0; i < banksBefore.length; i++) {
        final Map<String, Object?> before = banksBefore[i];
        final Map<String, Object?> after = banksAfter[i];
        expect(after['id'], before['id']);
        if (before['id'] == nullBank) {
          expect(before['material_id'], isNull);
          expect(after['material_id'], newMaterialId);
          final Map<String, Object?> expected = Map<String, Object?>.of(before)
            ..['material_id'] = newMaterialId;
          expect(_canonicalJson(after), _canonicalJson(expected));
        } else {
          expect(_canonicalJson(after), _canonicalJson(before));
        }
      }

      final List<Map<String, Object?>> v101Stats = await db.db.query(
        'question_stats',
        where: 'question_id = ?',
        whereArgs: <Object?>[nullQuestion],
      );
      expect(v101Stats.single['total_attempts'], 1);
      expect(v101Stats.single['correct_attempts'], 1);
      expect(v101Stats.single['last_selected_index'], 1);
      expect(await _dbScalar(db.db, 'SELECT COUNT(*) FROM sources'), 2);
    } finally {
      await db.close();
    }

    // Repeated repair and reopen must be a complete no-op.
    await _lowerUserVersion(path, 2);
    db = await AppDatabase.open(factory: databaseFactoryFfi, path: path);
    try {
      expect(await _dbScalar(db.db, 'PRAGMA user_version'), 9);
      expect(await _schemaSnapshot(db.db), equals(schemaBefore));
      expect(await _dataSnapshot(db.db), equals(dataAfter));
      final List<Map<String, Object?>> nullBanks = await db.db.query(
        'banks',
        where: 'material_id IS NULL',
      );
      expect(nullBanks, isEmpty);
      expect(
        (await db.db.query('banks',
                where: 'id = ?', whereArgs: <Object?>[nullBank]))
            .single['material_id'],
        newMaterialId,
      );
    } finally {
      await db.close();
    }

    db = await AppDatabase.open(factory: databaseFactoryFfi, path: path);
    try {
      expect(await _dataSnapshot(db.db), equals(dataAfter));
    } finally {
      await db.close();
    }
  });

  test('multiple null banks with identical titles get distinct materials',
      () async {
    final String path = p.join(dir.path, 'mixed_null_materials.db');
    AppDatabase db = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: path,
    );
    final int existingMaterial =
        await db.db.insert('materials', <String, Object?>{
      'title': 'Shared Title',
      'description': 'Existing material',
      'created_at': 100,
      'updated_at': 101,
    });
    final int existingBank = await db.db.insert('banks', <String, Object?>{
      'material_id': existingMaterial,
      'title': 'Shared Title',
      'description': 'Existing bank',
      'language': 'en',
      'created_at': 100,
      'updated_at': 101,
    });
    final int nullBank1 = await db.db.insert('banks', <String, Object?>{
      'material_id': null,
      'title': 'Shared Title',
      'description': 'Second material',
      'language': 'en',
      'created_at': 200,
      'updated_at': 201,
    });
    final int nullBank2 = await db.db.insert('banks', <String, Object?>{
      'material_id': null,
      'title': 'Shared Title',
      'description': 'Third material',
      'language': 'ar',
      'created_at': 300,
      'updated_at': 301,
    });
    await db.close();

    await _lowerUserVersion(path, 2);
    db = await AppDatabase.open(factory: databaseFactoryFfi, path: path);
    try {
      final List<Map<String, Object?>> banks = await db.db.query(
        'banks',
        orderBy: 'id ASC',
      );
      expect(banks, hasLength(3));
      expect(banks[0]['material_id'], existingMaterial);
      final int? materialId1 = banks[1]['material_id'] as int?;
      final int? materialId2 = banks[2]['material_id'] as int?;
      expect(materialId1, isNotNull);
      expect(materialId2, isNotNull);
      expect(materialId1, isNot(existingMaterial));
      expect(materialId2, isNot(existingMaterial));
      expect(materialId1, isNot(materialId2));
      expect(banks[0]['title'], 'Shared Title');
      expect(banks[1]['title'], 'Shared Title');
      expect(banks[2]['title'], 'Shared Title');

      final List<Map<String, Object?>> materials = await db.db.query(
        'materials',
        orderBy: 'id ASC',
      );
      expect(materials, hasLength(3));
      final Map<String, Object?> existing = materials.firstWhere(
        (Map<String, Object?> row) => row['id'] == existingMaterial,
      );
      expect(existing['description'], 'Existing material');
      expect(existing['created_at'], 100);
      final Map<String, Object?> second = materials.firstWhere(
        (Map<String, Object?> row) => row['id'] == materialId1,
      );
      final Map<String, Object?> third = materials.firstWhere(
        (Map<String, Object?> row) => row['id'] == materialId2,
      );
      expect(second['title'], 'Shared Title');
      expect(second['description'], 'Second material');
      expect(second['created_at'], 200);
      expect(second['updated_at'], 201);
      expect(third['title'], 'Shared Title');
      expect(third['description'], 'Third material');
      expect(third['created_at'], 300);
      expect(third['updated_at'], 301);
      expect(await _foreignKeyErrors(db.db), isEmpty);
      expect(
        await db.db.query('banks',
            where: 'id = ?', whereArgs: <Object?>[existingBank]),
        hasLength(1),
      );
      expect(
        await db.db
            .query('banks', where: 'id = ?', whereArgs: <Object?>[nullBank1]),
        hasLength(1),
      );
      expect(
        await db.db
            .query('banks', where: 'id = ?', whereArgs: <Object?>[nullBank2]),
        hasLength(1),
      );
    } finally {
      await db.close();
    }
  });

  test('repair never resurrects deleted sources from legacy material columns',
      () async {
    final String path = p.join(dir.path, 'deleted_source_guard.db');
    AppDatabase db = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: path,
    );
    final int materialId = await db.db.insert('materials', <String, Object?>{
      'title': 'Material with deleted source',
      'description': '',
      'source_kind': 'text',
      'source_text': 'Must not be resurrected',
      'source_file_name': '',
      'source_file_path': '',
      'icon': '',
      'created_at': 100,
      'updated_at': 101,
    });
    await db.db.insert('banks', <String, Object?>{
      'material_id': materialId,
      'title': 'Bank',
      'description': '',
      'language': 'en',
      'created_at': 100,
      'updated_at': 101,
    });
    await db.close();

    await _lowerUserVersion(path, 2);
    db = await AppDatabase.open(factory: databaseFactoryFfi, path: path);
    try {
      expect(await _dbScalar(db.db, 'SELECT COUNT(*) FROM sources'), 0);
      final List<Map<String, Object?>> materials =
          await db.db.query('materials');
      expect(materials, hasLength(1));
      expect(materials.single['source_text'], 'Must not be resurrected');
      expect(materials.single['source_kind'], 'text');
      expect(await _foreignKeyErrors(db.db), isEmpty);
    } finally {
      await db.close();
    }
  });

  test('repair preserves multiple existing sources per material', () async {
    final String path = p.join(dir.path, 'multi_sources.db');
    AppDatabase db = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: path,
    );
    final int materialId = await db.db.insert('materials', <String, Object?>{
      'title': 'Material with sources',
      'description': '',
      'source_kind': 'text',
      'source_text': 'Legacy text',
      'created_at': 100,
      'updated_at': 101,
    });
    await db.db.insert('banks', <String, Object?>{
      'material_id': materialId,
      'title': 'Bank',
      'description': '',
      'language': 'en',
      'created_at': 100,
      'updated_at': 101,
    });
    await db.db.insert('sources', <String, Object?>{
      'material_id': materialId,
      'kind': 'text',
      'title': 'First source',
      'text': 'First source text',
      'file_name': '',
      'file_path': '',
      'created_at': 1000,
      'updated_at': 1001,
    });
    await db.db.insert('sources', <String, Object?>{
      'material_id': materialId,
      'kind': 'pdf',
      'title': 'second.pdf',
      'text': '',
      'file_name': 'second.pdf',
      'file_path': '/files/second.pdf',
      'created_at': 2000,
      'updated_at': 2001,
    });
    final Map<String, List<String>> dataBefore = await _dataSnapshot(db.db);
    await db.close();

    await _lowerUserVersion(path, 2);
    db = await AppDatabase.open(factory: databaseFactoryFfi, path: path);
    try {
      expect(await _dataSnapshot(db.db), equals(dataBefore));
      expect(await _dbScalar(db.db, 'SELECT COUNT(*) FROM sources'), 2);
      expect(await _foreignKeyErrors(db.db), isEmpty);
    } finally {
      await db.close();
    }
  });

  test('partial v9 schema fails closed without mutation', () async {
    final String path = p.join(dir.path, 'partial_v9.db');
    AppDatabase db = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: path,
    );
    await _seedLegacyFixture(db.db, 8);
    await db.close();
    final Database raw = await databaseFactoryFfi.openDatabase(path);
    await raw.execute('DROP INDEX idx_attempts_time');
    await raw.execute('PRAGMA user_version = 2');
    await raw.close();

    await _expectOpenFailurePreservesDatabase(
      path,
      'missing explicit indexes in attempts',
      additionalFragments: const <String>['idx_attempts_time'],
    );
  });

  test('unknown schema fails closed without mutation', () async {
    final String path = p.join(dir.path, 'unknown_schema.db');
    final Database raw = await databaseFactoryFfi.openDatabase(path);
    await raw.execute(
      'CREATE TABLE mystery (id INTEGER PRIMARY KEY, value TEXT NOT NULL)',
    );
    await raw.insert('mystery', <String, Object?>{
      'id': 1,
      'value': 'keep me',
    });
    await raw.execute('PRAGMA user_version = 2');
    await raw.close();

    await _expectOpenFailurePreservesDatabase(
      path,
      'Unrecognized or partial',
    );
  });

  test('inconsistent declared version fails closed without mutation', () async {
    final String path = p.join(dir.path, 'inconsistent_version.db');
    final Database raw = await databaseFactoryFfi.openDatabase(path);
    await _createLegacySchemaAtVersion(raw, 2);
    await _seedLegacyFixture(raw, 2);
    await raw.execute('PRAGMA user_version = 8');
    await raw.close();

    await _expectOpenFailurePreservesDatabase(
      path,
      'Inconsistent Khiarati database schema',
    );
  });

  test('partial v1 schema fails closed without mutation', () async {
    final String path = p.join(dir.path, 'partial_v1.db');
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
    await raw.insert('banks', <String, Object?>{
      'title': 'Partial',
      'created_at': 0,
      'updated_at': 0,
    });
    await raw.execute('PRAGMA user_version = 1');
    await raw.close();

    await _expectOpenFailurePreservesDatabase(
      path,
      'Unrecognized or partial',
    );
  });

  // A reliable integrity_check failure cannot be induced through sqflite's
  // supported API without corrupting the database file. Transaction rollback is
  // covered by malformed-row failures and the post-write foreign-key check test.
  test('malformed repair row fails with exact diagnostic and no mutation',
      () async {
    final String path = p.join(dir.path, 'rollback_repair.db');
    AppDatabase db = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: path,
    );
    await db.close();

    // SQLite canonical INTEGER columns are dynamically typed; a malformed
    // timestamp makes the Dart repair cast fail without needing a trigger.
    final Database raw = await databaseFactoryFfi.openDatabase(path);
    await raw.execute(
      'INSERT INTO banks (material_id, title, description, language, '
      'question_type, resource_kind, target_count, created_at, updated_at) '
      'VALUES (NULL, ?, ?, ?, ?, ?, ?, ?, ?)',
      <Object?>[
        'Rollback Bank',
        'Must survive rollback',
        'en',
        'multipleChoice',
        'questions',
        0,
        'not-an-integer',
        101,
      ],
    );
    await raw.execute('PRAGMA user_version = 2');
    await raw.close();

    await _expectOpenFailurePreservesDatabase(
      path,
      'Compatibility repair failed while repairing bank 1 ("Rollback Bank")',
      additionalFragments: const <String>['String', 'int'],
    );

    final Database afterDb = await databaseFactoryFfi.openDatabase(path);
    try {
      expect(await _dbScalar(afterDb, 'PRAGMA user_version'), 2);
      final List<Map<String, Object?>> banks = await afterDb.query('banks');
      expect(banks.single['material_id'], isNull);
      expect(await _dbScalar(afterDb, 'SELECT COUNT(*) FROM materials'), 0);
      expect(
        await afterDb.rawQuery(
          "SELECT name FROM sqlite_master WHERE type = 'trigger'",
        ),
        isEmpty,
      );
    } finally {
      await afterDb.close();
    }
  });

  test('foreign-key validation failure rolls back repair', () async {
    final String path = p.join(dir.path, 'fk_rollback_repair.db');
    AppDatabase db = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: path,
    );
    await db.db.insert('banks', <String, Object?>{
      'material_id': null,
      'title': 'Need Material',
      'description': '',
      'language': 'en',
      'created_at': 100,
      'updated_at': 101,
    });
    await db.close();

    // Insert an orphan source while foreign keys are disabled on this raw
    // connection, then lower user_version.
    final Database raw = await databaseFactoryFfi.openDatabase(path);
    await raw.execute('PRAGMA foreign_keys = OFF');
    await raw.insert('sources', <String, Object?>{
      'material_id': 99999,
      'kind': 'text',
      'title': 'Orphan',
      'text': 'Orphan source',
      'file_name': '',
      'file_path': '',
      'created_at': 50,
      'updated_at': 51,
    });
    await raw.execute('PRAGMA user_version = 2');
    await raw.close();

    final Database beforeDb = await databaseFactoryFfi.openDatabase(path);
    final Map<String, Object?> schemaBefore = await _schemaSnapshot(beforeDb);
    final Map<String, List<String>> dataBefore = await _dataSnapshot(beforeDb);
    await beforeDb.close();

    Object? failure;
    try {
      final AppDatabase opened = await AppDatabase.open(
        factory: databaseFactoryFfi,
        path: path,
      );
      await opened.close();
    } catch (error) {
      failure = error;
    }
    expect(failure, isNotNull);
    expect(failure.toString(), contains('foreign-key validation'));

    final Database afterDb = await databaseFactoryFfi.openDatabase(path);
    try {
      expect(await _dbScalar(afterDb, 'PRAGMA user_version'), 2);
      expect(await _schemaSnapshot(afterDb), equals(schemaBefore));
      expect(await _dataSnapshot(afterDb), equals(dataBefore));
      final List<Map<String, Object?>> banks = await afterDb.query('banks');
      expect(banks.single['material_id'], isNull);
      expect(await _dbScalar(afterDb, 'SELECT COUNT(*) FROM materials'), 0);
      expect(await _dbScalar(afterDb, 'SELECT COUNT(*) FROM sources'), 1);
    } finally {
      await afterDb.close();
    }
  });

  test('changed NOT NULL constraint is rejected without mutation', () async {
    final String path = await _seededV9Path(dir, 'changed_not_null.db');
    await _mutateRaw(
      path,
      (Database raw) => _replaceTable(
        raw,
        'attempts',
        '''
CREATE TABLE attempts (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  question_id INTEGER NOT NULL REFERENCES questions(id) ON DELETE CASCADE,
  selected_index INTEGER,
  is_correct INTEGER NOT NULL,
  attempted_at INTEGER NOT NULL
)
''',
        <String>[
          'id',
          'question_id',
          'selected_index',
          'is_correct',
          'attempted_at',
        ],
        <String>[
          'CREATE INDEX idx_attempts_question ON attempts(question_id)',
          'CREATE INDEX idx_attempts_time ON attempts(attempted_at)',
        ],
      ),
    );
    await _expectOpenFailurePreservesDatabase(
      path,
      'selected_index INTEGER notnull=0',
      additionalFragments: const <String>['attempts'],
    );
  });

  test('changed column default is rejected without mutation', () async {
    final String path = await _seededV9Path(dir, 'changed_default.db');
    await _mutateRaw(
      path,
      (Database raw) => _replaceTable(
        raw,
        'attempts',
        '''
CREATE TABLE attempts (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  question_id INTEGER NOT NULL REFERENCES questions(id) ON DELETE CASCADE,
  selected_index INTEGER NOT NULL,
  is_correct INTEGER NOT NULL,
  attempted_at INTEGER NOT NULL DEFAULT 0
)
''',
        <String>[
          'id',
          'question_id',
          'selected_index',
          'is_correct',
          'attempted_at',
        ],
        <String>[
          'CREATE INDEX idx_attempts_question ON attempts(question_id)',
          'CREATE INDEX idx_attempts_time ON attempts(attempted_at)',
        ],
      ),
    );
    await _expectOpenFailurePreservesDatabase(
      path,
      'attempted_at INTEGER notnull=1 default=0',
      additionalFragments: const <String>['attempts'],
    );
  });

  test('changed primary-key definition is rejected without mutation', () async {
    final String path = await _seededV9Path(dir, 'changed_pk.db');
    await _mutateRaw(
      path,
      (Database raw) => _replaceTable(
        raw,
        'attempts',
        '''
CREATE TABLE attempts (
  id INTEGER,
  question_id INTEGER NOT NULL REFERENCES questions(id) ON DELETE CASCADE,
  selected_index INTEGER NOT NULL,
  is_correct INTEGER NOT NULL,
  attempted_at INTEGER NOT NULL
)
''',
        <String>[
          'id',
          'question_id',
          'selected_index',
          'is_correct',
          'attempted_at',
        ],
        <String>[
          'CREATE INDEX idx_attempts_question ON attempts(question_id)',
          'CREATE INDEX idx_attempts_time ON attempts(attempted_at)',
        ],
      ),
    );
    await _expectOpenFailurePreservesDatabase(
      path,
      'id INTEGER notnull=0 default=null pk=0 hidden=0',
      additionalFragments: const <String>[
        'attempts',
        'AUTOINCREMENT mismatch in attempts',
      ],
    );
  });

  test('missing UNIQUE constraint/autoindex is rejected without mutation',
      () async {
    final String path = await _seededV9Path(dir, 'missing_unique.db');
    await _mutateRaw(
      path,
      (Database raw) => _replaceTable(
        raw,
        'options',
        '''
CREATE TABLE options (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  question_id INTEGER NOT NULL REFERENCES questions(id) ON DELETE CASCADE,
  position INTEGER NOT NULL,
  text TEXT NOT NULL
)
''',
        <String>['id', 'question_id', 'position', 'text'],
        <String>['CREATE INDEX idx_options_question ON options(question_id)'],
      ),
    );
    await _expectOpenFailurePreservesDatabase(
      path,
      'missing autoindexes/constraints in options',
      additionalFragments: const <String>[
        'columns=[question_id/BINARY, position/BINARY]',
      ],
    );
  });

  test('changed explicit index uniqueness is rejected without mutation',
      () async {
    final String path = await _seededV9Path(dir, 'changed_index_unique.db');
    await _mutateRaw(path, (Database raw) async {
      await raw.execute('DROP INDEX idx_questions_bank');
      await raw.execute(
        'CREATE UNIQUE INDEX idx_questions_bank ON questions(bank_id)',
      );
    });
    await _expectOpenFailurePreservesDatabase(
      path,
      'unexpected explicit indexes in questions',
      additionalFragments: const <String>[
        'idx_questions_bank ON questions unique=1 partial=0',
      ],
    );
  });

  test('changed indexed columns and order are rejected without mutation',
      () async {
    final String path = await _seededV9Path(dir, 'changed_index_cols.db');
    await _mutateRaw(path, (Database raw) async {
      await raw.execute('DROP INDEX idx_questions_type_deleted');
      await raw.execute(
        'CREATE INDEX idx_questions_type_deleted '
        'ON questions(is_deleted, question_type)',
      );
    });
    await _expectOpenFailurePreservesDatabase(
      path,
      'unexpected explicit indexes in questions',
      additionalFragments: const <String>[
        'idx_questions_type_deleted ON questions unique=0 partial=0 '
            'columns=[is_deleted/BINARY, question_type/BINARY]',
      ],
    );
  });

  test('changed partial-index predicate is rejected without mutation',
      () async {
    final String path = await _seededV9Path(dir, 'changed_predicate.db');
    await _mutateRaw(path, (Database raw) async {
      await raw.execute('DROP INDEX idx_questions_dedupe');
      await raw.execute(
        'CREATE UNIQUE INDEX idx_questions_dedupe '
        "ON questions(bank_id, dedupe_key) WHERE dedupe_key <> 'x'",
      );
    });
    await _expectOpenFailurePreservesDatabase(
      path,
      'unexpected explicit indexes in questions',
      additionalFragments: const <String>[
        'idx_questions_dedupe ON questions unique=1 partial=1 '
            'columns=[bank_id/BINARY, dedupe_key/BINARY] '
            "WHERE dedupe_key <> 'x'",
      ],
    );
  });

  test('missing or altered foreign key is rejected without mutation', () async {
    final String path = await _seededV9Path(dir, 'missing_fk.db');
    await _mutateRaw(
      path,
      (Database raw) => _replaceTable(
        raw,
        'bookmarks',
        '''
CREATE TABLE bookmarks (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  question_id INTEGER NOT NULL UNIQUE,
  created_at INTEGER NOT NULL
)
''',
        <String>['id', 'question_id', 'created_at'],
        <String>[
          'CREATE INDEX idx_bookmarks_question ON bookmarks(question_id)',
        ],
      ),
    );
    await _expectOpenFailurePreservesDatabase(
      path,
      'missing foreign keys in bookmarks',
      additionalFragments: const <String>[
        'question_id->questions.id ON UPDATE NO ACTION '
            'ON DELETE CASCADE MATCH NONE',
      ],
    );
  });

  test('changed ON DELETE foreign-key action is rejected without mutation',
      () async {
    final String path = await _seededV9Path(dir, 'changed_on_delete.db');
    await _mutateRaw(
      path,
      (Database raw) => _replaceTable(
        raw,
        'bookmarks',
        '''
CREATE TABLE bookmarks (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  question_id INTEGER NOT NULL UNIQUE
    REFERENCES questions(id) ON DELETE SET NULL,
  created_at INTEGER NOT NULL
)
''',
        <String>['id', 'question_id', 'created_at'],
        <String>[
          'CREATE INDEX idx_bookmarks_question ON bookmarks(question_id)',
        ],
      ),
    );
    await _expectOpenFailurePreservesDatabase(
      path,
      'unexpected foreign keys in bookmarks',
      additionalFragments: const <String>[
        'question_id->questions.id ON UPDATE NO ACTION '
            'ON DELETE SET NULL MATCH NONE',
      ],
    );
  });

  test('changed ON UPDATE foreign-key action is rejected without mutation',
      () async {
    final String path = await _seededV9Path(dir, 'changed_on_update.db');
    await _mutateRaw(
      path,
      (Database raw) => _replaceTable(
        raw,
        'bookmarks',
        '''
CREATE TABLE bookmarks (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  question_id INTEGER NOT NULL UNIQUE
    REFERENCES questions(id) ON UPDATE CASCADE ON DELETE CASCADE,
  created_at INTEGER NOT NULL
)
''',
        <String>['id', 'question_id', 'created_at'],
        <String>[
          'CREATE INDEX idx_bookmarks_question ON bookmarks(question_id)',
        ],
      ),
    );
    await _expectOpenFailurePreservesDatabase(
      path,
      'unexpected foreign keys in bookmarks',
      additionalFragments: const <String>[
        'question_id->questions.id ON UPDATE CASCADE '
            'ON DELETE CASCADE MATCH NONE',
      ],
    );
  });

  test('changed MATCH foreign-key metadata is rejected without mutation',
      () async {
    final String path = await _seededV9Path(dir, 'changed_match.db');
    await _mutateRaw(
      path,
      (Database raw) => _replaceTable(
        raw,
        'bookmarks',
        '''
CREATE TABLE bookmarks (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  question_id INTEGER NOT NULL UNIQUE
    REFERENCES questions(id) ON DELETE CASCADE MATCH FULL,
  created_at INTEGER NOT NULL
)
''',
        <String>['id', 'question_id', 'created_at'],
        <String>[
          'CREATE INDEX idx_bookmarks_question ON bookmarks(question_id)',
        ],
      ),
    );
    await _expectOpenFailurePreservesDatabase(
      path,
      'foreign-key MATCH clauses mismatch in bookmarks',
      additionalFragments: const <String>['FULL'],
    );
  });

  test('changed composite foreign-key metadata is rejected without mutation',
      () async {
    final String path = await _seededV9Path(dir, 'changed_composite_fk.db');
    await _mutateRaw(
      path,
      (Database raw) => _replaceTable(
        raw,
        'group_questions',
        '''
CREATE TABLE group_questions (
  group_id INTEGER NOT NULL,
  question_id INTEGER NOT NULL,
  position INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (group_id, question_id),
  FOREIGN KEY (group_id, question_id)
    REFERENCES group_questions(group_id, question_id)
    ON DELETE CASCADE ON UPDATE SET NULL
)
''',
        <String>['group_id', 'question_id', 'position'],
        <String>[
          'CREATE INDEX idx_group_questions_question '
              'ON group_questions(question_id)',
        ],
      ),
    );
    await _expectOpenFailurePreservesDatabase(
      path,
      'unexpected foreign keys in group_questions',
      additionalFragments: const <String>[
        'seq=1',
        'group_id->group_questions.group_id',
        'ON UPDATE SET NULL ON DELETE CASCADE',
      ],
    );
  });

  test(
      'reversed composite foreign-key column sequence is rejected without '
      'mutation', () async {
    final String path = await _seededV9Path(dir, 'reversed_composite_fk.db');
    await _mutateRaw(
      path,
      (Database raw) => _replaceTable(
        raw,
        'group_questions',
        '''
CREATE TABLE group_questions (
  group_id INTEGER NOT NULL,
  question_id INTEGER NOT NULL,
  position INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (group_id, question_id),
  FOREIGN KEY (question_id, group_id)
    REFERENCES group_questions(question_id, group_id)
    ON DELETE CASCADE ON UPDATE SET NULL
)
''',
        <String>['group_id', 'question_id', 'position'],
        <String>[
          'CREATE INDEX idx_group_questions_question '
              'ON group_questions(question_id)',
        ],
      ),
    );
    await _expectOpenFailurePreservesDatabase(
      path,
      'unexpected foreign keys in group_questions',
      additionalFragments: const <String>[
        'seq=1',
        'group_id->group_questions.group_id',
        'question_id->group_questions.question_id',
      ],
    );
  });

  test('changed declared column type is rejected without mutation', () async {
    final String path = await _seededV9Path(dir, 'changed_column_type.db');
    await _mutateRaw(
      path,
      (Database raw) => _replaceTable(
        raw,
        'attempts',
        '''
CREATE TABLE attempts (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  question_id INTEGER NOT NULL REFERENCES questions(id) ON DELETE CASCADE,
  selected_index TEXT NOT NULL,
  is_correct INTEGER NOT NULL,
  attempted_at INTEGER NOT NULL
)
''',
        <String>[
          'id',
          'question_id',
          'selected_index',
          'is_correct',
          'attempted_at',
        ],
        <String>[
          'CREATE INDEX idx_attempts_question ON attempts(question_id)',
          'CREATE INDEX idx_attempts_time ON attempts(attempted_at)',
        ],
      ),
    );
    await _expectOpenFailurePreservesDatabase(
      path,
      'selected_index TEXT notnull=1',
      additionalFragments: const <String>['attempts'],
    );
  });

  test('hidden/generated column metadata change is rejected without mutation',
      () async {
    final String path = await _seededV9Path(dir, 'changed_hidden_column.db');
    await _mutateRaw(
      path,
      (Database raw) => _replaceTable(
        raw,
        'attempts',
        '''
CREATE TABLE attempts (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  question_id INTEGER NOT NULL REFERENCES questions(id) ON DELETE CASCADE,
  is_correct INTEGER NOT NULL,
  selected_index INTEGER GENERATED ALWAYS AS (is_correct) VIRTUAL,
  attempted_at INTEGER NOT NULL
)
''',
        <String>['id', 'question_id', 'is_correct', 'attempted_at'],
        <String>[
          'CREATE INDEX idx_attempts_question ON attempts(question_id)',
          'CREATE INDEX idx_attempts_time ON attempts(attempted_at)',
        ],
      ),
    );
    await _expectOpenFailurePreservesDatabase(
      path,
      'selected_index INTEGER notnull=0 default=null pk=0 hidden=2',
      additionalFragments: const <String>['attempts'],
    );
  });

  test('AUTOINCREMENT removal is rejected without mutation', () async {
    final String path = await _seededV9Path(dir, 'removed_autoincrement.db');
    await _mutateRaw(
      path,
      (Database raw) => _replaceTable(
        raw,
        'attempts',
        '''
CREATE TABLE attempts (
  id INTEGER PRIMARY KEY,
  question_id INTEGER NOT NULL REFERENCES questions(id) ON DELETE CASCADE,
  selected_index INTEGER NOT NULL,
  is_correct INTEGER NOT NULL,
  attempted_at INTEGER NOT NULL
)
''',
        <String>[
          'id',
          'question_id',
          'selected_index',
          'is_correct',
          'attempted_at',
        ],
        <String>[
          'CREATE INDEX idx_attempts_question ON attempts(question_id)',
          'CREATE INDEX idx_attempts_time ON attempts(attempted_at)',
        ],
      ),
    );
    await _expectOpenFailurePreservesDatabase(
      path,
      'table option AUTOINCREMENT mismatch in attempts',
    );
  });

  test('composite primary-key order reversal is rejected without mutation',
      () async {
    final String path = await _seededV9Path(dir, 'reversed_composite_pk.db');
    await _mutateRaw(
      path,
      (Database raw) => _replaceTable(
        raw,
        'group_questions',
        '''
CREATE TABLE group_questions (
  group_id INTEGER NOT NULL REFERENCES study_groups(id) ON DELETE CASCADE,
  question_id INTEGER NOT NULL REFERENCES questions(id) ON DELETE CASCADE,
  position INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (question_id, group_id)
)
''',
        <String>['group_id', 'question_id', 'position'],
        <String>[
          'CREATE INDEX idx_group_questions_question '
              'ON group_questions(question_id)',
        ],
      ),
    );
    await _expectOpenFailurePreservesDatabase(
      path,
      'group_id INTEGER notnull=1 default=null pk=2 hidden=0',
      additionalFragments: const <String>[
        'group_questions',
        'question_id/BINARY, group_id/BINARY',
      ],
    );
  });

  test('WITHOUT ROWID table alteration is rejected without mutation', () async {
    final String path = await _seededV9Path(dir, 'without_rowid.db');
    await _mutateRaw(
      path,
      (Database raw) => _replaceTable(
        raw,
        'question_stats',
        '''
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
) WITHOUT ROWID
''',
        <String>[
          'question_id',
          'total_attempts',
          'correct_attempts',
          'incorrect_attempts',
          'consecutive_correct',
          'consecutive_incorrect',
          'is_mastered',
          'last_attempted_at',
          'last_selected_index',
          'first_attempted_at',
        ],
        const <String>[],
      ),
    );
    await _expectOpenFailurePreservesDatabase(
      path,
      'table option WITHOUT ROWID mismatch in question_stats',
    );
  });

  test('STRICT table alteration is rejected without mutation', () async {
    final String path = await _seededV9Path(dir, 'strict_table.db');
    await _mutateRaw(
      path,
      (Database raw) => _replaceTable(
        raw,
        'question_stats',
        '''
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
) STRICT
''',
        <String>[
          'question_id',
          'total_attempts',
          'correct_attempts',
          'incorrect_attempts',
          'consecutive_correct',
          'consecutive_incorrect',
          'is_mastered',
          'last_attempted_at',
          'last_selected_index',
          'first_attempted_at',
        ],
        const <String>[],
      ),
    );
    await _expectOpenFailurePreservesDatabase(
      path,
      'table option STRICT mismatch in question_stats',
    );
  });

  test('DESC index mutation is rejected without mutation', () async {
    final String path = await _seededV9Path(dir, 'desc_index.db');
    await _mutateRaw(path, (Database raw) async {
      await raw.execute('DROP INDEX idx_questions_bank');
      await raw.execute(
        'CREATE INDEX idx_questions_bank ON questions(bank_id DESC)',
      );
    });
    await _expectOpenFailurePreservesDatabase(
      path,
      'unexpected explicit indexes in questions',
      additionalFragments: const <String>[
        'idx_questions_bank ON questions unique=0 partial=0 '
            'columns=[bank_id DESC/BINARY]',
      ],
    );
  });

  test('COLLATE index mutation is rejected without mutation', () async {
    final String path = await _seededV9Path(dir, 'collate_index.db');
    await _mutateRaw(path, (Database raw) async {
      await raw.execute('DROP INDEX idx_questions_bank');
      await raw.execute(
        'CREATE INDEX idx_questions_bank '
        'ON questions(bank_id COLLATE NOCASE)',
      );
    });
    await _expectOpenFailurePreservesDatabase(
      path,
      'unexpected explicit indexes in questions',
      additionalFragments: const <String>[
        'idx_questions_bank ON questions unique=0 partial=0 '
            'columns=[bank_id/NOCASE]',
      ],
    );
  });

  test('additional UNIQUE constraint is rejected without mutation', () async {
    final String path = await _seededV9Path(dir, 'duplicate_unique_table.db');
    await _mutateRaw(
      path,
      (Database raw) => _replaceTable(
        raw,
        'options',
        '''
CREATE TABLE options (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  question_id INTEGER NOT NULL REFERENCES questions(id) ON DELETE CASCADE,
  position INTEGER NOT NULL,
  text TEXT NOT NULL,
  UNIQUE(question_id, position),
  UNIQUE(position, question_id)
)
''',
        <String>['id', 'question_id', 'position', 'text'],
        <String>['CREATE INDEX idx_options_question ON options(question_id)'],
      ),
    );
    await _expectOpenFailurePreservesDatabase(
      path,
      'unexpected autoindexes/constraints in options',
      additionalFragments: const <String>[
        'columns=[position/BINARY, question_id/BINARY]',
      ],
    );
  });

  test(
      'duplicate explicit UNIQUE index definition is rejected without '
      'mutation', () async {
    final String path = await _seededV9Path(dir, 'duplicate_unique_index.db');
    await _mutateRaw(path, (Database raw) async {
      await raw.execute(
        'CREATE UNIQUE INDEX idx_questions_dedupe_duplicate '
        "ON questions(bank_id, dedupe_key) WHERE dedupe_key <> ''",
      );
    });
    await _expectOpenFailurePreservesDatabase(
      path,
      'duplicate explicit indexes in questions',
      additionalFragments: const <String>[
        'idx_questions_dedupe_duplicate',
        'expected 1, found 2',
      ],
    );
  });

  test('duplicate foreign-key definition is rejected without mutation',
      () async {
    final String path = await _seededV9Path(dir, 'duplicate_fk.db');
    await _mutateRaw(
      path,
      (Database raw) => _replaceTable(
        raw,
        'bookmarks',
        '''
CREATE TABLE bookmarks (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  question_id INTEGER NOT NULL UNIQUE REFERENCES questions(id)
    ON DELETE CASCADE,
  created_at INTEGER NOT NULL,
  FOREIGN KEY(question_id) REFERENCES questions(id) ON DELETE CASCADE
)
''',
        <String>['id', 'question_id', 'created_at'],
        <String>[
          'CREATE INDEX idx_bookmarks_question ON bookmarks(question_id)',
        ],
      ),
    );
    await _expectOpenFailurePreservesDatabase(
      path,
      'duplicate foreign keys in bookmarks',
      additionalFragments: const <String>[
        'question_id->questions.id ON UPDATE NO ACTION '
            'ON DELETE CASCADE MATCH NONE',
      ],
    );
  });

  for (final (String description, String matchClause, String matchArgument)
      in <(String, String, String)>[
    ('double-quoted', 'MATCH "FULL"', 'FULL'),
    ('single-quoted', "MATCH 'FULL'", 'FULL'),
    ('bracket-quoted', 'MATCH [FULL]', 'FULL'),
    ('backtick-quoted', 'MATCH `FULL`', 'FULL'),
    ('simple', 'MATCH SIMPLE', 'SIMPLE'),
    ('lower-case whitespace', 'match\n  full', 'FULL'),
  ]) {
    test('noncanonical MATCH form ($description) is rejected without mutation',
        () async {
      final String path = await _seededV9Path(
        dir,
        'match_${description.replaceAll(' ', '_')}.db',
      );
      await _mutateRaw(
        path,
        (Database raw) => _replaceTable(
          raw,
          'bookmarks',
          '''
CREATE TABLE bookmarks (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  question_id INTEGER NOT NULL UNIQUE REFERENCES questions(id)
    ON DELETE CASCADE $matchClause,
  created_at INTEGER NOT NULL
)
''',
          <String>['id', 'question_id', 'created_at'],
          <String>[
            'CREATE INDEX idx_bookmarks_question ON bookmarks(question_id)',
          ],
        ),
      );
      await _expectOpenFailurePreservesDatabase(
        path,
        'foreign-key MATCH clauses mismatch in bookmarks',
        additionalFragments: <String>[matchArgument],
      );
    });
  }

  test('complete v9 plus an unexpected non-Android table is rejected',
      () async {
    final String path = await _seededV9Path(dir, 'unexpected_table.db');
    await _mutateRaw(path, (Database raw) async {
      await raw.execute(
        'CREATE TABLE unexpected_table (id INTEGER PRIMARY KEY, value TEXT)',
      );
      await raw.insert('unexpected_table', <String, Object?>{
        'id': 1,
        'value': 'preserve',
      });
    });
    await _expectOpenFailurePreservesDatabase(
      path,
      'unexpected tables:',
      additionalFragments: const <String>['unexpected_table'],
    );
  });

  test('complete v9 plus an unexpected view is rejected', () async {
    final String path = await _seededV9Path(dir, 'unexpected_view.db');
    await _mutateRaw(path, (Database raw) async {
      await raw.execute('CREATE VIEW unexpected_view AS SELECT id FROM banks');
    });
    await _expectOpenFailurePreservesDatabase(
      path,
      'unexpected views: unexpected_view',
    );
  });

  test('user trigger is rejected before Case A historical migration writes',
      () async {
    final String path = p.join(dir.path, 'trigger_case_a.db');
    final Database raw = await databaseFactoryFfi.openDatabase(path);
    await _createLegacySchemaAtVersion(raw, 1);
    await _seedLegacyFixture(raw, 1);
    await raw.execute('''
      CREATE TRIGGER reject_case_a_trigger
      AFTER UPDATE ON banks
      BEGIN
        UPDATE banks SET title = 'trigger-case-a-mutated';
      END
    ''');
    await raw.execute('PRAGMA user_version = 1');
    await raw.close();

    await _expectOpenFailurePreservesDatabase(
      path,
      'Unsupported SQLite trigger(s) detected',
      additionalFragments: const <String>[
        'reject_case_a_trigger',
        'on table "banks"',
      ],
    );

    final Database afterDb = await databaseFactoryFfi.openDatabase(path);
    try {
      expect(await _dbScalar(afterDb, 'PRAGMA user_version'), 1);
      final List<Map<String, Object?>> tables = await afterDb.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table' "
        "AND name NOT LIKE 'sqlite_%' ORDER BY name",
      );
      expect(
        tables.map((Map<String, Object?> row) => row['name']).toList(),
        <String>['attempts', 'banks', 'options', 'question_stats', 'questions'],
      );
      final List<Map<String, Object?>> triggers = await afterDb.rawQuery(
        "SELECT name, tbl_name FROM sqlite_master WHERE type = 'trigger'",
      );
      expect(triggers, hasLength(1));
      expect(triggers.single['name'], 'reject_case_a_trigger');
      expect(triggers.single['tbl_name'], 'banks');
      final List<Map<String, Object?>> banks =
          await afterDb.query('banks', orderBy: 'id ASC');
      expect(banks[0]['title'], 'Legacy Subject One');
    } finally {
      await afterDb.close();
    }
  });

  for (final (String target, String triggerName, String triggerSql)
      in <(String, String, String)>[
    (
      'materials',
      'reject_materials_trigger',
      '''
CREATE TRIGGER reject_materials_trigger
AFTER INSERT ON materials
BEGIN
  UPDATE banks SET material_id = NEW.id
    WHERE id = 1 AND material_id IS NOT NULL;
  INSERT INTO sources(material_id, title, created_at, updated_at)
    VALUES (1, 'trigger-resurrected', 99, 99);
  UPDATE materials SET title = 'trigger-material-mutated' WHERE id = 1;
END
''',
    ),
    (
      'banks',
      'reject_banks_trigger',
      '''
CREATE TRIGGER reject_banks_trigger
BEFORE UPDATE ON banks
BEGIN
  UPDATE materials SET title = 'trigger-material-mutated' WHERE id = 1;
  INSERT INTO sources(material_id, title, created_at, updated_at)
    VALUES (1, 'trigger-resurrected', 99, 99);
END
''',
    ),
    (
      'sources',
      'reject_sources_trigger',
      '''
CREATE TRIGGER reject_sources_trigger
BEFORE INSERT ON sources
BEGIN
  UPDATE banks SET title = 'trigger-bank-mutated' WHERE id = 1;
  UPDATE materials SET title = 'trigger-material-mutated' WHERE id = 1;
END
''',
    ),
    (
      'questions',
      'reject_questions_trigger',
      '''
CREATE TRIGGER reject_questions_trigger
AFTER INSERT ON questions
BEGIN
  UPDATE banks SET title = 'trigger-bank-mutated' WHERE id = 1;
  DELETE FROM sources WHERE id = 1;
END
''',
    ),
  ]) {
    test('user trigger on $target is rejected before Case B repair writes',
        () async {
      final String path =
          await _seededV9Path(dir, 'rejected_trigger_$target.db');
      final Database raw = await databaseFactoryFfi.openDatabase(path);
      await raw.insert('banks', <String, Object?>{
        'material_id': null,
        'title': 'Trigger Repair Bank',
        'description': 'Must remain unrepaired',
        'language': 'en',
        'question_type': 'multipleChoice',
        'resource_kind': 'questions',
        'target_count': 0,
        'created_at': 5000,
        'updated_at': 5001,
      });
      await raw.execute(triggerSql);
      await raw.execute('PRAGMA user_version = 2');
      await raw.close();

      await _expectOpenFailurePreservesDatabase(
        path,
        'Unsupported SQLite trigger(s) detected',
        additionalFragments: <String>[
          triggerName,
          'on table "$target"',
        ],
      );

      final Database afterDb = await databaseFactoryFfi.openDatabase(path);
      try {
        expect(await _dbScalar(afterDb, 'PRAGMA user_version'), 2);
        final List<Map<String, Object?>> triggers = await afterDb.rawQuery(
          "SELECT name, tbl_name FROM sqlite_master WHERE type = 'trigger'",
        );
        expect(triggers, hasLength(1));
        expect(triggers.single['name'], triggerName);
        expect(triggers.single['tbl_name'], target);

        final List<Map<String, Object?>> banks =
            await afterDb.query('banks', orderBy: 'id ASC');
        expect(banks, hasLength(3));
        expect(banks[0]['material_id'], 1);
        expect(banks[0]['title'], 'Legacy Subject One');
        expect(banks[1]['material_id'], 2);
        expect(banks[1]['title'], 'Legacy Subject Two');
        expect(banks[2]['material_id'], isNull);
        expect(banks[2]['title'], 'Trigger Repair Bank');

        final List<Map<String, Object?>> materials =
            await afterDb.query('materials', orderBy: 'id ASC');
        expect(materials, hasLength(2));
        expect(materials[0]['title'], 'Legacy Material One');
        expect(materials[1]['title'], 'Legacy Material Two');

        final List<Map<String, Object?>> sources =
            await afterDb.query('sources', orderBy: 'id ASC');
        expect(sources, hasLength(2));
        expect(sources[0]['title'], 'Existing source one');
        expect(sources[1]['title'], 'existing.pdf');

        final List<Map<String, Object?>> questions =
            await afterDb.query('questions', orderBy: 'id ASC');
        expect(questions[0]['text'], 'Legacy question one');
      } finally {
        await afterDb.close();
      }
    });
  }

  test('user trigger on canonical v9 database is rejected without mutation',
      () async {
    final String path = await _seededV9Path(dir, 'trigger_normal_v9.db');
    final Database raw = await databaseFactoryFfi.openDatabase(path);
    await raw.execute('''
      CREATE TRIGGER reject_normal_v9_trigger
      AFTER INSERT ON materials
      BEGIN
        UPDATE banks SET title = 'trigger-normal-v9-mutated';
      END
    ''');
    await raw.close();

    await _expectOpenFailurePreservesDatabase(
      path,
      'Unsupported SQLite trigger(s) detected',
      additionalFragments: const <String>[
        'reject_normal_v9_trigger',
        'on table "materials"',
      ],
    );
  });

  test('fresh database creation and canonical v9 reopen remain allowed',
      () async {
    final String path = p.join(dir.path, 'fresh_trigger_policy.db');
    AppDatabase db = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: path,
    );
    try {
      expect(await _dbScalar(db.db, 'PRAGMA user_version'), 9);
      expect(
        await db.db.rawQuery(
          "SELECT name FROM sqlite_master WHERE type = 'trigger'",
        ),
        isEmpty,
      );
      await db.db.insert('banks', <String, Object?>{
        'material_id': null,
        'title': 'Fresh Bank',
        'description': '',
        'language': 'en',
        'created_at': 100,
        'updated_at': 101,
      });
    } finally {
      await db.close();
    }

    db = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: path,
    );
    try {
      expect(await _dbScalar(db.db, 'PRAGMA user_version'), 9);
      expect(
        await db.db.rawQuery(
          "SELECT name FROM sqlite_master WHERE type = 'trigger'",
        ),
        isEmpty,
      );
      final List<Map<String, Object?>> banks = await db.db.query('banks');
      expect(banks.single['title'], 'Fresh Bank');
    } finally {
      await db.close();
    }
  });

  test('database user_version greater than 9 is rejected without mutation',
      () async {
    final String path = await _seededV9Path(dir, 'future_version.db');
    final Database raw = await databaseFactoryFfi.openDatabase(path);
    await raw.execute('PRAGMA user_version = 10');
    await raw.close();

    await _expectOpenFailurePreservesDatabase(
      path,
      'Unsupported Khiarati database downgrade',
      additionalFragments: const <String>['v10', 'v9'],
    );
  });

  test('virtual table is rejected before Case B repair writes', () async {
    final String path = await _seededV9Path(dir, 'virtual_case_b.db');
    final Database raw = await databaseFactoryFfi.openDatabase(path);
    await raw.insert('banks', <String, Object?>{
      'material_id': null,
      'title': 'Virtual Repair Bank',
      'description': 'Must remain unrepaired',
      'language': 'en',
      'question_type': 'multipleChoice',
      'resource_kind': 'questions',
      'target_count': 0,
      'created_at': 5000,
      'updated_at': 5001,
    });
    await raw.execute(
      'CREATE VIRTUAL TABLE unexpected_virtual USING fts5(content)',
    );
    await raw.execute('PRAGMA user_version = 2');
    await raw.close();

    await _expectOpenFailurePreservesDatabase(
      path,
      'Unsupported SQLite virtual table(s) detected',
      additionalFragments: const <String>[
        '"unexpected_virtual"',
        'CREATE VIRTUAL TABLE',
      ],
    );

    final Database afterDb = await databaseFactoryFfi.openDatabase(path);
    try {
      expect(await _dbScalar(afterDb, 'PRAGMA user_version'), 2);
      expect(await _dbScalar(afterDb, 'SELECT COUNT(*) FROM materials'), 2);
      final List<Map<String, Object?>> banks =
          await afterDb.query('banks', orderBy: 'id ASC');
      expect(banks, hasLength(3));
      expect(banks[2]['title'], 'Virtual Repair Bank');
      expect(banks[2]['material_id'], isNull);
      expect(
        await afterDb.rawQuery(
          "SELECT name FROM sqlite_master WHERE type = 'table' "
          "AND name = 'unexpected_virtual'",
        ),
        hasLength(1),
      );
    } finally {
      await afterDb.close();
    }
  });

  test('virtual table is rejected before Case A historical migration writes',
      () async {
    final String path = p.join(dir.path, 'virtual_case_a.db');
    final Database raw = await databaseFactoryFfi.openDatabase(path);
    await _createLegacySchemaAtVersion(raw, 1);
    await _seedLegacyFixture(raw, 1);
    await raw.execute(
      'CREATE VIRTUAL TABLE unexpected_virtual USING fts5(content)',
    );
    await raw.execute('PRAGMA user_version = 1');
    await raw.close();

    await _expectOpenFailurePreservesDatabase(
      path,
      'Unsupported SQLite virtual table(s) detected',
      additionalFragments: const <String>['"unexpected_virtual"'],
    );

    final Database afterDb = await databaseFactoryFfi.openDatabase(path);
    try {
      expect(await _dbScalar(afterDb, 'PRAGMA user_version'), 1);
      expect(
        await afterDb.rawQuery(
          "SELECT name FROM sqlite_master WHERE type = 'table' "
          "AND name = 'study_groups'",
        ),
        isEmpty,
      );
      expect(
        await afterDb.rawQuery(
          "SELECT name FROM sqlite_master WHERE type = 'table' "
          "AND name = 'unexpected_virtual'",
        ),
        hasLength(1),
      );
      final List<Map<String, Object?>> banks =
          await afterDb.query('banks', orderBy: 'id ASC');
      expect(banks[0]['title'], 'Legacy Subject One');
    } finally {
      await afterDb.close();
    }
  });

  test('CHECK constraint is rejected as an unsupported table feature',
      () async {
    final String path = await _seededV9Path(dir, 'check_constraint.db');
    await _mutateRaw(
      path,
      (Database raw) => _replaceTable(
        raw,
        'options',
        '''
CREATE TABLE options (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  question_id INTEGER NOT NULL REFERENCES questions(id) ON DELETE CASCADE,
  position INTEGER NOT NULL CHECK(position >= 0),
  text TEXT NOT NULL,
  UNIQUE(question_id, position)
)
''',
        <String>['id', 'question_id', 'position', 'text'],
        <String>['CREATE INDEX idx_options_question ON options(question_id)'],
      ),
    );
    await _expectOpenFailurePreservesDatabase(
      path,
      'Unsupported table schema feature(s) in "options"',
      additionalFragments: const <String>['CHECK'],
    );
  });

  test('column COLLATE declaration is rejected as an unsupported table feature',
      () async {
    final String path = await _seededV9Path(dir, 'collate_column.db');
    await _mutateRaw(
      path,
      (Database raw) => _replaceTable(
        raw,
        'options',
        '''
CREATE TABLE options (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  question_id INTEGER NOT NULL REFERENCES questions(id) ON DELETE CASCADE,
  position INTEGER NOT NULL,
  text TEXT NOT NULL COLLATE NOCASE,
  UNIQUE(question_id, position)
)
''',
        <String>['id', 'question_id', 'position', 'text'],
        <String>['CREATE INDEX idx_options_question ON options(question_id)'],
      ),
    );
    await _expectOpenFailurePreservesDatabase(
      path,
      'Unsupported table schema feature(s) in "options"',
      additionalFragments: const <String>['COLLATE'],
    );
  });

  test('ON CONFLICT policy is rejected as an unsupported table feature',
      () async {
    final String path = await _seededV9Path(dir, 'conflict_policy.db');
    await _mutateRaw(
      path,
      (Database raw) => _replaceTable(
        raw,
        'options',
        '''
CREATE TABLE options (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  question_id INTEGER NOT NULL REFERENCES questions(id) ON DELETE CASCADE,
  position INTEGER NOT NULL,
  text TEXT NOT NULL,
  UNIQUE(question_id, position) ON CONFLICT REPLACE
)
''',
        <String>['id', 'question_id', 'position', 'text'],
        <String>['CREATE INDEX idx_options_question ON options(question_id)'],
      ),
    );
    await _expectOpenFailurePreservesDatabase(
      path,
      'Unsupported table schema feature(s) in "options"',
      additionalFragments: const <String>['ON CONFLICT'],
    );
  });

  test('DEFERRABLE foreign key is rejected as an unsupported table feature',
      () async {
    final String path = await _seededV9Path(dir, 'deferrable_fk.db');
    await _mutateRaw(
      path,
      (Database raw) => _replaceTable(
        raw,
        'bookmarks',
        '''
CREATE TABLE bookmarks (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  question_id INTEGER NOT NULL UNIQUE REFERENCES questions(id)
    ON DELETE CASCADE DEFERRABLE INITIALLY DEFERRED,
  created_at INTEGER NOT NULL
)
''',
        <String>['id', 'question_id', 'created_at'],
        <String>[
          'CREATE INDEX idx_bookmarks_question ON bookmarks(question_id)',
        ],
      ),
    );
    await _expectOpenFailurePreservesDatabase(
      path,
      'Unsupported table schema feature(s) in "bookmarks"',
      additionalFragments: const <String>['DEFERRABLE/INITIALLY'],
    );
  });

  test('v9 database with android_metadata is accepted for open and repair',
      () async {
    final String path = await _seededV9Path(dir, 'android_metadata.db');
    Database raw = await databaseFactoryFfi.openDatabase(path);
    await raw.execute(
      'CREATE TABLE android_metadata (locale TEXT)',
    );
    await raw.insert('android_metadata', <String, Object?>{
      'locale': 'en_US',
    });
    await raw.close();

    // Normal v9 open accepts the Android metadata table.
    AppDatabase db = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: path,
    );
    try {
      expect(await _dbScalar(db.db, 'PRAGMA user_version'), 9);
      expect(
        await db.db.query('android_metadata'),
        <Map<String, Object?>>[
          <String, Object?>{'locale': 'en_US'},
        ],
      );
    } finally {
      await db.close();
    }

    // Lowered v9 repair also ignores android_metadata and preserves it.
    raw = await databaseFactoryFfi.openDatabase(path);
    await raw.insert('banks', <String, Object?>{
      'material_id': null,
      'title': 'Android Metadata Bank',
      'description': 'Created on Android',
      'language': 'en',
      'created_at': 4000,
      'updated_at': 4001,
    });
    await raw.execute('PRAGMA user_version = 2');
    await raw.close();

    db = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: path,
    );
    try {
      expect(await _dbScalar(db.db, 'PRAGMA user_version'), 9);
      expect(
        await db.db.query('android_metadata'),
        <Map<String, Object?>>[
          <String, Object?>{'locale': 'en_US'},
        ],
      );
      final List<Map<String, Object?>> banks = await db.db.query(
        'banks',
        where: 'title = ?',
        whereArgs: <Object?>['Android Metadata Bank'],
      );
      expect(banks.single['material_id'], isNotNull);
      expect(await _dbScalar(db.db, 'SELECT COUNT(*) FROM sources'), 2);
      expect(await _foreignKeyErrors(db.db), isEmpty);
    } finally {
      await db.close();
    }
  });

  for (final int loweredVersion in <int>[1, 2, 3, 4, 5, 6, 7, 8]) {
    test('complete v9 with user_version=$loweredVersion repairs via Case B',
        () async {
      final String path =
          await _seededV9Path(dir, 'lowered_${loweredVersion}_case_b.db');
      final Database raw = await databaseFactoryFfi.openDatabase(path);
      final int legacyMaterial = await raw.insert(
        'materials',
        <String, Object?>{
          'title': 'Deleted source material $loweredVersion',
          'description': 'Legacy source columns without a source row',
          'source_kind': 'text',
          'source_text': 'Must not be resurrected $loweredVersion',
          'source_file_name': '',
          'source_file_path': '',
          'icon': '',
          'created_at': 6000,
          'updated_at': 6001,
        },
      );
      await raw.insert('banks', <String, Object?>{
        'material_id': legacyMaterial,
        'title': 'Deleted source bank $loweredVersion',
        'description': 'Preserve non-null material',
        'language': 'en',
        'question_type': 'multipleChoice',
        'resource_kind': 'questions',
        'target_count': 0,
        'created_at': 6000,
        'updated_at': 6001,
      });
      await raw.insert('banks', <String, Object?>{
        'material_id': null,
        'title': 'Lowered $loweredVersion Bank',
        'description': 'Lowered version test',
        'language': 'en',
        'question_type': 'multipleChoice',
        'resource_kind': 'questions',
        'target_count': 0,
        'created_at': 5000,
        'updated_at': 5001,
      });
      final Map<String, Object?> schemaBefore = await _schemaSnapshot(raw);
      final List<Map<String, Object?>> banksBefore =
          await raw.query('banks', orderBy: 'id ASC');
      final List<Map<String, Object?>> materialsBefore =
          await raw.query('materials', orderBy: 'id ASC');
      final List<Map<String, Object?>> sourcesBefore =
          await raw.query('sources', orderBy: 'id ASC');
      await raw.execute('PRAGMA user_version = $loweredVersion');
      await raw.close();

      final AppDatabase db = await AppDatabase.open(
        factory: databaseFactoryFfi,
        path: path,
      );
      try {
        expect(await _dbScalar(db.db, 'PRAGMA user_version'), 9);
        expect(await _schemaSnapshot(db.db), equals(schemaBefore));
        expect(
          await _schemaSnapshot(db.db),
          equals(await _freshV9Schema(dir, 'fresh_lower_${loweredVersion}.db')),
        );

        final List<Map<String, Object?>> banksAfter =
            await db.db.query('banks', orderBy: 'id ASC');
        expect(banksAfter, hasLength(banksBefore.length));
        for (int i = 0; i < banksBefore.length; i++) {
          final Map<String, Object?> before = banksBefore[i];
          final Map<String, Object?> after = banksAfter[i];
          if (before['material_id'] == null) {
            expect(after['material_id'], isNotNull);
            expect(after['title'], 'Lowered $loweredVersion Bank');
          } else {
            expect(
              _canonicalJson(after),
              _canonicalJson(before),
              reason: 'non-null material_id must not be overwritten',
            );
          }
        }

        final List<Map<String, Object?>> materialsAfter =
            await db.db.query('materials', orderBy: 'id ASC');
        expect(materialsAfter, hasLength(materialsBefore.length + 1));
        for (final Map<String, Object?> before in materialsBefore) {
          expect(
            materialsAfter.any((Map<String, Object?> row) =>
                _canonicalJson(row) == _canonicalJson(before)),
            isTrue,
            reason: 'existing material ${before['id']} must be unchanged',
          );
        }
        final List<Map<String, Object?>> newMaterials = materialsAfter
            .where((Map<String, Object?> row) => !materialsBefore
                .any((Map<String, Object?> old) => old['id'] == row['id']))
            .toList();
        expect(newMaterials, hasLength(1));
        expect(newMaterials.single['title'], 'Lowered $loweredVersion Bank');
        expect(newMaterials.single['description'], 'Lowered version test');
        expect(newMaterials.single['created_at'], 5000);
        expect(newMaterials.single['updated_at'], 5001);

        final List<Map<String, Object?>> sourcesAfter =
            await db.db.query('sources', orderBy: 'id ASC');
        expect(sourcesAfter, hasLength(2));
        for (int i = 0; i < sourcesBefore.length; i++) {
          expect(
            _canonicalJson(sourcesAfter[i]),
            _canonicalJson(sourcesBefore[i]),
            reason: 'source records must be preserved exactly',
          );
        }
        expect(
          await _dbScalar(
            db.db,
            'SELECT COUNT(*) FROM sources WHERE material_id = ?',
            <Object?>[legacyMaterial],
          ),
          0,
          reason: 'deleted source must not be resurrected',
        );
        expect(
          (await db.db.query(
            'materials',
            where: 'id = ?',
            whereArgs: <Object?>[legacyMaterial],
          ))
              .single['source_text'],
          'Must not be resurrected $loweredVersion',
        );
        expect(await _foreignKeyErrors(db.db), isEmpty);
        expect(await _integrityOk(db.db), isTrue);
      } finally {
        await db.close();
      }
    });
  }

  test('failure on a later bank rolls back earlier repair inserts and updates',
      () async {
    final String path = p.join(dir.path, 'multi_bank_rollback.db');
    AppDatabase db = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: path,
    );
    await db.db.insert('banks', <String, Object?>{
      'material_id': null,
      'title': 'First Null Bank',
      'description': 'First desc',
      'language': 'en',
      'created_at': 100,
      'updated_at': 101,
    });
    await db.close();

    // The first null bank will be inserted/updated successfully; a malformed
    // timestamp on the second bank makes the next repair iteration throw.
    final Database raw = await databaseFactoryFfi.openDatabase(path);
    await raw.execute(
      'INSERT INTO banks (material_id, title, description, language, '
      'question_type, resource_kind, target_count, created_at, updated_at) '
      'VALUES (NULL, ?, ?, ?, ?, ?, ?, ?, ?)',
      <Object?>[
        'Second Null Bank',
        'Second desc',
        'en',
        'multipleChoice',
        'questions',
        0,
        'not-an-integer',
        201,
      ],
    );
    await raw.execute('PRAGMA user_version = 2');
    await raw.close();

    // Bank 1 is processed first and succeeds; the failure is raised only when
    // the loop reaches bank 2's malformed timestamp. The exact bank-2
    // diagnostic proves execution passed the first bank's INSERT/UPDATE before
    // aborting; the independent snapshots prove both writes rolled back.
    await _expectOpenFailurePreservesDatabase(
      path,
      'Compatibility repair failed while repairing bank 2 '
      '("Second Null Bank")',
      additionalFragments: const <String>['String', 'int'],
    );

    final Database afterDb = await databaseFactoryFfi.openDatabase(path);
    try {
      expect(await _dbScalar(afterDb, 'PRAGMA user_version'), 2);
      expect(await _dbScalar(afterDb, 'SELECT COUNT(*) FROM materials'), 0);
      final List<Map<String, Object?>> banks =
          await afterDb.query('banks', orderBy: 'id ASC');
      expect(banks, hasLength(2));
      expect(banks[0]['title'], 'First Null Bank');
      expect(banks[0]['material_id'], isNull);
      expect(banks[1]['title'], 'Second Null Bank');
      expect(banks[1]['material_id'], isNull);
      expect(
        await afterDb.rawQuery(
          "SELECT name FROM sqlite_master WHERE type = 'trigger'",
        ),
        isEmpty,
      );
    } finally {
      await afterDb.close();
    }
  });
}

const List<String> _migrationTables = <String>[
  'materials',
  'sources',
  'banks',
  'chapters',
  'lectures',
  'questions',
  'options',
  'question_stats',
  'attempts',
  'study_groups',
  'group_questions',
  'notes',
  'bookmarks',
  'terms',
  'flashcards',
  'flashcard_reviews',
  'exams',
  'exam_questions',
  'ai_generation_operations',
];

Future<int> _dbScalar(
  Database db,
  String sql, [
  List<Object?>? args,
]) async {
  final List<Map<String, Object?>> rows = await db.rawQuery(sql, args);
  return rows.first.values.first as int;
}

Future<void> _lowerUserVersion(String path, int version) async {
  final Database raw = await databaseFactoryFfi.openDatabase(path);
  try {
    await raw.execute('PRAGMA user_version = $version');
  } finally {
    await raw.close();
  }
}

Future<List<Map<String, Object?>>> _foreignKeyErrors(Database db) {
  return db.rawQuery('PRAGMA foreign_key_check');
}

Future<bool> _integrityOk(Database db) async {
  final List<Map<String, Object?>> rows =
      await db.rawQuery('PRAGMA integrity_check');
  return rows.length == 1 && '${rows.first.values.first}'.toLowerCase() == 'ok';
}

String _canonicalJson(Map<String, Object?> row) {
  final List<String> keys = row.keys.toList()..sort();
  return jsonEncode(<String, Object?>{
    for (final String key in keys) key: row[key],
  });
}

/// Captures rows of every user table plus SQLite's AUTOINCREMENT
/// `sqlite_sequence` state when present.
///
/// Intentionally excluded internal state: Android's `android_metadata` table
/// (OS-owned locale metadata), other `sqlite_*` internal tables such as
/// `sqlite_stat*`, and per-connection TEMP objects. Assertions using this
/// snapshot verify user data plus sequence state, not arbitrary internal
/// SQLite storage.
Future<Map<String, List<String>>> _dataSnapshot(Database db) async {
  final List<Map<String, Object?>> tableRows = await db.rawQuery(
    "SELECT name FROM sqlite_master WHERE type = 'table' "
    "AND (name NOT LIKE 'sqlite_%' OR name = 'sqlite_sequence') "
    "AND name <> 'android_metadata' ORDER BY name",
  );
  final Map<String, List<String>> result = <String, List<String>>{};
  for (final Map<String, Object?> row in tableRows) {
    final String table = '${row['name']}';
    final List<Map<String, Object?>> rows = await db.query(table);
    final List<String> encoded = rows
        .map((Map<String, Object?> r) => _canonicalJson(r))
        .toList()
      ..sort();
    result[table] = encoded;
  }
  return result;
}

class _SnapshotSqlToken {
  const _SnapshotSqlToken(
    this.kind,
    this.value,
    this.depth,
    this.end,
  );

  final String kind; // word, ident, string, symbol
  final String value;
  final int depth;
  final int end;
}

bool _snapshotWordChar(String ch) {
  if (ch.isEmpty) return false;
  final int c = ch.codeUnitAt(0);
  return (c >= 48 && c <= 57) ||
      (c >= 65 && c <= 90) ||
      (c >= 97 && c <= 122) ||
      c == 95 ||
      c == 36;
}

List<_SnapshotSqlToken> _snapshotLexSql(String sql) {
  final List<_SnapshotSqlToken> tokens = <_SnapshotSqlToken>[];
  int depth = 0;
  int i = 0;
  while (i < sql.length) {
    final String ch = sql[i];
    if (ch.trim().isEmpty) {
      i++;
      continue;
    }
    if (ch == '-' && i + 1 < sql.length && sql[i + 1] == '-') {
      i += 2;
      while (i < sql.length && sql[i] != '\n' && sql[i] != '\r') {
        i++;
      }
      continue;
    }
    if (ch == '/' && i + 1 < sql.length && sql[i + 1] == '*') {
      i += 2;
      while (i + 1 < sql.length && !(sql[i] == '*' && sql[i + 1] == '/')) {
        i++;
      }
      if (i + 1 >= sql.length) {
        throw StateError('unterminated block comment in test SQL snapshot');
      }
      i += 2;
      continue;
    }
    if (ch == "'" || ch == '"' || ch == '`' || ch == '[') {
      final String close = ch == '[' ? ']' : ch;
      final String kind = ch == "'" ? 'string' : 'ident';
      i++;
      final StringBuffer value = StringBuffer();
      bool closed = false;
      while (i < sql.length) {
        final String current = sql[i];
        if (current == close) {
          if (ch != '[' && i + 1 < sql.length && sql[i + 1] == close) {
            value.write(close);
            i += 2;
            continue;
          }
          i++;
          closed = true;
          break;
        }
        value.write(current);
        i++;
      }
      if (!closed) {
        throw StateError('unterminated quote in test SQL snapshot');
      }
      tokens.add(_SnapshotSqlToken(kind, value.toString(), depth, i));
      continue;
    }
    if (ch == '(') {
      tokens.add(_SnapshotSqlToken('symbol', '(', depth, i + 1));
      depth++;
      i++;
      continue;
    }
    if (ch == ')') {
      if (depth > 0) depth--;
      tokens.add(_SnapshotSqlToken('symbol', ')', depth, i + 1));
      i++;
      continue;
    }
    if (_snapshotWordChar(ch)) {
      final int start = i;
      i++;
      while (i < sql.length && _snapshotWordChar(sql[i])) {
        i++;
      }
      tokens.add(
        _SnapshotSqlToken(
          'word',
          sql.substring(start, i).toUpperCase(),
          depth,
          i,
        ),
      );
      continue;
    }
    tokens.add(_SnapshotSqlToken('symbol', ch, depth, i + 1));
    i++;
  }
  return tokens;
}

Set<String> _snapshotWords(String? sql) {
  if (sql == null) return <String>{};
  return <String>{
    for (final _SnapshotSqlToken token in _snapshotLexSql(sql))
      if (token.kind == 'word') token.value,
  };
}

List<String> _snapshotUnsupportedFeatures(String? sql) {
  if (sql == null) return const <String>[];
  final Set<String> features = <String>{};
  for (final _SnapshotSqlToken token in _snapshotLexSql(sql)) {
    if (token.kind != 'word') continue;
    switch (token.value) {
      case 'CHECK':
        features.add('CHECK');
        break;
      case 'COLLATE':
        features.add('COLLATE');
        break;
      case 'CONFLICT':
        features.add('ON CONFLICT');
        break;
      case 'DEFERRABLE':
      case 'INITIALLY':
        features.add('DEFERRABLE/INITIALLY');
        break;
    }
  }
  final List<String> result = features.toList()..sort();
  return result;
}

List<String> _snapshotMatchClauses(String? sql) {
  if (sql == null) return const <String>[];
  final List<_SnapshotSqlToken> tokens = _snapshotLexSql(sql);
  final List<String> clauses = <String>[];
  int i = 0;
  while (i < tokens.length) {
    final _SnapshotSqlToken token = tokens[i];
    if (token.kind == 'word' && token.value == 'MATCH') {
      if (i + 1 < tokens.length) {
        final _SnapshotSqlToken next = tokens[i + 1];
        if (next.kind == 'word' ||
            next.kind == 'ident' ||
            next.kind == 'string') {
          final String value = next.value.trim().toUpperCase();
          clauses.add(value.isEmpty ? '<empty>' : value);
          i += 2;
          continue;
        }
      }
      clauses.add('<missing-argument>');
      i++;
      continue;
    }
    i++;
  }
  clauses.sort();
  return clauses;
}

String _snapshotNormalizeFragment(String sql) {
  final StringBuffer out = StringBuffer();
  int i = 0;
  bool pendingSpace = false;
  String? quote;
  while (i < sql.length) {
    final String ch = sql[i];
    if (quote != null) {
      out.write(ch);
      i++;
      if (quote == "'" || quote == '"') {
        if (ch == quote) {
          if (i < sql.length && sql[i] == quote) {
            out.write(quote);
            i++;
          } else {
            quote = null;
          }
        }
      } else if (ch == quote) {
        quote = null;
      }
      continue;
    }
    if (ch == "'" || ch == '"' || ch == '`' || ch == '[') {
      if (pendingSpace && out.isNotEmpty) out.write(' ');
      pendingSpace = false;
      out.write(ch);
      quote = ch == '[' ? ']' : ch;
      i++;
      continue;
    }
    if (ch.trim().isEmpty) {
      pendingSpace = true;
      i++;
      continue;
    }
    if (pendingSpace && out.isNotEmpty) out.write(' ');
    pendingSpace = false;
    out.write(ch.toLowerCase());
    i++;
  }
  return out.toString().trim();
}

String? _snapshotIndexPredicate(String? sql) {
  if (sql == null) return null;
  final List<_SnapshotSqlToken> tokens = _snapshotLexSql(sql);
  for (final _SnapshotSqlToken token in tokens) {
    if (token.depth == 0 && token.kind == 'word' && token.value == 'WHERE') {
      final String normalized =
          _snapshotNormalizeFragment(sql.substring(token.end));
      return normalized.isEmpty ? null : normalized;
    }
  }
  return null;
}

Future<List<List<Object?>>> _snapshotIndexColumns(
  Database db,
  String indexName,
) async {
  final String quoted = indexName.replaceAll('"', '""');
  final List<Map<String, Object?>> rows =
      await db.rawQuery('PRAGMA index_xinfo("$quoted")');
  if (rows.isEmpty) {
    throw StateError(
      'test snapshot requires complete PRAGMA index_xinfo metadata for '
      '$indexName',
    );
  }
  final List<Map<String, Object?>> keyRows = <Map<String, Object?>>[];
  for (final Map<String, Object?> row in rows) {
    final Object? key = row['key'];
    if (key is! int) {
      throw StateError('incomplete index_xinfo key metadata for $indexName');
    }
    if (key == 0) continue;
    if (key != 1 || row['seqno'] is! int || row['desc'] is! int) {
      throw StateError('unsupported index_xinfo row for $indexName');
    }
    final Object? collValue = row['coll'];
    if (collValue is! String ||
        collValue.trim().isEmpty ||
        !row.containsKey('name')) {
      throw StateError(
        'incomplete index_xinfo collation metadata for $indexName',
      );
    }
    final Object? nameValue = row['name'];
    if (nameValue != null && nameValue is! String) {
      throw StateError('unsupported index_xinfo name metadata for $indexName');
    }
    keyRows.add(row);
  }
  if (keyRows.isEmpty) {
    throw StateError(
        'PRAGMA index_xinfo returned no key columns for $indexName');
  }
  keyRows.sort(
    (Map<String, Object?> a, Map<String, Object?> b) =>
        (a['seqno']! as int).compareTo(b['seqno']! as int),
  );
  final List<List<Object?>> result = <List<Object?>>[];
  for (int i = 0; i < keyRows.length; i++) {
    final Map<String, Object?> row = keyRows[i];
    if ((row['seqno']! as int) != i) {
      throw StateError('non-contiguous index_xinfo seqno for $indexName');
    }
    final int desc = row['desc']! as int;
    if (desc != 0 && desc != 1) {
      throw StateError('invalid index_xinfo desc value for $indexName');
    }
    final Object? name = row['name'];
    result.add(<Object?>[
      name == null ? null : name as String,
      desc,
      (row['coll']! as String).trim().toUpperCase(),
    ]);
  }
  return result;
}

/// Captures user table definitions, columns, indexes/autoindexes, foreign keys,
/// views, and triggers.
///
/// Intentionally excluded from schema comparison: Android's `android_metadata`
/// and internal `sqlite_*` schema objects. `sqlite_sequence` row state is
/// captured separately by [_dataSnapshot] when present; TEMP schema objects and
/// `sqlite_stat*` are not captured.
Future<Map<String, Object?>> _schemaSnapshot(Database db) async {
  final List<Map<String, Object?>> tableRows = await db.rawQuery(
    "SELECT name, sql FROM sqlite_master WHERE type = 'table' "
    "AND name NOT LIKE 'sqlite_%' AND name <> 'android_metadata' "
    'ORDER BY name',
  );
  final List<Map<String, Object?>> indexSqlRows = await db.rawQuery(
    "SELECT name, sql FROM sqlite_master WHERE type = 'index' "
    'AND sql IS NOT NULL',
  );
  final Map<String, String> indexSql = <String, String>{
    for (final Map<String, Object?> row in indexSqlRows)
      '${row['name']}': '${row['sql']}',
  };
  final Map<String, Object?> result = <String, Object?>{};
  for (final Map<String, Object?> row in tableRows) {
    final String table = '${row['name']}';
    final String? tableSql = row['sql'] as String?;
    final String quoted = table.replaceAll('"', '""');
    List<Map<String, Object?>> columnRows;
    try {
      columnRows = await db.rawQuery('PRAGMA table_xinfo("$quoted")');
    } catch (_) {
      columnRows = const <Map<String, Object?>>[];
    }
    if (columnRows.isEmpty) {
      final List<Map<String, Object?>> baseRows =
          await db.rawQuery('PRAGMA table_info("$quoted")');
      columnRows = <Map<String, Object?>>[
        for (final Map<String, Object?> base in baseRows)
          <String, Object?>{...base, 'hidden': 0},
      ];
    }
    final List<String> columns = columnRows.map((Map<String, Object?> c) {
      return _canonicalJson(<String, Object?>{
        'name': c['name'],
        'type': ('${c['type'] ?? ''}').trim().toUpperCase(),
        'notnull': c['notnull'],
        'default': c['dflt_value'],
        'pk': c['pk'],
        'hidden': c['hidden'] ?? 0,
      });
    }).toList()
      ..sort();
    final Set<String> words = _snapshotWords(tableSql);
    final List<String> foreignKeys = (await db
            .rawQuery('PRAGMA foreign_key_list("$quoted")'))
        .map((Map<String, Object?> fk) {
      return _canonicalJson(<String, Object?>{
        'id': fk['id'],
        'seq': fk['seq'],
        'table': fk['table'],
        'from': fk['from'],
        'to': fk['to'],
        'on_update': '${fk['on_update'] ?? ''}'.trim().toUpperCase(),
        'on_delete': '${fk['on_delete'] ?? ''}'.trim().toUpperCase(),
        'match': '${fk['match'] ?? ''}'.trim().toUpperCase(),
      });
    }).toList()
      ..sort();
    final List<Map<String, Object?>> indexListRows =
        await db.rawQuery('PRAGMA index_list("$quoted")');
    final List<String> explicitIndexes = <String>[];
    final List<String> autoIndexes = <String>[];
    for (final Map<String, Object?> index in indexListRows) {
      final String name = '${index['name']}';
      final String origin = '${index['origin'] ?? ''}'.trim().toLowerCase();
      final int unique = ((index['unique'] as int?) ?? 0) == 1 ? 1 : 0;
      final int partial = ((index['partial'] as int?) ?? 0) == 1 ? 1 : 0;
      final List<List<Object?>> indexColumns =
          await _snapshotIndexColumns(db, name);
      if (origin == 'c') {
        explicitIndexes.add(
          _canonicalJson(<String, Object?>{
            'name': name,
            'table': table,
            'unique': unique,
            'partial': partial,
            'columns': indexColumns,
            'predicate': _snapshotIndexPredicate(indexSql[name]),
          }),
        );
      } else {
        autoIndexes.add(
          _canonicalJson(<String, Object?>{
            'origin': origin,
            'unique': unique,
            'partial': partial,
            'columns': indexColumns,
          }),
        );
      }
    }
    explicitIndexes.sort();
    autoIndexes.sort();
    result[table] = <String, Object?>{
      'columns': columns,
      'tableOptions': <String, Object?>{
        'autoIncrement': words.contains('AUTOINCREMENT'),
        'withoutRowid': words.contains('WITHOUT') && words.contains('ROWID'),
        'strict': words.contains('STRICT'),
      },
      'unsupportedFeatures': _snapshotUnsupportedFeatures(tableSql),
      'matchClauses': _snapshotMatchClauses(tableSql),
      'explicitIndexes': explicitIndexes,
      'autoIndexes': autoIndexes,
      'foreignKeys': foreignKeys,
    };
  }
  final List<String> views = (await db.rawQuery(
    "SELECT name, sql FROM sqlite_master WHERE type = 'view' ORDER BY name",
  ))
      .map((Map<String, Object?> object) {
    return _canonicalJson(<String, Object?>{
      'name': object['name'],
      'sql': _snapshotNormalizeFragment('${object['sql'] ?? ''}'),
    });
  }).toList()
    ..sort();
  final List<String> triggers = (await db.rawQuery(
    "SELECT name, sql FROM sqlite_master WHERE type = 'trigger' ORDER BY name",
  ))
      .map((Map<String, Object?> object) {
    return _canonicalJson(<String, Object?>{
      'name': object['name'],
      'sql': _snapshotNormalizeFragment('${object['sql'] ?? ''}'),
    });
  }).toList()
    ..sort();
  return <String, Object?>{
    'tables': result,
    'views': views,
    'triggers': triggers,
  };
}

Future<Map<String, Object?>> _freshV9Schema(Directory dir, String name) async {
  final String path = p.join(dir.path, name);
  final AppDatabase db = await AppDatabase.open(
    factory: databaseFactoryFfi,
    path: path,
  );
  try {
    return await _schemaSnapshot(db.db);
  } finally {
    await db.close();
  }
}

Future<void> _addExistingSources(Database db) async {
  final List<Map<String, Object?>> materials = await db.query(
    'materials',
    columns: <String>['id'],
    orderBy: 'id ASC',
  );
  expect(materials, hasLength(2));
  await db.insert('sources', <String, Object?>{
    'material_id': materials[0]['id'],
    'kind': 'text',
    'title': 'Existing source one',
    'text': 'Existing source text',
    'file_name': '',
    'file_path': '',
    'created_at': 1000,
    'updated_at': 1001,
  });
  await db.insert('sources', <String, Object?>{
    'material_id': materials[1]['id'],
    'kind': 'pdf',
    'title': 'existing.pdf',
    'text': '',
    'file_name': 'existing.pdf',
    'file_path': '/files/existing.pdf',
    'created_at': 2000,
    'updated_at': 2001,
  });
}

Future<String> _seededV9Path(Directory dir, String name) async {
  final String path = p.join(dir.path, name);
  final AppDatabase db = await AppDatabase.open(
    factory: databaseFactoryFfi,
    path: path,
  );
  await _seedLegacyFixture(db.db, 8);
  await _addExistingSources(db.db);
  await db.close();
  return path;
}

Future<void> _mutateRaw(
  String path,
  Future<void> Function(Database db) mutate,
) async {
  final Database raw = await databaseFactoryFfi.openDatabase(path);
  try {
    await raw.execute('PRAGMA foreign_keys = OFF');
    await mutate(raw);
    // v8 is the highest canonical version below v9 that still contains every
    // table targeted by the schema-mutation tests (bookmarks, materials, etc.).
    // Declaring v2 here would make the diagnostic compare against v2 and skip
    // tables introduced in later versions.
    await raw.execute('PRAGMA user_version = 8');
  } finally {
    await raw.close();
  }
}

Future<void> _replaceTable(
  Database db,
  String table,
  String createTableSql,
  List<String> columns,
  List<String> recreateIndexSql,
) async {
  await db.execute('PRAGMA foreign_keys = OFF');
  await db.execute('ALTER TABLE "$table" RENAME TO "${table}__old"');
  await db.execute(createTableSql);
  final String columnList = columns.join(', ');
  await db.execute(
    'INSERT INTO "$table" ($columnList) '
    'SELECT $columnList FROM "${table}__old"',
  );
  await db.execute('DROP TABLE "${table}__old"');
  for (final String sql in recreateIndexSql) {
    await db.execute(sql);
  }
}

Future<void> _expectOpenFailurePreservesDatabase(
  String path,
  String messageFragment, {
  List<String> additionalFragments = const <String>[],
}) async {
  final Database beforeDb = await databaseFactoryFfi.openDatabase(path);
  final int versionBefore = await _dbScalar(beforeDb, 'PRAGMA user_version');
  final Map<String, Object?> schemaBefore = await _schemaSnapshot(beforeDb);
  final Map<String, List<String>> dataBefore = await _dataSnapshot(beforeDb);
  await beforeDb.close();

  Object? failure;
  try {
    final AppDatabase opened = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: path,
    );
    await opened.close();
  } catch (error) {
    failure = error;
  }
  expect(failure, isA<StateError>());
  final String diagnostic = failure.toString();
  expect(diagnostic, contains(messageFragment));
  for (final String fragment in additionalFragments) {
    expect(diagnostic, contains(fragment));
  }

  final Database afterDb = await databaseFactoryFfi.openDatabase(path);
  try {
    expect(await _dbScalar(afterDb, 'PRAGMA user_version'), versionBefore);
    expect(await _schemaSnapshot(afterDb), equals(schemaBefore));
    expect(await _dataSnapshot(afterDb), equals(dataBefore));
  } finally {
    await afterDb.close();
  }
}

class QuestionRow {
  const QuestionRow({
    required this.id,
    required this.externalId,
    required this.text,
    required this.correctIndex,
    required this.explanation,
    required this.topic,
    required this.difficulty,
    required this.createdAt,
    required this.updatedAt,
    required this.lectureId,
    required this.questionType,
    required this.isDeleted,
    required this.answerText,
    required this.acceptedAnswers,
    required this.learningObjective,
    required this.sourceLanguage,
    required this.targetLanguage,
    required this.dedupeKey,
  });

  final int id;
  final String externalId;
  final String text;
  final int correctIndex;
  final String explanation;
  final String topic;
  final String difficulty;
  final int createdAt;
  final int updatedAt;
  final int? lectureId;
  final String questionType;
  final int isDeleted;
  final String answerText;
  final String acceptedAnswers;
  final String learningObjective;
  final String sourceLanguage;
  final String targetLanguage;
  final String dedupeKey;
}

Future<List<QuestionRow>> _questionsByExternalId(Database db) async {
  final List<Map<String, Object?>> rows =
      await db.query('questions', orderBy: 'id ASC');
  return rows
      .map((Map<String, Object?> r) => QuestionRow(
            id: r['id']! as int,
            externalId: r['external_id']! as String,
            text: r['text']! as String,
            correctIndex: r['correct_index']! as int,
            explanation: r['explanation']! as String,
            topic: r['topic']! as String,
            difficulty: r['difficulty']! as String,
            createdAt: r['created_at']! as int,
            updatedAt: r['updated_at']! as int,
            lectureId: r['lecture_id'] as int?,
            questionType: r['question_type']! as String,
            isDeleted: r['is_deleted']! as int,
            answerText: r['answer_text']! as String,
            acceptedAnswers: r['accepted_answers']! as String,
            learningObjective: r['learning_objective']! as String,
            sourceLanguage: r['source_language']! as String,
            targetLanguage: r['target_language']! as String,
            dedupeKey: r['dedupe_key']! as String,
          ))
      .toList(growable: false);
}

Future<void> _createLegacySchemaAtVersion(Database db, int version) async {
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
  await db.execute('CREATE INDEX idx_questions_bank ON questions(bank_id)');
  await db.execute('CREATE INDEX idx_options_question ON options(question_id)');
  await db
      .execute('CREATE INDEX idx_attempts_question ON attempts(question_id)');
  await db.execute('CREATE INDEX idx_attempts_time ON attempts(attempted_at)');

  if (version >= 2) {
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
      'CREATE INDEX idx_study_groups_bank ON study_groups(bank_id)',
    );
    await db.execute(
      'CREATE INDEX idx_group_questions_question '
      'ON group_questions(question_id)',
    );
  }

  if (version >= 3) {
    await db.execute('''
      CREATE TABLE chapters (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        bank_id INTEGER NOT NULL REFERENCES banks(id) ON DELETE CASCADE,
        title TEXT NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        position INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE lectures (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        chapter_id INTEGER NOT NULL REFERENCES chapters(id) ON DELETE CASCADE,
        title TEXT NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        position INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');
    await db.execute(
      'ALTER TABLE questions ADD COLUMN lecture_id INTEGER '
      'REFERENCES lectures(id) ON DELETE SET NULL',
    );
    await db.execute('CREATE INDEX idx_chapters_bank ON chapters(bank_id)');
    await db.execute(
      'CREATE INDEX idx_lectures_chapter ON lectures(chapter_id)',
    );
    await db.execute(
      'CREATE INDEX idx_questions_lecture ON questions(lecture_id)',
    );
  }

  if (version >= 4) {
    await db.execute('''
      CREATE TABLE notes (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        bank_id INTEGER NOT NULL REFERENCES banks(id) ON DELETE CASCADE,
        lecture_id INTEGER REFERENCES lectures(id) ON DELETE SET NULL,
        title TEXT NOT NULL,
        body TEXT NOT NULL DEFAULT '',
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE bookmarks (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        question_id INTEGER NOT NULL UNIQUE REFERENCES questions(id) ON DELETE CASCADE,
        created_at INTEGER NOT NULL
      )
    ''');
    await db.execute('CREATE INDEX idx_notes_bank ON notes(bank_id)');
    await db.execute(
      'CREATE INDEX idx_bookmarks_question ON bookmarks(question_id)',
    );
  }

  if (version >= 5) {
    await db.execute('''
      CREATE TABLE terms (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        bank_id INTEGER NOT NULL REFERENCES banks(id) ON DELETE CASCADE,
        lecture_id INTEGER REFERENCES lectures(id) ON DELETE SET NULL,
        term_ar TEXT NOT NULL,
        term_en TEXT NOT NULL,
        note TEXT NOT NULL DEFAULT '',
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');
    await db.execute('CREATE INDEX idx_terms_bank ON terms(bank_id)');
    await db.execute('CREATE INDEX idx_terms_lecture ON terms(lecture_id)');
  }

  if (version >= 6) {
    await db.execute(
      'ALTER TABLE questions ADD COLUMN question_type TEXT NOT NULL '
      'DEFAULT \'mcq\'',
    );
    await db.execute(
      'ALTER TABLE questions ADD COLUMN is_deleted INTEGER NOT NULL DEFAULT 0',
    );
    await db.execute(
      'ALTER TABLE notes ADD COLUMN chapter_id INTEGER '
      'REFERENCES chapters(id) ON DELETE SET NULL',
    );
    await db.execute(
      'ALTER TABLE notes ADD COLUMN question_id INTEGER '
      'REFERENCES questions(id) ON DELETE SET NULL',
    );
    await db.execute('''
      CREATE TABLE flashcards (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        bank_id INTEGER NOT NULL REFERENCES banks(id) ON DELETE CASCADE,
        lecture_id INTEGER REFERENCES lectures(id) ON DELETE SET NULL,
        front TEXT NOT NULL,
        back TEXT NOT NULL,
        explanation TEXT NOT NULL DEFAULT '',
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE flashcard_reviews (
        flashcard_id INTEGER PRIMARY KEY REFERENCES flashcards(id) ON DELETE CASCADE,
        known_count INTEGER NOT NULL DEFAULT 0,
        unknown_count INTEGER NOT NULL DEFAULT 0,
        consecutive_known INTEGER NOT NULL DEFAULT 0,
        is_mastered INTEGER NOT NULL DEFAULT 0,
        last_reviewed_at INTEGER
      )
    ''');
    await db.execute('''
      CREATE TABLE exams (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        bank_id INTEGER,
        bank_title TEXT NOT NULL,
        subject_scope TEXT NOT NULL DEFAULT '',
        total_questions INTEGER NOT NULL,
        correct_count INTEGER NOT NULL,
        answered_count INTEGER NOT NULL,
        duration_seconds INTEGER NOT NULL,
        started_at INTEGER NOT NULL,
        finished_at INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE exam_questions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        exam_id INTEGER NOT NULL REFERENCES exams(id) ON DELETE CASCADE,
        question_id INTEGER,
        question_text TEXT NOT NULL,
        topic TEXT NOT NULL DEFAULT '',
        selected_index INTEGER,
        correct_index INTEGER NOT NULL,
        is_correct INTEGER NOT NULL DEFAULT 0,
        position INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_flashcards_bank ON flashcards(bank_id)',
    );
    await db.execute(
      'CREATE INDEX idx_flashcard_reviews_flashcard '
      'ON flashcard_reviews(flashcard_id)',
    );
    await db.execute('CREATE INDEX idx_exams_bank ON exams(bank_id)');
    await db.execute(
      'CREATE INDEX idx_exam_questions_exam ON exam_questions(exam_id)',
    );
    await db.execute(
      'CREATE INDEX idx_questions_type_deleted '
      'ON questions(question_type, is_deleted)',
    );
  }

  if (version >= 7) {
    await db.execute('''
      CREATE TABLE materials (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');
    await db.execute(
      'ALTER TABLE banks ADD COLUMN material_id INTEGER '
      'REFERENCES materials(id) ON DELETE CASCADE',
    );
    await db.execute(
      'ALTER TABLE banks ADD COLUMN question_type TEXT NOT NULL '
      "DEFAULT 'multipleChoice'",
    );
    await db.execute(
      "ALTER TABLE questions ADD COLUMN answer_text TEXT NOT NULL DEFAULT ''",
    );
    await db.execute(
      'ALTER TABLE questions ADD COLUMN accepted_answers TEXT NOT NULL '
      "DEFAULT '[]'",
    );
    await db.execute(
      'ALTER TABLE questions ADD COLUMN learning_objective TEXT NOT NULL '
      "DEFAULT ''",
    );
    await db.execute(
      'ALTER TABLE questions ADD COLUMN source_language TEXT NOT NULL '
      "DEFAULT ''",
    );
    await db.execute(
      'ALTER TABLE questions ADD COLUMN target_language TEXT NOT NULL '
      "DEFAULT ''",
    );
    await db.execute(
      "ALTER TABLE questions ADD COLUMN dedupe_key TEXT NOT NULL DEFAULT ''",
    );
    await db.execute(
      'CREATE UNIQUE INDEX idx_questions_dedupe '
      "ON questions(bank_id, dedupe_key) WHERE dedupe_key <> ''",
    );
    await db.execute('''
      CREATE TABLE ai_generation_operations (
        id TEXT PRIMARY KEY,
        material_id INTEGER NOT NULL REFERENCES materials(id) ON DELETE CASCADE,
        material_title TEXT NOT NULL,
        bank_id INTEGER REFERENCES banks(id) ON DELETE SET NULL,
        bank_title TEXT NOT NULL DEFAULT '',
        question_type TEXT NOT NULL,
        difficulty TEXT NOT NULL,
        output_language TEXT NOT NULL,
        requested_count INTEGER NOT NULL,
        generated_count INTEGER NOT NULL DEFAULT 0,
        completed_batches INTEGER NOT NULL DEFAULT 0,
        rejected_duplicates INTEGER NOT NULL DEFAULT 0,
        status TEXT NOT NULL,
        stage TEXT NOT NULL,
        model TEXT NOT NULL,
        source_kind TEXT NOT NULL,
        source_title TEXT NOT NULL DEFAULT '',
        source_text TEXT NOT NULL DEFAULT '',
        source_file_path TEXT NOT NULL DEFAULT '',
        source_language TEXT NOT NULL DEFAULT 'ar',
        target_language TEXT NOT NULL DEFAULT 'en',
        error_code TEXT NOT NULL DEFAULT '',
        error_detail TEXT NOT NULL DEFAULT '',
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        started_at INTEGER,
        finished_at INTEGER
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_ai_ops_material '
      'ON ai_generation_operations(material_id)',
    );
    await db.execute(
      'CREATE INDEX idx_ai_ops_status ON ai_generation_operations(status)',
    );
  }

  if (version >= 8) {
    await db.execute(
      "ALTER TABLE materials ADD COLUMN source_kind TEXT NOT NULL DEFAULT ''",
    );
    await db.execute(
      "ALTER TABLE materials ADD COLUMN source_text TEXT NOT NULL DEFAULT ''",
    );
    await db.execute(
      'ALTER TABLE materials ADD COLUMN source_file_name TEXT NOT NULL '
      "DEFAULT ''",
    );
    await db.execute(
      'ALTER TABLE materials ADD COLUMN source_file_path TEXT NOT NULL '
      "DEFAULT ''",
    );
    await db.execute(
      'ALTER TABLE banks ADD COLUMN resource_kind TEXT NOT NULL '
      "DEFAULT 'questions'",
    );
    await db.execute(
      'ALTER TABLE ai_generation_operations ADD COLUMN source_remote_uri '
      "TEXT NOT NULL DEFAULT ''",
    );
    await db.execute(
      'ALTER TABLE ai_generation_operations ADD COLUMN resource_kind '
      "TEXT NOT NULL DEFAULT 'questions'",
    );
  }

  if (version >= 9) {
    await db.execute(
      "ALTER TABLE materials ADD COLUMN icon TEXT NOT NULL DEFAULT ''",
    );
    await db.execute(
      'ALTER TABLE banks ADD COLUMN target_count INTEGER NOT NULL DEFAULT 0',
    );
    await db.execute('''
      CREATE TABLE sources (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        material_id INTEGER NOT NULL REFERENCES materials(id) ON DELETE CASCADE,
        kind TEXT NOT NULL DEFAULT 'text',
        title TEXT NOT NULL DEFAULT '',
        text TEXT NOT NULL DEFAULT '',
        file_name TEXT NOT NULL DEFAULT '',
        file_path TEXT NOT NULL DEFAULT '',
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_sources_material ON sources(material_id)',
    );
  }
}

Future<void> _seedLegacyFixture(Database db, int version) async {
  final int bank1 = await db.insert('banks', <String, Object?>{
    'title': 'Legacy Subject One',
    'description': 'First subject',
    'language': 'en',
    'created_at': 1000,
    'updated_at': 1001,
    if (version >= 7) 'question_type': 'multipleChoice',
    if (version >= 8) 'resource_kind': 'questions',
    if (version >= 9) 'target_count': 7,
  });
  final int bank2 = await db.insert('banks', <String, Object?>{
    'title': 'Legacy Subject Two',
    'description': 'Second subject',
    'language': 'ar',
    'created_at': 2000,
    'updated_at': 2001,
    if (version >= 7) 'question_type': 'trueFalse',
    if (version >= 8) 'resource_kind': 'flashcards',
    if (version >= 9) 'target_count': 9,
  });

  int? material1;
  int? material2;
  if (version >= 7) {
    material1 = await db.insert('materials', <String, Object?>{
      'title': 'Legacy Material One',
      'description': 'First material',
      'created_at': 500,
      'updated_at': 501,
      if (version >= 8) 'source_kind': 'text',
      if (version >= 8) 'source_text': 'Legacy text source',
      if (version >= 8) 'source_file_name': '',
      if (version >= 8) 'source_file_path': '',
      if (version >= 9) 'icon': 'book',
    });
    material2 = await db.insert('materials', <String, Object?>{
      'title': 'Legacy Material Two',
      'description': 'Second material',
      'created_at': 600,
      'updated_at': 601,
      if (version >= 8) 'source_kind': 'pdf',
      if (version >= 8) 'source_text': '',
      if (version >= 8) 'source_file_name': 'legacy.pdf',
      if (version >= 8) 'source_file_path': '/files/legacy.pdf',
      if (version >= 9) 'icon': 'pdf',
    });
    await db.update(
      'banks',
      <String, Object?>{'material_id': material1},
      where: 'id = ?',
      whereArgs: <Object?>[bank1],
    );
    await db.update(
      'banks',
      <String, Object?>{'material_id': material2},
      where: 'id = ?',
      whereArgs: <Object?>[bank2],
    );
  }

  final int question1 = await db.insert('questions', <String, Object?>{
    'bank_id': bank1,
    'external_id': 'legacy-q1',
    'text': 'Legacy question one',
    'correct_index': 1,
    'explanation': 'Legacy explanation one',
    'topic': 'topic-a',
    'difficulty': 'medium',
    'created_at': 1100,
    'updated_at': 1101,
    if (version >= 6) 'question_type': 'mcq',
    if (version >= 6) 'is_deleted': 0,
    if (version >= 7) 'answer_text': 'Answer one',
    if (version >= 7) 'accepted_answers': '["Answer one","Alternative"]',
    if (version >= 7) 'learning_objective': 'Objective one',
    if (version >= 7) 'source_language': 'ar',
    if (version >= 7) 'target_language': 'en',
    if (version >= 7) 'dedupe_key': 'legacy-dedupe-q1',
  });
  final int question2 = await db.insert('questions', <String, Object?>{
    'bank_id': bank2,
    'external_id': 'legacy-q2',
    'text': 'Legacy question two',
    'correct_index': 0,
    'explanation': '',
    'topic': '',
    'difficulty': 'unspecified',
    'created_at': 1200,
    'updated_at': 1201,
    if (version >= 6) 'question_type': 'trueFalse',
    if (version >= 6) 'is_deleted': 1,
  });

  for (final (int question, String first, String second)
      in <(int, String, String)>[
    (question1, 'Alpha', 'Beta'),
    (question2, 'True', 'False'),
  ]) {
    await db.insert('options', <String, Object?>{
      'question_id': question,
      'position': 0,
      'text': first,
    });
    await db.insert('options', <String, Object?>{
      'question_id': question,
      'position': 1,
      'text': second,
    });
  }

  await db.insert('question_stats', <String, Object?>{
    'question_id': question1,
    'total_attempts': 2,
    'correct_attempts': 1,
    'incorrect_attempts': 1,
    'consecutive_correct': 1,
    'consecutive_incorrect': 0,
    'is_mastered': 0,
    'last_attempted_at': 1301,
    'last_selected_index': 1,
    'first_attempted_at': 1250,
  });
  await db.insert('question_stats', <String, Object?>{
    'question_id': question2,
    'total_attempts': 1,
    'correct_attempts': 0,
    'incorrect_attempts': 1,
    'consecutive_correct': 0,
    'consecutive_incorrect': 1,
    'is_mastered': 0,
    'last_attempted_at': 1400,
    'last_selected_index': 0,
    'first_attempted_at': 1400,
  });
  await db.insert('attempts', <String, Object?>{
    'question_id': question1,
    'selected_index': 1,
    'is_correct': 1,
    'attempted_at': 1250,
  });
  await db.insert('attempts', <String, Object?>{
    'question_id': question1,
    'selected_index': 0,
    'is_correct': 0,
    'attempted_at': 1301,
  });
  await db.insert('attempts', <String, Object?>{
    'question_id': question2,
    'selected_index': 0,
    'is_correct': 0,
    'attempted_at': 1400,
  });

  if (version >= 2) {
    final int group = await db.insert('study_groups', <String, Object?>{
      'bank_id': bank1,
      'name': 'Legacy Group',
      'description': 'Group desc',
      'color': 0xFF00FF,
      'icon': 'folder',
      'position': 2,
      'session_count': 3,
      'last_studied_at': 1500,
      'created_at': 1000,
      'updated_at': 1500,
    });
    await db.insert('group_questions', <String, Object?>{
      'group_id': group,
      'question_id': question1,
      'position': 0,
    });
    await db.insert('group_questions', <String, Object?>{
      'group_id': group,
      'question_id': question2,
      'position': 1,
    });
  }

  int? chapter;
  int? lecture;
  if (version >= 3) {
    chapter = await db.insert('chapters', <String, Object?>{
      'bank_id': bank1,
      'title': 'Legacy Chapter',
      'description': 'Chapter desc',
      'position': 1,
      'created_at': 1600,
      'updated_at': 1601,
    });
    lecture = await db.insert('lectures', <String, Object?>{
      'chapter_id': chapter,
      'title': 'Legacy Lecture',
      'description': 'Lecture desc',
      'position': 2,
      'created_at': 1700,
      'updated_at': 1701,
    });
    await db.update(
      'questions',
      <String, Object?>{'lecture_id': lecture},
      where: 'id = ?',
      whereArgs: <Object?>[question1],
    );
  }

  if (version >= 4) {
    await db.insert('notes', <String, Object?>{
      'bank_id': bank1,
      'lecture_id': lecture,
      'title': 'Legacy note',
      'body': 'Note body',
      'created_at': 1800,
      'updated_at': 1801,
      if (version >= 6) 'chapter_id': chapter,
      if (version >= 6) 'question_id': question1,
    });
    await db.insert('bookmarks', <String, Object?>{
      'question_id': question1,
      'created_at': 1802,
    });
  }

  if (version >= 5) {
    await db.insert('terms', <String, Object?>{
      'bank_id': bank1,
      'lecture_id': lecture,
      'term_ar': 'مصطلح',
      'term_en': 'Term',
      'note': 'Term note',
      'created_at': 1900,
      'updated_at': 1901,
    });
  }

  if (version >= 6) {
    final int card = await db.insert('flashcards', <String, Object?>{
      'bank_id': bank1,
      'lecture_id': lecture,
      'front': 'Front',
      'back': 'Back',
      'explanation': 'Card explanation',
      'created_at': 2000,
      'updated_at': 2001,
    });
    await db.insert('flashcard_reviews', <String, Object?>{
      'flashcard_id': card,
      'known_count': 2,
      'unknown_count': 1,
      'consecutive_known': 1,
      'is_mastered': 0,
      'last_reviewed_at': 2100,
    });
    final int exam = await db.insert('exams', <String, Object?>{
      'bank_id': bank1,
      'bank_title': 'Legacy Subject One',
      'subject_scope': 'subject',
      'total_questions': 1,
      'correct_count': 1,
      'answered_count': 1,
      'duration_seconds': 120,
      'started_at': 2200,
      'finished_at': 2320,
    });
    await db.insert('exam_questions', <String, Object?>{
      'exam_id': exam,
      'question_id': question1,
      'question_text': 'Legacy question one',
      'topic': 'topic-a',
      'selected_index': 1,
      'correct_index': 1,
      'is_correct': 1,
      'position': 0,
    });
  }

  if (version >= 7) {
    await db.insert('ai_generation_operations', <String, Object?>{
      'id': 'legacy-ai-op',
      'material_id': material1,
      'material_title': 'Legacy Material One',
      'bank_id': bank1,
      'bank_title': 'Legacy Subject One',
      'question_type': 'multipleChoice',
      'difficulty': 'medium',
      'output_language': 'en',
      'requested_count': 5,
      'generated_count': 2,
      'completed_batches': 1,
      'rejected_duplicates': 1,
      'status': 'completed',
      'stage': 'done',
      'model': 'gemini-3.8-flash',
      'source_kind': 'text',
      'source_title': 'Legacy source',
      'source_text': 'AI source',
      'source_file_path': '',
      'source_language': 'ar',
      'target_language': 'en',
      'error_code': '',
      'error_detail': '',
      'created_at': 2400,
      'updated_at': 2500,
      'started_at': 2401,
      'finished_at': 2500,
      if (version >= 8) 'source_remote_uri': 'files/remote-uri',
      if (version >= 8) 'resource_kind': 'flashcards',
    });
  }
}
