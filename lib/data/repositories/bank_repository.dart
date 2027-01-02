import 'package:sqflite/sqflite.dart';

import '../../domain/entities/ai_question_type.dart';
import '../../domain/entities/bank_overview.dart';
import '../../domain/entities/material.dart';
import '../../domain/entities/question_bank.dart';
import '../database/app_database.dart';
import '../services/source_revision_tracker.dart';

/// Reads and writes materials, question banks and their aggregate counters.
///
/// Materials are the highest organizational level. A bank belongs to exactly
/// one material and holds exactly one AI question type. Existing code that
/// creates a bank without a material keeps the historical flat behavior: a new
/// material with the same title is created atomically, so every persisted bank
/// always has a material.
class BankRepository {
  BankRepository(this._appDatabase);

  final AppDatabase _appDatabase;

  Database get _db => _appDatabase.db;

  /// The underlying database, used by services that coordinate multi-repo
  /// transactions while repositories still own all SQL statements.
  Database get database => _db;

  // -------------------------------------------------------------------------
  // Materials
  // -------------------------------------------------------------------------

  Future<List<MaterialOverview>> materials() async {
    final List<Map<String, Object?>> rows = await _db.rawQuery('''
      SELECT
        m.id AS id,
        m.title AS title,
        m.description AS description,
        m.source_kind AS source_kind,
        m.source_text AS source_text,
        m.source_file_name AS source_file_name,
        m.source_file_path AS source_file_path,
        m.icon AS icon,
        m.created_at AS created_at,
        m.updated_at AS updated_at,
        (SELECT COUNT(*) FROM banks b WHERE b.material_id = m.id) AS bank_count,
        (SELECT COUNT(*) FROM sources s WHERE s.material_id = m.id) AS source_count,
        (SELECT COUNT(*) FROM questions q
           JOIN banks b ON b.id = q.bank_id
           WHERE b.material_id = m.id AND q.is_deleted = 0) AS total,
        (SELECT COUNT(*) FROM questions q
           JOIN banks b ON b.id = q.bank_id
           JOIN question_stats s ON s.question_id = q.id
           WHERE b.material_id = m.id AND q.is_deleted = 0
             AND s.is_mastered = 1) AS mastered,
        (SELECT COUNT(*) FROM questions q
           JOIN banks b ON b.id = q.bank_id
           JOIN question_stats s ON s.question_id = q.id
           WHERE b.material_id = m.id AND q.is_deleted = 0
             AND s.correct_attempts > 0) AS principle
      FROM materials m
      ORDER BY m.updated_at DESC, m.id DESC
    ''');
    if (rows.isEmpty) return const <MaterialOverview>[];

    final List<Map<String, Object?>> typeRows = await _db.rawQuery('''
      SELECT b.material_id AS material_id, b.question_type AS question_type
      FROM banks b
      GROUP BY b.material_id, b.question_type
    ''');
    final Map<int, Set<AiQuestionType>> typesByMaterial =
        <int, Set<AiQuestionType>>{};
    for (final Map<String, Object?> row in typeRows) {
      final int? materialId = row['material_id'] as int?;
      if (materialId == null) continue;
      final AiQuestionType type =
          AiQuestionType.fromName(row['question_type'] as String?);
      typesByMaterial
          .putIfAbsent(materialId, () => <AiQuestionType>{})
          .add(type);
    }

    return rows.map((Map<String, Object?> row) {
      final int id = row['id'] as int;
      return MaterialOverview(
        material: StudyMaterial(
          id: id,
          title: (row['title'] as String?) ?? '',
          description: (row['description'] as String?) ?? '',
          sourceKind: (row['source_kind'] as String?) ?? '',
          sourceText: (row['source_text'] as String?) ?? '',
          sourceFileName: (row['source_file_name'] as String?) ?? '',
          sourceFilePath: (row['source_file_path'] as String?) ?? '',
          icon: (row['icon'] as String?) ?? '',
          createdAt: _date(row['created_at']),
          updatedAt: _date(row['updated_at']),
        ),
        bankCount: (row['bank_count'] as int?) ?? 0,
        totalQuestions: (row['total'] as int?) ?? 0,
        masteredQuestions: (row['mastered'] as int?) ?? 0,
        principleMasteryQuestions: (row['principle'] as int?) ?? 0,
        questionTypes: typesByMaterial[id] ?? const <AiQuestionType>{},
        updatedAt:
            _date(row['updated_at']) ?? DateTime.fromMillisecondsSinceEpoch(0),
        sourceCount: (row['source_count'] as int?) ?? 0,
      );
    }).toList(growable: false);
  }

