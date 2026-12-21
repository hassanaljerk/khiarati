import 'package:sqflite/sqflite.dart';

import '../../domain/entities/curriculum.dart';
import '../../domain/entities/progress_breakdown.dart';
import '../../domain/entities/question.dart';
import '../../domain/entities/question_stats.dart';
import '../database/app_database.dart';
import 'learning_repository.dart';
import 'question_repository.dart';

/// Reads and writes the subject > chapter > lecture hierarchy.
///
/// Chapters and lectures are additive organizational tables; questions are
/// linked through `questions.lecture_id`. Progress is never copied onto a
/// chapter or lecture — it is always derived from the shared per-question
/// learning history, exactly like study groups.
class CurriculumRepository {
  CurriculumRepository(
    this._appDatabase,
    this._questions,
    this._learning,
  );

  final AppDatabase _appDatabase;
  final QuestionRepository _questions;
  final LearningRepository _learning;

  Database get _db => _appDatabase.db;

  Future<List<Chapter>> chaptersForBank(int bankId) async {
    final List<Map<String, Object?>> rows = await _db.query(
      'chapters',
      where: 'bank_id = ?',
      whereArgs: <Object?>[bankId],
      orderBy: 'position ASC, id ASC',
    );
    return rows.map(_chapterFromRow).toList(growable: false);
  }

  Future<Chapter?> chapterById(int id) async {
    final List<Map<String, Object?>> rows = await _db.query(
      'chapters',
      where: 'id = ?',
      whereArgs: <Object?>[id],
      limit: 1,
    );
    return rows.isEmpty ? null : _chapterFromRow(rows.first);
  }

  Future<int> createChapter(
    int bankId,
    String title, {
    String description = '',
    DateTime? now,
    DatabaseExecutor? executor,
  }) async {
    final DatabaseExecutor ex = executor ?? _db;
    final DateTime stamp = now ?? DateTime.now();
    final List<Map<String, Object?>> maxRows = await ex.rawQuery(
      'SELECT COALESCE(MAX(position), -1) AS p FROM chapters WHERE bank_id = ?',
      <Object?>[bankId],
    );
    final int position = ((maxRows.first['p'] as int?) ?? -1) + 1;
    return ex.insert('chapters', <String, Object?>{
      'bank_id': bankId,
      'title': title.trim(),
      'description': description.trim(),
      'position': position,
      'created_at': stamp.millisecondsSinceEpoch,
      'updated_at': stamp.millisecondsSinceEpoch,
    });
  }

