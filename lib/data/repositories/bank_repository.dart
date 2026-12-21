import 'package:sqflite/sqflite.dart';

import '../../domain/entities/bank_overview.dart';
import '../../domain/entities/question_bank.dart';
import '../database/app_database.dart';

/// Reads and writes question banks and their aggregate counters.
class BankRepository {
  BankRepository(this._appDatabase);

  final AppDatabase _appDatabase;

  Database get _db => _appDatabase.db;

  /// The underlying database, used by services that coordinate multi-repo
  /// transactions while repositories still own all SQL statements.
  Database get database => _db;

  /// Banks with question/mastery counts, newest activity first. One query, so
  /// the list does not turn into an N+1.
  Future<List<BankOverview>> overviews() async {
    final List<Map<String, Object?>> rows = await _db.rawQuery('''
      SELECT
        b.id AS id,
        b.title AS title,
        b.language AS language,
        b.updated_at AS updated_at,
        (SELECT COUNT(*) FROM questions q WHERE q.bank_id = b.id AND q.is_deleted = 0) AS total,
        (SELECT COUNT(*) FROM questions q
           JOIN question_stats s ON s.question_id = q.id
           WHERE q.bank_id = b.id AND q.is_deleted = 0 AND s.is_mastered = 1) AS mastered,
        (SELECT COUNT(*) FROM questions q
           JOIN question_stats s ON s.question_id = q.id
           WHERE q.bank_id = b.id AND q.is_deleted = 0 AND s.is_mastered = 0
             AND s.correct_attempts > 0) AS initial_mastery,
        (SELECT COUNT(*) FROM questions q
           JOIN question_stats s ON s.question_id = q.id
           WHERE q.bank_id = b.id AND q.is_deleted = 0 AND s.total_attempts > 0) AS attempted,
        (SELECT COUNT(*) FROM chapters c WHERE c.bank_id = b.id) AS chapters,
        (SELECT COUNT(*) FROM lectures l
           JOIN chapters c ON c.id = l.chapter_id
           WHERE c.bank_id = b.id) AS lectures
      FROM banks b
      ORDER BY b.updated_at DESC, b.id DESC
    ''');

    return rows.map((Map<String, Object?> row) {
      return BankOverview(
        bankId: row['id'] as int,
        title: (row['title'] as String?) ?? '',
        language: (row['language'] as String?) ?? 'en',
        totalQuestions: (row['total'] as int?) ?? 0,
        masteredQuestions: (row['mastered'] as int?) ?? 0,
        initialMasteryQuestions: (row['initial_mastery'] as int?) ?? 0,
        attemptedQuestions: (row['attempted'] as int?) ?? 0,
        chapterCount: (row['chapters'] as int?) ?? 0,
        lectureCount: (row['lectures'] as int?) ?? 0,
        updatedAt: DateTime.fromMillisecondsSinceEpoch(
          (row['updated_at'] as int?) ?? 0,
        ),
      );
    }).toList(growable: false);
  }

  Future<List<QuestionBank>> getAll() async {
    final List<Map<String, Object?>> rows = await _db.query(
      'banks',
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

  Future<int> create(
    QuestionBank bank, {
    DateTime? now,
    DatabaseExecutor? executor,
  }) async {
    final DatabaseExecutor ex = executor ?? _db;
    final DateTime stamp = now ?? DateTime.now();
    final int id = await ex.insert('banks', <String, Object?>{
      'title': bank.title.trim(),
      'description': bank.description,
      'language': bank.language,
      'created_at': stamp.millisecondsSinceEpoch,
      'updated_at': stamp.millisecondsSinceEpoch,
    });
    return id;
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

  QuestionBank _fromRow(Map<String, Object?> row) {
    return QuestionBank(
      id: row['id'] as int?,
      title: (row['title'] as String?) ?? '',
      description: (row['description'] as String?) ?? '',
      language: (row['language'] as String?) ?? 'en',
      createdAt: _date(row['created_at']),
      updatedAt: _date(row['updated_at']),
    );
  }

  DateTime? _date(Object? value) {
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    return null;
  }
}