  Future<StudyMaterial?> materialById(int id) async {
    final List<Map<String, Object?>> rows = await _db.query(
      'materials',
      where: 'id = ?',
      whereArgs: <Object?>[id],
      limit: 1,
    );
    return rows.isEmpty ? null : _materialFromRow(rows.first);
  }

  Future<StudyMaterial?> materialByTitle(String title) async {
    final String wanted = title.trim().toLowerCase();
    if (wanted.isEmpty) return null;
    final List<Map<String, Object?>> rows = await _db.query('materials');
    for (final Map<String, Object?> row in rows) {
      if (((row['title'] as String?) ?? '').trim().toLowerCase() == wanted) {
        return _materialFromRow(row);
      }
    }
    return null;
  }

  Future<void> updateMaterialSource(
    int id, {
    required String kind,
    String text = '',
    String fileName = '',
    String filePath = '',
    DateTime? now,
  }) async {
    final DateTime stamp = now ?? DateTime.now();
    await _db.transaction((Transaction txn) async {
      await txn.update(
        'materials',
        <String, Object?>{
          'source_kind': kind,
          'source_text': text,
          'source_file_name': fileName,
          'source_file_path': filePath,
          'updated_at': stamp.millisecondsSinceEpoch,
        },
        where: 'id = ?',
        whereArgs: <Object?>[id],
      );
      final List<Map<String, Object?>> existing = await txn.query(
        'sources',
        where: 'material_id = ?',
        whereArgs: <Object?>[id],
        orderBy: 'id ASC',
        limit: 1,
      );
      final String resolvedKind = kind == 'pdf' ? 'pdf' : 'text';
      final String title = resolvedKind == 'pdf'
          ? (fileName.trim().isEmpty ? 'PDF' : fileName.trim())
          : 'Text source';
      final String content = text;
      if (existing.isEmpty) {
        await txn.insert('sources', <String, Object?>{
          'material_id': id,
          'kind': resolvedKind,
          'title': title,
          'text': content,
          'file_name': resolvedKind == 'pdf' ? fileName : '',
          'file_path': resolvedKind == 'pdf' ? filePath : '',
          'created_at': stamp.millisecondsSinceEpoch,
          'updated_at': stamp.millisecondsSinceEpoch,
        });
      } else {
        await txn.update(
          'sources',
          <String, Object?>{
            'kind': resolvedKind,
            'text': content,
            'file_name': resolvedKind == 'pdf' ? fileName : '',
            'file_path': resolvedKind == 'pdf' ? filePath : '',
            'updated_at': stamp.millisecondsSinceEpoch,
          },
          where: 'id = ?',
          whereArgs: <Object?>[existing.first['id']],
        );
      }
    });
  }

  /// Study sources that belong to one subject, oldest first.
  Future<List<SubjectSource>> sourcesForMaterial(int materialId) async {
    final List<Map<String, Object?>> rows = await _db.query(
      'sources',
      where: 'material_id = ?',
      whereArgs: <Object?>[materialId],
      orderBy: 'created_at ASC, id ASC',
    );
    return rows.map(_sourceFromRow).toList(growable: false);
  }