  Future<void> updateChapter(
    int id, {
    String? title,
    String? description,
  }) async {
    await _db.update(
      'chapters',
      <String, Object?>{
        if (title != null) 'title': title.trim(),
        if (description != null) 'description': description.trim(),
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
  }

  /// Deletes a chapter and its lectures. Questions inside those lectures stay
  /// in the subject (lecture_id becomes NULL via ON DELETE SET NULL) with their
  /// complete learning history intact.
  Future<void> deleteChapter(int id) async {
    await _db.delete('chapters', where: 'id = ?', whereArgs: <Object?>[id]);
  }

  Future<List<Lecture>> lecturesForChapter(int chapterId) async {
    final List<Map<String, Object?>> rows = await _db.query(
      'lectures',
      where: 'chapter_id = ?',
      whereArgs: <Object?>[chapterId],
      orderBy: 'position ASC, id ASC',
    );
    return rows.map(_lectureFromRow).toList(growable: false);
  }

  Future<List<Lecture>> lecturesForBank(int bankId) async {
    final List<Map<String, Object?>> rows = await _db.rawQuery(
      '''
      SELECT l.*
      FROM lectures l
      JOIN chapters c ON c.id = l.chapter_id
      WHERE c.bank_id = ?
      ORDER BY c.position ASC, c.id ASC, l.position ASC, l.id ASC
    ''',
      <Object?>[bankId],
    );
    return rows.map(_lectureFromRow).toList(growable: false);
  }

  Future<Lecture?> lectureById(int id) async {
    final List<Map<String, Object?>> rows = await _db.query(
      'lectures',
      where: 'id = ?',
      whereArgs: <Object?>[id],
      limit: 1,
    );
    return rows.isEmpty ? null : _lectureFromRow(rows.first);
  }

  Future<int> createLecture(
    int chapterId,
    String title, {
    String description = '',
    DateTime? now,
    DatabaseExecutor? executor,
  }) async {
    final DatabaseExecutor ex = executor ?? _db;
    final DateTime stamp = now ?? DateTime.now();
    final List<Map<String, Object?>> maxRows = await ex.rawQuery(
      'SELECT COALESCE(MAX(position), -1) AS p FROM lectures '
      'WHERE chapter_id = ?',
      <Object?>[chapterId],
    );
    final int position = ((maxRows.first['p'] as int?) ?? -1) + 1;
    return ex.insert('lectures', <String, Object?>{
      'chapter_id': chapterId,
      'title': title.trim(),
      'description': description.trim(),
      'position': position,
      'created_at': stamp.millisecondsSinceEpoch,
      'updated_at': stamp.millisecondsSinceEpoch,
    });
  }

  Future<void> updateLecture(
    int id, {
    String? title,
    String? description,
    int? chapterId,
  }) async {
    await _db.update(
      'lectures',
      <String, Object?>{
        if (title != null) 'title': title.trim(),
        if (description != null) 'description': description.trim(),
        if (chapterId != null) 'chapter_id': chapterId,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
  }

  /// Deletes a lecture. Its questions remain in the subject with lecture_id
  /// cleared and keep all learning history.
  Future<void> deleteLecture(int id) async {
    await _db.delete('lectures', where: 'id = ?', whereArgs: <Object?>[id]);
  }

  /// Assigns [questionIds] to [lectureId] (or clears with null), refusing
  /// questions that belong to a different subject than the lecture.
  Future<void> assignQuestionsToLecture(
    Iterable<int> questionIds,
    int? lectureId,
  ) async {
    final List<int> ids = questionIds.toList(growable: false);
    if (ids.isEmpty) return;
    if (lectureId != null) {
      final Lecture? lecture = await lectureById(lectureId);
      if (lecture == null) {
        throw ArgumentError('Unknown lecture $lectureId');
      }
      final Chapter? chapter = await chapterById(lecture.chapterId);
      if (chapter == null) {
        throw ArgumentError('Lecture $lectureId has no chapter');
      }
      final List<Question> bankQuestions =
          await _questions.getByBank(chapter.bankId);
      final Set<int> bankIds = <int>{
        for (final Question q in bankQuestions)
          if (q.id != null) q.id!,
      };
      for (final int id in ids) {
        if (!bankIds.contains(id)) {
          throw ArgumentError(
              'Question $id is not in subject ${chapter.bankId}');
        }
      }
    }
    await _questions.assignLecture(ids, lectureId);
  }

  Future<List<int>> lectureQuestionIds(int lectureId) async {
    final List<Map<String, Object?>> rows = await _db.query(
      'questions',
      columns: <String>['id'],
      where: 'lecture_id = ?',
      whereArgs: <Object?>[lectureId],
      orderBy: 'id ASC',
    );
    return rows
        .map((Map<String, Object?> row) => row['id'] as int)
        .toList(growable: false);
  }

  /// Builds the complete chapter > lecture tree with live progress computed
  /// from the shared question history. [termCountsByLecture] maps lecture id to
  /// its terminology count when terminology is available.
  Future<SubjectCurriculum> curriculumForBank(
    int bankId, {
    Map<int, int> termCountsByLecture = const <int, int>{},
    int termCount = 0,
  }) async {
    final List<Chapter> chapters = await chaptersForBank(bankId);
    final List<Lecture> lectures = await lecturesForBank(bankId);
    final List<Question> questions = await _questions.getByBank(bankId);
    final Map<int, QuestionStats> stats = await _learning.statsForBank(bankId);

    final Map<int, List<Lecture>> lecturesByChapter = <int, List<Lecture>>{};
    for (final Lecture lecture in lectures) {
      lecturesByChapter
          .putIfAbsent(lecture.chapterId, () => <Lecture>[])
          .add(lecture);
    }

    final Map<int, List<Question>> questionsByLecture = <int, List<Question>>{};
    final List<int> unassigned = <int>[];
    for (final Question question in questions) {
      final int? lectureId = question.lectureId;
      if (lectureId == null) {
        if (question.id != null) unassigned.add(question.id!);
        continue;
      }
      questionsByLecture
          .putIfAbsent(lectureId, () => <Question>[])
          .add(question);
    }

    List<int> idsOf(Iterable<Question> list) => <int>[
          for (final Question q in list)
            if (q.id != null) q.id!,
        ];

    ProgressBreakdown breakdownFor(Iterable<Question> list) {
      int mastered = 0;
      int initial = 0;
      for (final Question q in list) {
        final QuestionStats? s = q.id == null ? null : stats[q.id];
        if (s == null) continue;
        if (s.isMastered) {
          mastered++;
        } else if (s.correctAttempts > 0) {
          initial++;
        }
      }
      return ProgressBreakdown.fromCounts(
        total: list.length,
        mastered: mastered,
        initialMastery: initial,
      );
    }

    final List<ChapterSummary> chapterSummaries = <ChapterSummary>[];
    for (final Chapter chapter in chapters) {
      final List<LectureSummary> lectureSummaries = <LectureSummary>[];
      final List<Question> chapterQuestions = <Question>[];
      int chapterTerms = 0;
      for (final Lecture lecture
          in lecturesByChapter[chapter.id] ?? const <Lecture>[]) {
        final List<Question> lectureQuestions =
            questionsByLecture[lecture.id] ?? const <Question>[];
        chapterQuestions.addAll(lectureQuestions);
        chapterTerms += termCountsByLecture[lecture.id] ?? 0;
        lectureSummaries.add(
          LectureSummary(
            lecture: lecture,
            questionIds: idsOf(lectureQuestions),
            questionCount: lectureQuestions.length,
            termCount: termCountsByLecture[lecture.id] ?? 0,
            progressBreakdown: breakdownFor(lectureQuestions),
          ),
        );
      }
      chapterSummaries.add(
        ChapterSummary(
          chapter: chapter,
          lectures: lectureSummaries,
          questionIds: idsOf(chapterQuestions),
          questionCount: chapterQuestions.length,
          termCount: chapterTerms,
          progressBreakdown: breakdownFor(chapterQuestions),
        ),
      );
    }

    return SubjectCurriculum(
      bankId: bankId,
      chapters: chapterSummaries,
      unassignedQuestionIds: unassigned,
      totalQuestions: questions.length,
      termCount: termCount,
      progressBreakdown: breakdownFor(questions),
    );
  }

  Chapter _chapterFromRow(Map<String, Object?> row) {
    return Chapter(
      id: row['id'] as int?,
      bankId: row['bank_id'] as int,
      title: (row['title'] as String?) ?? '',
      description: (row['description'] as String?) ?? '',
      position: (row['position'] as int?) ?? 0,
      createdAt: _date(row['created_at']),
      updatedAt: _date(row['updated_at']),
    );
  }

  Lecture _lectureFromRow(Map<String, Object?> row) {
    return Lecture(
      id: row['id'] as int?,
      chapterId: row['chapter_id'] as int,
      title: (row['title'] as String?) ?? '',
      description: (row['description'] as String?) ?? '',
      position: (row['position'] as int?) ?? 0,
      createdAt: _date(row['created_at']),
      updatedAt: _date(row['updated_at']),
    );
  }

  DateTime? _date(Object? value) {
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    return null;
  }
}
