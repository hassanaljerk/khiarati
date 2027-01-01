import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../../domain/entities/attempt.dart';
import '../../domain/entities/question.dart';
import '../../domain/entities/question_difficulty.dart';
import '../../domain/entities/question_type.dart';
import '../../domain/services/option_history_mapper.dart';
import '../database/app_database.dart';

/// Explicit result of a generation-time question insertion. A database-level
/// dedupe conflict is reported as an ignored duplicate, never as a saved row.
class QuestionInsertResult {
  const QuestionInsertResult({required this.inserted, this.id});

  final bool inserted;
  final int? id;
}

/// Reads and writes questions and their options.
///
/// Updates always modify the existing row in place and only replace its option
/// rows, so the learning history keyed on the question id is preserved.
class QuestionRepository {
  QuestionRepository(this._appDatabase);

  final AppDatabase _appDatabase;

  Database get _db => _appDatabase.db;

  Future<List<Question>> getByBank(
    int bankId, {
    bool includeDeleted = false,
    QuestionType? type,
  }) {
    return getByBankUsing(
      bankId,
      includeDeleted: includeDeleted,
      type: type,
    );
  }

  /// Transaction-aware variant of [getByBank] used by import persistence.
  Future<List<Question>> getByBankUsing(
    int bankId, {
    DatabaseExecutor? executor,
    bool includeDeleted = false,
    QuestionType? type,
  }) async {
    final DatabaseExecutor ex = executor ?? _db;
    final List<String> clauses = <String>['bank_id = ?'];
    final List<Object?> args = <Object?>[bankId];
    if (!includeDeleted) clauses.add('is_deleted = 0');
    if (type != null) {
      clauses.add('question_type = ?');
      args.add(type.name);
    }
    final List<Map<String, Object?>> questionRows = await ex.query(
      'questions',
      where: clauses.join(' AND '),
      whereArgs: args,
      orderBy: 'id ASC',
    );
    if (questionRows.isEmpty) return const <Question>[];

    final String deletedFilter = includeDeleted ? '' : ' AND q.is_deleted = 0';
    final List<Map<String, Object?>> optionRows = await ex.rawQuery(
      '''
      SELECT o.question_id, o.position, o.text
      FROM options o
      JOIN questions q ON q.id = o.question_id
      WHERE q.bank_id = ?$deletedFilter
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

  Future<Question?> getById(int id, {bool includeDeleted = true}) async {
    final List<Map<String, Object?>> rows = await _db.query(
      'questions',
      where: includeDeleted ? 'id = ?' : 'id = ? AND is_deleted = 0',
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

  /// External ids that exist as active questions in another subject (used by
  /// the JSON deletion preview to explain identifiers outside the selection).
  Future<Set<String>> externalIdsInOtherBanks(
    Iterable<String> externalIds,
    int bankId,
  ) async {
    final List<String> ids = externalIds.toList(growable: false);
    if (ids.isEmpty) return const <String>{};
    final String placeholders = List<String>.filled(ids.length, '?').join(', ');
    final List<Map<String, Object?>> rows = await _db.rawQuery(
      'SELECT DISTINCT external_id FROM questions '
      'WHERE bank_id != ? AND is_deleted = 0 AND external_id IN ($placeholders)',
      <Object?>[bankId, ...ids],
    );
    return <String>{
      for (final Map<String, Object?> row in rows)
        (row['external_id'] as String?) ?? '',
    }..remove('');
  }

  /// Soft-deletes questions inside ONE bank. Rows, statistics, attempts,
  /// favorites, study-group links and exam history are preserved; active
  /// queries simply hide deleted questions. Returns the number newly deleted.
  Future<int> softDeleteInBank(int bankId, List<int> questionIds) async {
    if (questionIds.isEmpty) return 0;
    final String placeholders =
        List<String>.filled(questionIds.length, '?').join(', ');
    return _db.update(
      'questions',
      <String, Object?>{
        'is_deleted': 1,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'bank_id = ? AND is_deleted = 0 AND id IN ($placeholders)',
      whereArgs: <Object?>[bankId, ...questionIds],
    );
  }

  Future<int> countByBank(int bankId) async {
    final List<Map<String, Object?>> rows = await _db.rawQuery(
      'SELECT COUNT(*) AS c FROM questions '
      'WHERE bank_id = ? AND is_deleted = 0',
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
      'answer_text': question.answerText,
      'accepted_answers': jsonEncode(question.acceptedAnswers),
      'learning_objective': question.learningObjective,
      'source_language': question.sourceLanguage,
      'target_language': question.targetLanguage,
      'dedupe_key': question.dedupeKey,
      'topic': question.topic,
      'difficulty': question.difficulty.name,
      'lecture_id': question.lectureId,
      'question_type': question.type.name,
      'is_deleted': question.isDeleted ? 1 : 0,
      'created_at': stamp,
      'updated_at': stamp,
    });
    await _insertOptions(ex, id, question.options);
    return id;
  }

  /// Inserts a generated question while distinguishing a real insertion from
  /// a database dedupe conflict. Only a real insertion returns
  /// `inserted: true`; an ignored duplicate does not insert options.
  Future<QuestionInsertResult> insertForGeneration(
    Question question, {
    DatabaseExecutor? executor,
    DateTime? now,
  }) async {
    try {
      final int id = await insert(question, executor: executor, now: now);
      return QuestionInsertResult(inserted: true, id: id);
    } on DatabaseException catch (error) {
      final String text = error.toString();
      if (text.contains('dedupe_key') ||
          text.contains('idx_questions_dedupe')) {
        return const QuestionInsertResult(inserted: false);
      }
      rethrow;
    }
  }

  /// Replaces the content of an existing question while keeping its row id.
  ///
  /// When [optionHistoryMapping] is supplied, historical answer indexes in
  /// `question_stats` and `attempts` are remapped by option text so reordering
  /// options never changes the meaning of past answers. Unmappable selected
  /// options become `NULL` in `question_stats` and
  /// [Attempt.unknownSelectedIndex] in `attempts` instead of pointing at the
  /// wrong option. Passing [revokeMastery] clears mastery and the current
  /// correct streak while preserving all counts and attempts.
  Future<void> updateContent(
    Question question, {
    DatabaseExecutor? executor,
    DateTime? now,
    OptionHistoryMapping? optionHistoryMapping,
    bool revokeMastery = false,
  }) async {
    final DatabaseExecutor ex = executor ?? _db;
    final int? id = question.id;
    if (id == null) {
      throw ArgumentError('updateContent requires a persisted question id');
    }
    if (question.options.isEmpty ||
        question.correctAnswerIndex < 0 ||
        question.correctAnswerIndex >= question.options.length) {
      throw ArgumentError('Question has an invalid correct answer index');
    }
    await ex.update(
      'questions',
      <String, Object?>{
        'text': question.text,
        'correct_index': question.correctAnswerIndex,
        'explanation': question.explanation,
        'answer_text': question.answerText,
        'accepted_answers': jsonEncode(question.acceptedAnswers),
        'learning_objective': question.learningObjective,
        'source_language': question.sourceLanguage,
        'target_language': question.targetLanguage,
        'dedupe_key': question.dedupeKey,
        'topic': question.topic,
        'difficulty': question.difficulty.name,
        'lecture_id': question.lectureId,
        'question_type': question.type.name,
        'is_deleted': question.isDeleted ? 1 : 0,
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
    if (optionHistoryMapping != null) {
      await _remapHistoryIndexes(ex, id, optionHistoryMapping);
    }
    if (revokeMastery) {
      // Revoke mastery but keep every count, stat and attempt; the student
      // must earn mastery on the updated question again.
      await ex.update(
        'question_stats',
        <String, Object?>{'is_mastered': 0, 'consecutive_correct': 0},
        where: 'question_id = ?',
        whereArgs: <Object?>[id],
      );
    }
  }

  Future<void> _remapHistoryIndexes(
    DatabaseExecutor ex,
    int questionId,
    OptionHistoryMapping mapping,
  ) async {
    final List<Map<String, Object?>> statsRows = await ex.query(
      'question_stats',
      columns: <String>['last_selected_index'],
      where: 'question_id = ?',
      whereArgs: <Object?>[questionId],
      limit: 1,
    );
    if (statsRows.isNotEmpty) {
      final Object? rawSelected = statsRows.first['last_selected_index'];
      if (rawSelected != null) {
        final int oldIndex = rawSelected as int;
        final int? newIndex = mapping.mapIndex(oldIndex);
        if (newIndex != oldIndex) {
          await ex.update(
            'question_stats',
            <String, Object?>{'last_selected_index': newIndex},
            where: 'question_id = ?',
            whereArgs: <Object?>[questionId],
          );
        }
      }
    }

    final List<Map<String, Object?>> attemptRows = await ex.query(
      'attempts',
      columns: <String>['id', 'selected_index'],
      where: 'question_id = ?',
      whereArgs: <Object?>[questionId],
    );
    if (attemptRows.isEmpty) return;
    final Batch batch = ex.batch();
    bool changed = false;
    for (final Map<String, Object?> row in attemptRows) {
      final int oldIndex = row['selected_index'] as int;
      if (oldIndex < 0) continue;
      final int? mapped = mapping.mapIndex(oldIndex);
      final int newIndex = mapped ?? Attempt.unknownSelectedIndex;
      if (newIndex != oldIndex) {
        batch.update(
          'attempts',
          <String, Object?>{'selected_index': newIndex},
          where: 'id = ?',
          whereArgs: <Object?>[row['id']],
        );
        changed = true;
      }
    }
    if (changed) await batch.commit(noResult: true);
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
      answerText: (row['answer_text'] as String?) ?? '',
      acceptedAnswers: _stringList(row['accepted_answers']),
      learningObjective: (row['learning_objective'] as String?) ?? '',
      sourceLanguage: (row['source_language'] as String?) ?? '',
      targetLanguage: (row['target_language'] as String?) ?? '',
      dedupeKey: (row['dedupe_key'] as String?) ?? '',
      topic: (row['topic'] as String?) ?? '',
      difficulty: QuestionDifficulty.fromName(row['difficulty'] as String?),
      lectureId: row['lecture_id'] as int?,
      type: QuestionType.fromName(row['question_type'] as String?),
      isDeleted: ((row['is_deleted'] as int?) ?? 0) == 1,
      createdAt: _date(row['created_at']),
      updatedAt: _date(row['updated_at']),
    );
  }

  List<String> _stringList(Object? value) {
    if (value is! String || value.trim().isEmpty) return const <String>[];
    try {
      final Object? decoded = jsonDecode(value);
      if (decoded is! List) return const <String>[];
      return <String>[
        for (final Object? item in decoded)
          if (item is String && item.trim().isNotEmpty) item.trim(),
      ];
    } on FormatException {
      return const <String>[];
    }
  }

  int _correctIndex(Map<String, Object?> row) =>
      (row['correct_index'] as int?) ?? 0;

  DateTime? _date(Object? value) {
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    return null;
  }
}