  Future<SubjectSource?> sourceById(int id) async {
    final List<Map<String, Object?>> rows = await _db.query(
      'sources',
      where: 'id = ?',
      whereArgs: <Object?>[id],
      limit: 1,
    );
    return rows.isEmpty ? null : _sourceFromRow(rows.first);
  }

  Future<int> addSource(
    SubjectSource source, {
    DateTime? now,
    DatabaseExecutor? executor,
  }) async {
    final DatabaseExecutor ex = executor ?? _db;
    final DateTime stamp = now ?? DateTime.now();
    final int id = await ex.insert('sources', <String, Object?>{
      'material_id': source.materialId,
      'kind': source.isPdf ? 'pdf' : 'text',
      'title': source.title.trim().isEmpty
          ? (source.isPdf ? 'PDF' : 'Text source')
          : source.title.trim(),
      'text': source.text,
      'file_name': source.isPdf ? source.fileName : '',
      'file_path': source.isPdf ? source.filePath : '',
      'created_at': stamp.millisecondsSinceEpoch,
      'updated_at': stamp.millisecondsSinceEpoch,
    });
    SourceRevisionTracker.markChanged(id);
    await touchMaterial(source.materialId, now: stamp, executor: ex);
    return id;
  }

  Future<void> updateSource(SubjectSource source, {DateTime? now}) async {
    final int? id = source.id;
    if (id == null) return;
    // Bump before and after the write so an in-flight finalization cannot
    // miss a replacement that is committing concurrently.
    SourceRevisionTracker.markChanged(id);
    final DateTime stamp = now ?? DateTime.now();
    await _db.transaction((Transaction txn) async {
      await txn.update(
        'sources',
        <String, Object?>{
          'kind': source.isPdf ? 'pdf' : 'text',
          'title': source.title.trim().isEmpty
              ? (source.isPdf ? 'PDF' : 'Text source')
              : source.title.trim(),
          'text': source.text,
          'file_name': source.isPdf ? source.fileName : '',
          'file_path': source.isPdf ? source.filePath : '',
          'updated_at': stamp.millisecondsSinceEpoch,
        },
        where: 'id = ?',
        whereArgs: <Object?>[id],
      );
      await touchMaterial(source.materialId, now: stamp, executor: txn);
    });
    SourceRevisionTracker.markChanged(id);
  }

  /// Atomically updates only the extracted `text` and `updated_at` of a PDF
  /// source row when it still has [expectedFilePath]. Returns the number of
  /// rows updated (0 means the source was replaced/moved and the write is
  /// stale). The material timestamp is touched only when a row changed.
  Future<int> updateSourceTextIfPath({
    required int id,
    required String expectedFilePath,
    required String text,
    DateTime? now,
  }) {
    final DateTime stamp = now ?? DateTime.now();
    return _db.transaction<int>((Transaction txn) async {
      final int changed = await txn.update(
        'sources',
        <String, Object?>{
          'text': text,
          'updated_at': stamp.millisecondsSinceEpoch,
        },
        where: 'id = ? AND file_path = ?',
        whereArgs: <Object?>[id, expectedFilePath],
      );
      if (changed > 0) {
        final List<Map<String, Object?>> rows = await txn.query(
          'sources',
          columns: <String>['material_id'],
          where: 'id = ?',
          whereArgs: <Object?>[id],
          limit: 1,
        );
        if (rows.isNotEmpty) {
          final int? materialId = rows.first['material_id'] as int?;
          if (materialId != null) {
            await touchMaterial(materialId, now: stamp, executor: txn);
          }
        }
      }
      return changed;
    });
  }

  Future<void> deleteSource(int id) async {
    SourceRevisionTracker.markChanged(id);
    final List<Map<String, Object?>> rows = await _db.query(
      'sources',
      columns: <String>['material_id'],
      where: 'id = ?',
      whereArgs: <Object?>[id],
      limit: 1,
    );
    await _db.delete('sources', where: 'id = ?', whereArgs: <Object?>[id]);
    SourceRevisionTracker.markChanged(id);
    if (rows.isNotEmpty) {
      final int? materialId = rows.first['material_id'] as int?;
      if (materialId != null) {
        await touchMaterial(materialId, now: DateTime.now());
      }
    }
  }

