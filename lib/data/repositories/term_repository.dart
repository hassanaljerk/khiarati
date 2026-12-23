import 'package:sqflite/sqflite.dart';

import '../../domain/entities/term.dart';
import '../database/app_database.dart';

/// Reads and writes bilingual terminology entries. Terms are content only and
/// never touch learning history.
class TermRepository {
  TermRepository(this._appDatabase);

  final AppDatabase _appDatabase;

  Database get _db => _appDatabase.db;

  Future<List<Term>> termsForBank(int bankId) async {
    final List<Map<String, Object?>> rows = await _db.query(
      'terms',
      where: 'bank_id = ?',
      whereArgs: <Object?>[bankId],
      orderBy: 'id ASC',
    );
    return rows.map(_fromRow).toList(growable: false);
  }

  Future<List<TermView>> allTerms() async {
    final List<Map<String, Object?>> rows = await _db.rawQuery('''
      SELECT t.*, b.title AS bank_title
      FROM terms t
      JOIN banks b ON b.id = t.bank_id
      ORDER BY t.bank_id ASC, t.id ASC
    ''');
    return rows
        .map(
          (Map<String, Object?> row) => TermView(
            term: _fromRow(row),
            bankTitle: (row['bank_title'] as String?) ?? '',
          ),
        )
        .toList(growable: false);
  }

  Future<List<Term>> termsForLecture(int lectureId) async {
    final List<Map<String, Object?>> rows = await _db.query(
      'terms',
      where: 'lecture_id = ?',
      whereArgs: <Object?>[lectureId],
      orderBy: 'id ASC',
    );
    return rows.map(_fromRow).toList(growable: false);
  }

  Future<int> createTerm(
    Term term, {
    DateTime? now,
    DatabaseExecutor? executor,
  }) async {
    final DatabaseExecutor ex = executor ?? _db;
    final DateTime stamp = now ?? DateTime.now();
    return ex.insert('terms', <String, Object?>{
      'bank_id': term.bankId,
      'lecture_id': term.lectureId,
      'term_ar': term.termAr.trim(),
      'term_en': term.termEn.trim(),
      'note': term.note.trim(),
      'created_at': stamp.millisecondsSinceEpoch,
      'updated_at': stamp.millisecondsSinceEpoch,
    });
  }

  Future<void> updateTerm(
    int id, {
    required String termAr,
    required String termEn,
    String note = '',
    int? lectureId,
    bool clearLecture = false,
    DateTime? now,
  }) async {
    await _db.update(
      'terms',
      <String, Object?>{
        'term_ar': termAr.trim(),
        'term_en': termEn.trim(),
        'note': note.trim(),
        if (clearLecture) 'lecture_id': null,
        if (lectureId != null) 'lecture_id': lectureId,
        'updated_at': (now ?? DateTime.now()).millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
  }

  Future<void> deleteTerm(int id) async {
    await _db.delete('terms', where: 'id = ?', whereArgs: <Object?>[id]);
  }

  /// Total term count for a subject plus counts grouped by lecture id.
  Future<({int total, Map<int, int> byLecture})> termCountsForBank(
    int bankId,
  ) async {
    final List<Map<String, Object?>> rows = await _db.rawQuery(
      '''
      SELECT lecture_id, COUNT(*) AS c
      FROM terms
      WHERE bank_id = ?
      GROUP BY lecture_id
    ''',
      <Object?>[bankId],
    );
    int total = 0;
    final Map<int, int> byLecture = <int, int>{};
    for (final Map<String, Object?> row in rows) {
      final int count = (row['c'] as int?) ?? 0;
      total += count;
      final int? lectureId = row['lecture_id'] as int?;
      if (lectureId != null) byLecture[lectureId] = count;
    }
    return (total: total, byLecture: byLecture);
  }

  Term _fromRow(Map<String, Object?> row) {
    return Term(
      id: row['id'] as int?,
      bankId: row['bank_id'] as int,
      lectureId: row['lecture_id'] as int?,
      termAr: (row['term_ar'] as String?) ?? '',
      termEn: (row['term_en'] as String?) ?? '',
      note: (row['note'] as String?) ?? '',
      createdAt: _date(row['created_at']),
      updatedAt: _date(row['updated_at']),
    );
  }

  DateTime? _date(Object? value) {
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    return null;
  }
}
