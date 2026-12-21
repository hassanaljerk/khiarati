import 'package:sqflite/sqflite.dart';

import '../../domain/entities/note.dart';
import '../database/app_database.dart';

/// Persistent notes and question bookmarks. Neither stores progress: notes are
/// the student's own text and bookmarks are a pure flag on a question.
class StudyToolsRepository {
  StudyToolsRepository(this._appDatabase);

  final AppDatabase _appDatabase;

  Database get _db => _appDatabase.db;

  Future<List<Note>> notesForBank(int bankId) async {
    final List<Map<String, Object?>> rows = await _db.query(
      'notes',
      where: 'bank_id = ?',
      whereArgs: <Object?>[bankId],
      orderBy: 'updated_at DESC, id DESC',
    );
    return rows.map(_noteFromRow).toList(growable: false);
  }

  /// Every note across all subjects with its subject title.
  Future<List<NoteView>> allNotes() async {
    final List<Map<String, Object?>> rows = await _db.rawQuery('''
      SELECT n.*, b.title AS bank_title
      FROM notes n
      JOIN banks b ON b.id = n.bank_id
      ORDER BY n.updated_at DESC, n.id DESC
    ''');
    return rows
        .map(
          (Map<String, Object?> row) => NoteView(
            note: _noteFromRow(row),
            bankTitle: (row['bank_title'] as String?) ?? '',
          ),
        )
        .toList(growable: false);
  }

  Future<int> createNote(Note note, {DateTime? now}) async {
    final DateTime stamp = now ?? DateTime.now();
    return _db.insert('notes', <String, Object?>{
      'bank_id': note.bankId,
      'lecture_id': note.lectureId,
      'chapter_id': note.chapterId,
      'question_id': note.questionId,
      'title': note.title.trim(),
      'body': note.body.trim(),
      'created_at': stamp.millisecondsSinceEpoch,
      'updated_at': stamp.millisecondsSinceEpoch,
    });
  }

  Future<void> updateNote(
    int id, {
    required String title,
    required String body,
    int? lectureId,
    bool clearLecture = false,
    int? chapterId,
    int? questionId,
    DateTime? now,
  }) async {
    await _db.update(
      'notes',
      <String, Object?>{
        'title': title.trim(),
        'body': body.trim(),
        if (clearLecture) 'lecture_id': null,
        if (lectureId != null) 'lecture_id': lectureId,
        if (chapterId != null) 'chapter_id': chapterId,
        if (questionId != null) 'question_id': questionId,
        'updated_at': (now ?? DateTime.now()).millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
  }

  Future<void> deleteNote(int id) async {
    await _db.delete('notes', where: 'id = ?', whereArgs: <Object?>[id]);
  }

  /// Ids of every bookmarked question belonging to [bankId].
  Future<Set<int>> bookmarkedIdsForBank(int bankId) async {
    final List<Map<String, Object?>> rows = await _db.rawQuery(
      '''
      SELECT bm.question_id AS question_id
      FROM bookmarks bm
      JOIN questions q ON q.id = bm.question_id
      WHERE q.bank_id = ? AND q.is_deleted = 0
    ''',
      <Object?>[bankId],
    );
    return <int>{
      for (final Map<String, Object?> row in rows) row['question_id'] as int,
    };
  }

  Future<Set<int>> allBookmarkedIds() async {
    final List<Map<String, Object?>> rows = await _db.rawQuery(
      '''
      SELECT bm.question_id AS question_id
      FROM bookmarks bm
      JOIN questions q ON q.id = bm.question_id AND q.is_deleted = 0
    ''',
    );
    return <int>{
      for (final Map<String, Object?> row in rows) row['question_id'] as int,
    };
  }

  Future<bool> toggleBookmark(int questionId, {DateTime? now}) async {
    final List<Map<String, Object?>> rows = await _db.query(
      'bookmarks',
      where: 'question_id = ?',
      whereArgs: <Object?>[questionId],
      limit: 1,
    );
    if (rows.isNotEmpty) {
      await _db.delete(
        'bookmarks',
        where: 'question_id = ?',
        whereArgs: <Object?>[questionId],
      );
      return false;
    }
    await _db.insert('bookmarks', <String, Object?>{
      'question_id': questionId,
      'created_at': (now ?? DateTime.now()).millisecondsSinceEpoch,
    });
    return true;
  }

  Note _noteFromRow(Map<String, Object?> row) {
    return Note(
      id: row['id'] as int?,
      bankId: row['bank_id'] as int,
      lectureId: row['lecture_id'] as int?,
      chapterId: row['chapter_id'] as int?,
      questionId: row['question_id'] as int?,
      title: (row['title'] as String?) ?? '',
      body: (row['body'] as String?) ?? '',
      createdAt: _date(row['created_at']),
      updatedAt: _date(row['updated_at']),
    );
  }

  DateTime? _date(Object? value) {
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    return null;
  }
}
