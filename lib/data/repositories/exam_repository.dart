import 'package:sqflite/sqflite.dart';

import '../../domain/entities/exam_record.dart';
import '../database/app_database.dart';

/// Persists timed-exam attempts independently from learning history.
class ExamRepository {
  ExamRepository(this._appDatabase);

  final AppDatabase _appDatabase;

  Database get _db => _appDatabase.db;

  Future<int> saveExam({
    required ExamRecord exam,
    required List<ExamQuestionRecord> questions,
  }) {
    return _db.transaction<int>((Transaction txn) async {
      final int examId = await txn.insert('exams', <String, Object?>{
        'bank_id': exam.bankId,
        'bank_title': exam.bankTitle,
        'subject_scope': exam.subjectScope,
        'total_questions': exam.totalQuestions,
        'correct_count': exam.correctCount,
        'answered_count': exam.answeredCount,
        'duration_seconds': exam.durationSeconds,
        'started_at': exam.startedAt.millisecondsSinceEpoch,
        'finished_at': exam.finishedAt.millisecondsSinceEpoch,
      });
      final Batch batch = txn.batch();
      for (final ExamQuestionRecord q in questions) {
        batch.insert('exam_questions', <String, Object?>{
          'exam_id': examId,
          'question_id': q.questionId,
          'question_text': q.questionText,
          'topic': q.topic,
          'selected_index': q.selectedIndex,
          'correct_index': q.correctIndex,
          'is_correct': q.isCorrect ? 1 : 0,
          'position': q.position,
        });
      }
      await batch.commit(noResult: true);
      return examId;
    });
  }

  Future<List<ExamRecord>> recentExams({int? bankId, int limit = 10}) async {
    final List<Map<String, Object?>> rows = await _db.query(
      'exams',
      where: bankId == null ? null : 'bank_id = ?',
      whereArgs: bankId == null ? null : <Object?>[bankId],
      orderBy: 'finished_at DESC, id DESC',
      limit: limit,
    );
    return rows.map(_fromRow).toList(growable: false);
  }

  Future<List<ExamQuestionRecord>> questionsForExam(int examId) async {
    final List<Map<String, Object?>> rows = await _db.query(
      'exam_questions',
      where: 'exam_id = ?',
      whereArgs: <Object?>[examId],
      orderBy: 'position ASC, id ASC',
    );
    return rows
        .map(
          (Map<String, Object?> row) => ExamQuestionRecord(
            questionId: row['question_id'] as int?,
            questionText: (row['question_text'] as String?) ?? '',
            topic: (row['topic'] as String?) ?? '',
            selectedIndex: row['selected_index'] as int?,
            correctIndex: (row['correct_index'] as int?) ?? 0,
            isCorrect: ((row['is_correct'] as int?) ?? 0) == 1,
            position: (row['position'] as int?) ?? 0,
          ),
        )
        .toList(growable: false);
  }

  ExamRecord _fromRow(Map<String, Object?> row) {
    return ExamRecord(
      id: row['id'] as int?,
      bankId: row['bank_id'] as int?,
      bankTitle: (row['bank_title'] as String?) ?? '',
      subjectScope: (row['subject_scope'] as String?) ?? '',
      totalQuestions: (row['total_questions'] as int?) ?? 0,
      correctCount: (row['correct_count'] as int?) ?? 0,
      answeredCount: (row['answered_count'] as int?) ?? 0,
      durationSeconds: (row['duration_seconds'] as int?) ?? 0,
      startedAt: DateTime.fromMillisecondsSinceEpoch(
        (row['started_at'] as int?) ?? 0,
      ),
      finishedAt: DateTime.fromMillisecondsSinceEpoch(
        (row['finished_at'] as int?) ?? 0,
      ),
    );
  }
}