  Future<int> createMaterial(
    StudyMaterial material, {
    DateTime? now,
    DatabaseExecutor? executor,
  }) async {
    final DatabaseExecutor ex = executor ?? _db;
    final DateTime stamp = now ?? DateTime.now();
    return ex.insert('materials', <String, Object?>{
      'title': material.title.trim(),
      'description': material.description.trim(),
      'icon': material.icon.trim(),
      'created_at': stamp.millisecondsSinceEpoch,
      'updated_at': stamp.millisecondsSinceEpoch,
    });
  }

  Future<void> renameMaterial(
    int id,
    String title, {
    DateTime? now,
  }) async {
    await _db.update(
      'materials',
      <String, Object?>{
        'title': title.trim(),
        'updated_at': (now ?? DateTime.now()).millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
  }

  Future<void> deleteMaterial(int id) async {
    await _db.delete('materials', where: 'id = ?', whereArgs: <Object?>[id]);
  }

  Future<void> touchMaterial(
    int id, {
    DateTime? now,
    DatabaseExecutor? executor,
  }) async {
    final DatabaseExecutor ex = executor ?? _db;
    await ex.update(
      'materials',
      <String, Object?>{
        'updated_at': (now ?? DateTime.now()).millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
  }

  // -------------------------------------------------------------------------
  // Banks
  // -------------------------------------------------------------------------

  /// Banks with question/mastery counts, newest activity first. One query, so
  /// the list does not turn into an N+1.
  Future<List<BankOverview>> overviews({int? materialId}) async {
    final String where = materialId == null ? '' : 'WHERE b.material_id = ?';
    final List<Map<String, Object?>> rows = await _db.rawQuery('''
      SELECT
        b.id AS id,
        b.title AS title,
        b.language AS language,
        b.question_type AS question_type,
        b.resource_kind AS resource_kind,
        b.material_id AS material_id,
        b.target_count AS target_count,
        COALESCE(m.title, b.title) AS material_title,
        b.updated_at AS updated_at,
        (SELECT COUNT(*) FROM questions q WHERE q.bank_id = b.id AND q.is_deleted = 0) AS total,
        (SELECT COUNT(*) FROM questions q
           JOIN question_stats s ON s.question_id = q.id
           WHERE q.bank_id = b.id AND q.is_deleted = 0 AND s.is_mastered = 1) AS mastered,
        (SELECT COUNT(*) FROM questions q
           JOIN question_stats s ON s.question_id = q.id
           WHERE q.bank_id = b.id AND q.is_deleted = 0
             AND s.correct_attempts > 0) AS initial_mastery,
        (SELECT COUNT(*) FROM questions q
           JOIN question_stats s ON s.question_id = q.id
           WHERE q.bank_id = b.id AND q.is_deleted = 0 AND s.total_attempts > 0) AS attempted,
        (SELECT COUNT(*) FROM questions q
           JOIN question_stats s ON s.question_id = q.id
           WHERE q.bank_id = b.id AND q.is_deleted = 0
             AND s.consecutive_incorrect > 0) AS unreviewed_mistakes,
        (SELECT COUNT(*) FROM chapters c WHERE c.bank_id = b.id) AS chapters,
        (SELECT COUNT(*) FROM lectures l
           JOIN chapters c ON c.id = l.chapter_id
           WHERE c.bank_id = b.id) AS lectures
      FROM banks b
      LEFT JOIN materials m ON m.id = b.material_id
      $where
      ORDER BY b.updated_at DESC, b.id DESC
    ''', materialId == null ? const <Object?>[] : <Object?>[materialId]);

    return rows.map((Map<String, Object?> row) {
      return BankOverview(
        bankId: row['id'] as int,
        materialId: (row['material_id'] as int?) ?? 0,
        materialTitle: (row['material_title'] as String?) ?? '',
        questionType: AiQuestionType.fromName(row['question_type'] as String?),
        resourceKind: (row['resource_kind'] as String?) ?? 'questions',
        title: (row['title'] as String?) ?? '',
        language: (row['language'] as String?) ?? 'en',
        totalQuestions: (row['total'] as int?) ?? 0,
        masteredQuestions: (row['mastered'] as int?) ?? 0,
        initialMasteryQuestions: (row['initial_mastery'] as int?) ?? 0,
        attemptedQuestions: (row['attempted'] as int?) ?? 0,
        chapterCount: (row['chapters'] as int?) ?? 0,
        lectureCount: (row['lectures'] as int?) ?? 0,
        targetCount: (row['target_count'] as int?) ?? 0,
        unreviewedMistakes: (row['unreviewed_mistakes'] as int?) ?? 0,
        updatedAt: DateTime.fromMillisecondsSinceEpoch(
          (row['updated_at'] as int?) ?? 0,
        ),
      );
    }).toList(growable: false);
  }

  Future<List<QuestionBank>> getAll({int? materialId}) async {
    final List<Map<String, Object?>> rows = await _db.query(
      'banks',
      where: materialId == null ? null : 'material_id = ?',
      whereArgs: materialId == null ? null : <Object?>[materialId],
      orderBy: 'updated_at DESC, id DESC',
    );
    return rows.map(_fromRow).toList(growable: false);
  }

  Future<QuestionBank?> getById(int id) async {
    final List<Map<String, Object?>> rows = await _db.query(
      'banks',
      where: 'id = ?',
      whereArgs: <Object?>[id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _fromRow(rows.first);
  }

  /// Finds an existing bank in [materialId] with exactly [type], so automatic
  /// generation always reuses the single-type bank instead of mixing types.
  Future<QuestionBank?> findByMaterialAndType(
    int materialId,
    AiQuestionType type,
  ) async {
    final List<Map<String, Object?>> rows = await _db.query(
      'banks',
      where:
          "material_id = ? AND question_type = ? AND resource_kind = 'questions'",
      whereArgs: <Object?>[materialId, type.name],
      orderBy: 'id ASC',
      limit: 1,
    );
    return rows.isEmpty ? null : _fromRow(rows.first);
  }

  /// Finds (or reports null for) the flashcard collection bank of a material.
  Future<QuestionBank?> findFlashcardBank(int materialId) async {
    final List<Map<String, Object?>> rows = await _db.query(
      'banks',
      where: "material_id = ? AND resource_kind = 'flashcards'",
      whereArgs: <Object?>[materialId],
      orderBy: 'id ASC',
      limit: 1,
    );
    return rows.isEmpty ? null : _fromRow(rows.first);
  }

  /// Finds an existing bank whose trimmed title matches [title]
  /// case-insensitively. Used to warn before accidentally creating a duplicate
  /// bank from an import.
  Future<QuestionBank?> findByTitle(String title) async {
    final String wanted = title.trim().toLowerCase();
    if (wanted.isEmpty) return null;
    final List<QuestionBank> all = await getAll();
    for (final QuestionBank bank in all) {
      if (bank.title.trim().toLowerCase() == wanted) return bank;
    }
    return null;
  }

  /// Creates a bank. When [bank.materialId] is null, a material with the bank
  /// title is created in the same operation so the hierarchy invariant holds
  /// for every existing caller (manual creation, import, tests).
  Future<int> create(
    QuestionBank bank, {
    DateTime? now,
    DatabaseExecutor? executor,
  }) async {
    final DateTime stamp = now ?? DateTime.now();
    Future<int> insert(DatabaseExecutor ex) async {
      int? materialId = bank.materialId;
      materialId ??= await createMaterial(
        StudyMaterial(title: bank.title, description: bank.description),
        now: stamp,
        executor: ex,
      );
      return ex.insert('banks', <String, Object?>{
        'material_id': materialId,
        'title': bank.title.trim(),
        'description': bank.description,
        'language': bank.language,
        'question_type': bank.questionType.name,
        'resource_kind': bank.resourceKind,
        'target_count': bank.targetCount,
        'created_at': stamp.millisecondsSinceEpoch,
        'updated_at': stamp.millisecondsSinceEpoch,
      });
    }

    if (executor != null) return insert(executor);
    return _db.transaction<int>((Transaction txn) => insert(txn));
  }

  Future<void> rename(int id, String title, {DateTime? now}) async {
    await _db.update(
      'banks',
      <String, Object?>{
        'title': title.trim(),
        'updated_at': (now ?? DateTime.now()).millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
  }

  Future<void> updateQuestionType(
    int id,
    AiQuestionType type, {
    DateTime? now,
  }) async {
    await _db.update(
      'banks',
      <String, Object?>{
        'question_type': type.name,
        'updated_at': (now ?? DateTime.now()).millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
  }

  Future<void> updateTargetCount(
    int id,
    int targetCount, {
    DateTime? now,
  }) async {
    await _db.update(
      'banks',
      <String, Object?>{
        'target_count': targetCount < 0 ? 0 : targetCount,
        'updated_at': (now ?? DateTime.now()).millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
  }

  Future<void> touch(
    int id, {
    DateTime? now,
    DatabaseExecutor? executor,
  }) async {
    final DatabaseExecutor ex = executor ?? _db;
    await ex.update(
      'banks',
      <String, Object?>{
        'updated_at': (now ?? DateTime.now()).millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
  }

  /// Deletes one bank. Questions, options, statistics and attempts go with it
  /// through `ON DELETE CASCADE`; no other bank is affected.
  Future<void> delete(int id) async {
    await _db.delete('banks', where: 'id = ?', whereArgs: <Object?>[id]);
  }

  StudyMaterial _materialFromRow(Map<String, Object?> row) {
    return StudyMaterial(
      id: row['id'] as int?,
      title: (row['title'] as String?) ?? '',
      description: (row['description'] as String?) ?? '',
      sourceKind: (row['source_kind'] as String?) ?? '',
      sourceText: (row['source_text'] as String?) ?? '',
      sourceFileName: (row['source_file_name'] as String?) ?? '',
      sourceFilePath: (row['source_file_path'] as String?) ?? '',
      icon: (row['icon'] as String?) ?? '',
      createdAt: _date(row['created_at']),
      updatedAt: _date(row['updated_at']),
    );
  }

  QuestionBank _fromRow(Map<String, Object?> row) {
    return QuestionBank(
      id: row['id'] as int?,
      title: (row['title'] as String?) ?? '',
      materialId: row['material_id'] as int?,
      questionType: AiQuestionType.fromName(row['question_type'] as String?),
      resourceKind: (row['resource_kind'] as String?) ?? 'questions',
      description: (row['description'] as String?) ?? '',
      language: (row['language'] as String?) ?? 'en',
      targetCount: (row['target_count'] as int?) ?? 0,
      createdAt: _date(row['created_at']),
      updatedAt: _date(row['updated_at']),
    );
  }

  SubjectSource _sourceFromRow(Map<String, Object?> row) {
    return SubjectSource(
      id: row['id'] as int?,
      materialId: (row['material_id'] as int?) ?? 0,
      title: (row['title'] as String?) ?? '',
      kind: (row['kind'] as String?) ?? 'text',
      text: (row['text'] as String?) ?? '',
      fileName: (row['file_name'] as String?) ?? '',
      filePath: (row['file_path'] as String?) ?? '',
      createdAt: _date(row['created_at']),
      updatedAt: _date(row['updated_at']),
    );
  }

  DateTime? _date(Object? value) {
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    return null;
  }
}
