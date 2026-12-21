import 'package:sqflite/sqflite.dart';

import '../../domain/entities/question.dart';
import '../../domain/entities/question_difficulty.dart';
import '../database/app_database.dart';

/// Reads and writes questions and their options.
///
/// Updates always modify the existing row in place and only replace its option
/// rows, so the learning history keyed on the question id is preserved.
class QuestionRepository {
  QuestionRepository(this._appDatabase);

  final AppDatabase _appDatabase;

  Database get _db => _appDatabase.db;

  Future<List<Question>> getByBank(int bankId) async {
    final List<Map<String, Object?>> questionRows = await _db.query(
      'questions',
      where: 'bank_id = ?',
      whereArgs: <Object?>[bankId],
      orderBy: 'id ASC',
    );
    if (questionRows.isEmpty) return const <Question>[];

    final List<Map<String, Object?>> optionRows = await _db.rawQuery(
      '''
      SELECT o.question_id, o.position, o.text
      FROM options o
      JOIN questions q ON q.id = o.question_id
      WHERE q.bank_id = ?
      ORDER BY o.question_id ASC, o.position ASC
    ''',
      <Object?>[bankId],
    );

    final Map<int, List<QuestionOption>> optionsByQuestion =
        <int, List<QuestionOption>>{};
    for (final Map<String, Object?> row in optionRows) {
      final int questionId = row['question_id'] as int;
      optionsByQuestion.putIfAbsent(questionId, () => <QuestionOption>[]).add(
            QuestionOption(
              questionId: questionId,
              position: (row['position'] as int?) ?? 0,
              text: (row['text'] as String?) ?? '',
            ),
          );
    }

    return questionRows
        .map(
          (Map<String, Object?> row) => _fromRow(
            row,
            optionsByQuestion[row['id'] as int] ?? const <QuestionOption>[],
          ),
        )
        .toList(growable: false);
  }

  Future<Question?> getById(int id) async {
    final List<Map<String, Object?>> rows = await _db.query(
      'questions',
      where: 'id = ?',
      whereArgs: <Object?>[id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final List<Map<String, Object?>> optionRows = await _db.query(
      'options',
      where: 'question_id = ?',
      whereArgs: <Object?>[id],
      orderBy: 'position ASC',
    );
    final List<QuestionOption> options = optionRows
        .map(
          (Map<String, Object?> row) => QuestionOption(
            id: row['id'] as int?,
            questionId: id,
            position: (row['position'] as int?) ?? 0,
            text: (row['text'] as String?) ?? '',
          ),
        )
        .toList(growable: false);
    return _fromRow(rows.first, options);
  }

  /// Assigns questions to a lecture (or clears the assignment with null).
  /// Purely organizational: ids, content and learning history are untouched.
  Future<void> assignLecture(Iterable<int> questionIds, int? lectureId) async {
    final List<int> ids = questionIds.toList(growable: false);
    if (ids.isEmpty) return;
    final String placeholders = List<String>.filled(ids.length, '?').join(',');
    await _db.update(
      'questions',
      <String, Object?>{
        'lecture_id': lectureId,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id IN ($placeholders)',
      whereArgs: <Object?>[...ids],
    );
  }

  Future<int> countByBank(int bankId) async {
    final List<Map<String, Object?>> rows = await _db.rawQuery(
      'SELECT COUNT(*) AS c FROM questions WHERE bank_id = ?',
      <Object?>[bankId],
    );
    return (rows.first['c'] as int?) ?? 0;
  }

  /// Inserts a question and its options. Pass [executor] to participate in a
  /// larger transaction (the import commit).
  Future<int> insert(
    Question question, {
    DatabaseExecutor? executor,
    DateTime? now,
  }) async {
    final DatabaseExecutor ex = executor ?? _db;
    final int stamp = (now ?? DateTime.now()).millisecondsSinceEpoch;
    final int id = await ex.insert('questions', <String, Object?>{
      'bank_id': question.bankId,
      'external_id': question.externalId,
      'text': question.text,
      'correct_index': question.correctAnswerIndex,
      'explanation': question.explanation,
      'topic': question.topic,
      'difficulty': question.difficulty.name,
      'lecture_id': question.lectureId,
      'created_at': stamp,
      'updated_at': stamp,
    });
    await _insertOptions(ex, id, question.options);
    return id;
  }

  /// Replaces the content of an existing question while keeping its row id.
  /// Learning history is untouched; the caller decides whether a significant
  /// change should revoke mastery.
  Future<void> updateContent(
    Question question, {
    DatabaseExecutor? executor,
    DateTime? now,
  }) async {
    final DatabaseExecutor ex = executor ?? _db;
    final int? id = question.id;
    if (id == null) {
      throw ArgumentError('updateContent requires a persisted question id');
    }
    await ex.update(
      'questions',
      <String, Object?>{
        'text': question.text,
        'correct_index': question.correctAnswerIndex,
        'explanation': question.explanation,
        'topic': question.topic,
        'difficulty': question.difficulty.name,
        'lecture_id': question.lectureId,
        'updated_at': (now ?? DateTime.now()).millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
    await ex.delete(
      'options',
      where: 'question_id = ?',
      whereArgs: <Object?>[id],
    );
    await _insertOptions(ex, id, question.options);
  }

  Future<void> _insertOptions(
    DatabaseExecutor ex,
    int questionId,
    List<QuestionOption> options,
  ) async {
    final Batch batch = ex.batch();
    for (int i = 0; i < options.length; i++) {
      batch.insert('options', <String, Object?>{
        'question_id': questionId,
        'position': i,
        'text': options[i].text,
      });
    }
    await batch.commit(noResult: true);
  }

  Question _fromRow(Map<String, Object?> row, List<QuestionOption> options) {
    return Question(
      id: row['id'] as int?,
      bankId: row['bank_id'] as int,
      externalId: (row['external_id'] as String?) ?? '',
      text: (row['text'] as String?) ?? '',
      options: options,
      correctAnswerIndex: _correctIndex(row),
      explanation: (row['explanation'] as String?) ?? '',
      topic: (row['topic'] as String?) ?? '',
      difficulty: QuestionDifficulty.fromName(row['difficulty'] as String?),
      lectureId: row['lecture_id'] as int?,
      createdAt: _date(row['created_at']),
      updatedAt: _date(row['updated_at']),
    );
  }

  int _correctIndex(Map<String, Object?> row) =>
      (row['correct_index'] as int?) ?? 0;

  DateTime? _date(Object? value) {
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    return null;
  }
}
