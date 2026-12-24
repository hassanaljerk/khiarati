import 'package:sqflite/sqflite.dart';

import '../../domain/entities/attempt.dart';
import '../../domain/entities/question_stats.dart';
import '../../domain/services/learning_engine.dart';
import '../database/app_database.dart';

/// Transactional access to learning history.
///
/// Every answer is written as an append-only attempt *and* folded into the
/// aggregate statistics in a single transaction, so an interrupted write can
/// never leave the two disagreeing.
class LearningRepository {
  LearningRepository(
    this._appDatabase, {
    LearningEngine engine = const LearningEngine(),
  }) : _engine = engine;

  final AppDatabase _appDatabase;
  final LearningEngine _engine;

  Database get _db => _appDatabase.db;

  /// All histories for every question in a bank, keyed by question id.
  Future<Map<int, QuestionStats>> statsForBank(int bankId) async {
    final List<Map<String, Object?>> rows = await _db.rawQuery(
      '''
      SELECT s.*
      FROM question_stats s
      JOIN questions q ON q.id = s.question_id
      WHERE q.bank_id = ? AND q.is_deleted = 0
    ''',
      <Object?>[bankId],
    );
    final Map<int, QuestionStats> result = <int, QuestionStats>{};
    for (final Map<String, Object?> row in rows) {
      result[row['question_id'] as int] = _fromRow(row);
    }
    return result;
  }

  Future<QuestionStats?> statsForQuestion(int questionId) async {
    final List<Map<String, Object?>> rows = await _db.query(
      'question_stats',
      where: 'question_id = ?',
      whereArgs: <Object?>[questionId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _fromRow(rows.first);
  }

  Future<List<Attempt>> attemptsForQuestion(int questionId) async {
    final List<Map<String, Object?>> rows = await _db.query(
      'attempts',
      where: 'question_id = ?',
      whereArgs: <Object?>[questionId],
      orderBy: 'attempted_at ASC',
    );
    return rows
        .map(
          (Map<String, Object?> row) => Attempt(
            id: row['id'] as int?,
            questionId: row['question_id'] as int,
            selectedIndex: (row['selected_index'] as int?) ?? 0,
            isCorrect: ((row['is_correct'] as int?) ?? 0) == 1,
            attemptedAt: DateTime.fromMillisecondsSinceEpoch(
              (row['attempted_at'] as int?) ?? 0,
            ),
          ),
        )
        .toList(growable: false);
  }

  /// Applies one answer atomically: reads the current history, advances it with
  /// the pure [LearningEngine], appends the attempt and stores the new history.
  Future<QuestionStats> recordAnswer({
    required int questionId,
    required int selectedIndex,
    required bool correct,
    required DateTime now,
    required int masteryThreshold,
  }) {
    return _db.transaction<QuestionStats>((Transaction txn) async {
      final List<Map<String, Object?>> rows = await txn.query(
        'question_stats',
        where: 'question_id = ?',
        whereArgs: <Object?>[questionId],
        limit: 1,
      );
      final QuestionStats? current = rows.isEmpty ? null : _fromRow(rows.first);
      final QuestionStats updated = _engine.applyAnswer(
        stats: current,
        questionId: questionId,
        correct: correct,
        selectedIndex: selectedIndex,
        now: now,
        masteryThreshold: masteryThreshold,
      );

      // question_stats has no child rows, so replace is safe and keeps the
      // primary key at question_id.
      await txn.insert(
        'question_stats',
        _toRow(updated),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await txn.insert('attempts', <String, Object?>{
        'question_id': questionId,
        'selected_index': selectedIndex,
        'is_correct': correct ? 1 : 0,
        'attempted_at': now.millisecondsSinceEpoch,
      });
      return updated;
    });
  }

  /// Re-evaluates mastery after the threshold changed. Counts, streaks and
  /// attempts are untouched; only the mastered flag may be promoted or revoked.
  Future<void> reevaluateMastery(int masteryThreshold) async {
    await _db.transaction((Transaction txn) async {
      final List<Map<String, Object?>> rows = await txn.query('question_stats');
      for (final Map<String, Object?> row in rows) {
        final QuestionStats stats = _fromRow(row);
        final QuestionStats updated = _engine.reevaluateMastery(
          stats,
          masteryThreshold,
        );
        // copyWith collapses null-safe fields, so compare the flag directly.
        if (updated.isMastered != stats.isMastered) {
          await txn.update(
            'question_stats',
            <String, Object?>{
              'is_mastered': updated.isMastered ? 1 : 0,
            },
            where: 'question_id = ?',
            whereArgs: <Object?>[stats.questionId],
          );
        }
      }
    });
  }

  QuestionStats _fromRow(Map<String, Object?> row) {
    return QuestionStats(
      questionId: row['question_id'] as int,
      totalAttempts: (row['total_attempts'] as int?) ?? 0,
      correctAttempts: (row['correct_attempts'] as int?) ?? 0,
      incorrectAttempts: (row['incorrect_attempts'] as int?) ?? 0,
      consecutiveCorrect: (row['consecutive_correct'] as int?) ?? 0,
      consecutiveIncorrect: (row['consecutive_incorrect'] as int?) ?? 0,
      isMastered: ((row['is_mastered'] as int?) ?? 0) == 1,
      lastAttemptedAt: _date(row['last_attempted_at']),
      lastSelectedIndex: row['last_selected_index'] as int?,
      firstAttemptedAt: _date(row['first_attempted_at']),
    );
  }

  Map<String, Object?> _toRow(QuestionStats stats) {
    return <String, Object?>{
      'question_id': stats.questionId,
      'total_attempts': stats.totalAttempts,
      'correct_attempts': stats.correctAttempts,
      'incorrect_attempts': stats.incorrectAttempts,
      'consecutive_correct': stats.consecutiveCorrect,
      'consecutive_incorrect': stats.consecutiveIncorrect,
      'is_mastered': stats.isMastered ? 1 : 0,
      'last_attempted_at': stats.lastAttemptedAt?.millisecondsSinceEpoch,
      'last_selected_index': stats.lastSelectedIndex,
      'first_attempted_at': stats.firstAttemptedAt?.millisecondsSinceEpoch,
    };
  }

  DateTime? _date(Object? value) {
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    return null;
  }
}
