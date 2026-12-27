import 'package:sqflite/sqflite.dart';

import '../../domain/entities/group_summary.dart';
import '../../domain/entities/question_stats.dart';
import '../../domain/entities/study_group.dart';
import '../../domain/services/import_models.dart';
import '../database/app_database.dart';
import 'learning_repository.dart';

/// Reads and writes study groups and their question membership.
///
/// Progress is **never** stored here: [summariesForBank] reads the existing
/// per-question history through [LearningRepository], so a question in several
/// groups always reports one consistent mastery state.
class StudyGroupRepository {
  StudyGroupRepository(this._appDatabase, this._learning);

  final AppDatabase _appDatabase;
  final LearningRepository _learning;

  Database get _db => _appDatabase.db;

  Future<List<StudyGroup>> forBank(int bankId) async {
    final List<Map<String, Object?>> rows = await _db.query(
      'study_groups',
      where: 'bank_id = ?',
      whereArgs: <Object?>[bankId],
      orderBy: 'position ASC, id ASC',
    );
    return rows.map(_fromRow).toList(growable: false);
  }

  Future<StudyGroup?> byId(int id) async {
    final List<Map<String, Object?>> rows = await _db.query(
      'study_groups',
      where: 'id = ?',
      whereArgs: <Object?>[id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _fromRow(rows.first);
  }

  /// Every group offered as an import destination, with its bank title.
  ///
  /// Pass [bankId] to restrict the list to one bank (the common case when the
  /// import was opened from a bank). Null lists groups across all banks.
  Future<List<ImportGroupTarget>> importTargets({int? bankId}) async {
    final String where = bankId == null ? '' : 'WHERE g.bank_id = ?';
    final List<Map<String, Object?>> rows = await _db.rawQuery(
      '''
      SELECT g.id AS group_id, g.name AS group_name,
             g.bank_id AS bank_id, b.title AS bank_title
      FROM study_groups g
      JOIN banks b ON b.id = g.bank_id
      $where
      ORDER BY b.title COLLATE NOCASE ASC, g.position ASC, g.id ASC
    ''',
      bankId == null ? const <Object?>[] : <Object?>[bankId],
    );
    return rows
        .map(
          (Map<String, Object?> row) => ImportGroupTarget(
            groupId: row['group_id'] as int,
            groupName: (row['group_name'] as String?) ?? '',
            bankId: row['bank_id'] as int,
            bankTitle: (row['bank_title'] as String?) ?? '',
          ),
        )
        .toList(growable: false);
  }

  /// Groups with their current counts, derived from live question history.
  Future<List<GroupSummary>> summariesForBank(int bankId) async {
    final List<StudyGroup> groups = await forBank(bankId);
    final Map<int, List<int>> membership = await _membershipForBank(bankId);
    final Map<int, QuestionStats> stats = await _learning.statsForBank(bankId);

    return groups.map((StudyGroup group) {
      final List<int> ids = membership[group.id] ?? const <int>[];
      int attempted = 0;
      int mastered = 0;
      int initialMastery = 0;
      for (final int questionId in ids) {
        final QuestionStats? s = stats[questionId];
        if (s == null) continue;
        if (s.totalAttempts > 0) attempted++;
        if (s.isMastered) mastered++;
        if (s.correctAttempts > 0) initialMastery++;
      }
      return GroupSummary(
        group: group,
        questionIds: ids,
        total: ids.length,
        attempted: attempted,
        mastered: mastered,
        initialMastery: initialMastery,
      );
    }).toList(growable: false);
  }

  Future<int> create(StudyGroup group, {DateTime? now}) async {
    final DateTime stamp = now ?? DateTime.now();
    final int position = await _nextPosition(group.bankId);
    return _db.insert('study_groups', <String, Object?>{
      'bank_id': group.bankId,
      'name': group.name.trim(),
      'description': group.description,
      'color': group.color,
      'icon': group.icon,
      'position': position,
      'session_count': 0,
      'last_studied_at': null,
      'created_at': stamp.millisecondsSinceEpoch,
      'updated_at': stamp.millisecondsSinceEpoch,
    });
  }

  Future<void> update(StudyGroup group, {DateTime? now}) async {
    final int? id = group.id;
    if (id == null) {
      throw ArgumentError('update requires a persisted study group id');
    }
    await _db.update(
      'study_groups',
      <String, Object?>{
        'name': group.name.trim(),
        'description': group.description,
        'color': group.color,
        'icon': group.icon,
        'updated_at': (now ?? DateTime.now()).millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
  }

  Future<void> delete(int id) async {
    await _db.delete('study_groups', where: 'id = ?', whereArgs: <Object?>[id]);
  }

  /// Persists a new order given the group ids from top to bottom.
  Future<void> reorder(List<int> orderedGroupIds) async {
    if (orderedGroupIds.isEmpty) return;
    final List<int> uniqueIds = _uniqueIds(orderedGroupIds);
    if (uniqueIds.length != orderedGroupIds.length) {
      throw ArgumentError('Duplicate study group id in reorder');
    }
    await _db.transaction((Transaction txn) async {
      final String placeholders =
          List<String>.filled(uniqueIds.length, '?').join(', ');
      final List<Map<String, Object?>> rows = await txn.query(
        'study_groups',
        columns: <String>['id', 'bank_id'],
        where: 'id IN ($placeholders)',
        whereArgs: uniqueIds,
      );
      if (rows.length != uniqueIds.length) {
        throw ArgumentError('Unknown study group id in reorder');
      }
      final Set<int> bankIds =
          rows.map((Map<String, Object?> row) => row['bank_id'] as int).toSet();
      if (bankIds.length != 1) {
        throw ArgumentError(
          'Cannot reorder study groups belonging to different banks',
        );
      }
      for (int i = 0; i < uniqueIds.length; i++) {
        await txn.update(
          'study_groups',
          <String, Object?>{'position': i},
          where: 'id = ?',
          whereArgs: <Object?>[uniqueIds[i]],
        );
      }
    });
  }

  /// Records that a study session was started for this group.
  Future<void> recordSessionStart(int groupId, {DateTime? now}) async {
    final int stamp = (now ?? DateTime.now()).millisecondsSinceEpoch;
    await _db.rawUpdate(
      'UPDATE study_groups SET session_count = session_count + 1, '
      'last_studied_at = ?, updated_at = ? WHERE id = ?',
      <Object?>[stamp, stamp, groupId],
    );
  }

  /// The ids of a group's questions, in group order. Pass [executor] to read
  /// inside an existing transaction (the import commit).
  Future<List<int>> questionIds(
    int groupId, {
    DatabaseExecutor? executor,
    bool includeDeleted = false,
  }) async {
    final DatabaseExecutor ex = executor ?? _db;
    final List<Map<String, Object?>> rows = await ex.rawQuery(
      '''
      SELECT gq.question_id AS question_id
      FROM group_questions gq
      JOIN questions q ON q.id = gq.question_id
        ${includeDeleted ? '' : 'AND q.is_deleted = 0'}
      WHERE gq.group_id = ?
      ORDER BY gq.position ASC, gq.question_id ASC
    ''',
      <Object?>[groupId],
    );
    return rows
        .map((Map<String, Object?> row) => row['question_id'] as int)
        .toList(growable: false);
  }

  /// Adds questions to a group. Questions already in the group are left as they
  /// are, so calling this twice is safe. Pass [executor] to take part in a
  /// larger transaction (the import commit) instead of opening a new one.
  Future<void> addQuestions(
    int groupId,
    List<int> questionIds, {
    DatabaseExecutor? executor,
  }) async {
    if (questionIds.isEmpty) return;
    if (executor != null) {
      await _addQuestionsWith(executor, groupId, questionIds);
      return;
    }
    await _db.transaction(
      (Transaction txn) => _addQuestionsWith(txn, groupId, questionIds),
    );
  }

  Future<void> _addQuestionsWith(
    DatabaseExecutor ex,
    int groupId,
    List<int> questionIds,
  ) async {
    final List<int> uniqueIds = _uniqueIds(questionIds);
    if (uniqueIds.isEmpty) return;
    final Map<String, Object?> group =
        await _requireGroup(ex, groupId, 'destination');
    final int bankId = group['bank_id'] as int;
    await _requireQuestionsInBank(ex, uniqueIds, bankId);
    final Set<int> existing = await _existingQuestionIds(
      ex,
      groupId,
      uniqueIds,
    );
    final List<int> toInsert = <int>[
      for (final int questionId in uniqueIds)
        if (!existing.contains(questionId)) questionId,
    ];
    if (toInsert.isEmpty) return;
    final List<Map<String, Object?>> rows = await ex.rawQuery(
      'SELECT COALESCE(MAX(position), -1) AS p FROM group_questions WHERE group_id = ?',
      <Object?>[groupId],
    );
    int position = ((rows.first['p'] as int?) ?? -1) + 1;
    final Batch batch = ex.batch();
    for (final int questionId in toInsert) {
      batch.insert(
        'group_questions',
        <String, Object?>{
          'group_id': groupId,
          'question_id': questionId,
          'position': position++,
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
    await batch.commit(noResult: true);
  }

  /// Removes questions from one group without deleting them from the bank.
  Future<void> removeQuestions(int groupId, List<int> questionIds) async {
    if (questionIds.isEmpty) return;
    final String placeholders =
        List<String>.filled(questionIds.length, '?').join(', ');
    await _db.delete(
      'group_questions',
      where: 'group_id = ? AND question_id IN ($placeholders)',
      whereArgs: <Object?>[groupId, ...questionIds],
    );
  }

  /// Moves questions from one group to another in a single transaction.
  ///
  /// Behavior on invalid input is explicit and leaves every membership intact:
  ///  * an unknown source or destination group throws [ArgumentError];
  ///  * groups belonging to different banks throw [ArgumentError];
  ///  * an unknown question id, a question from another bank, or a question
  ///    that is not a member of [fromGroupId] throws [ArgumentError];
  ///  * duplicate ids in [questionIds] are moved once;
  ///  * moving to the same group validates the request and does nothing.
  ///
  /// Destination memberships that already exist are preserved (never
  /// duplicated) and only the source memberships of the moved questions are
  /// removed, after all destination insertions have succeeded.
  Future<void> moveQuestions(
    List<int> questionIds, {
    required int fromGroupId,
    required int toGroupId,
  }) async {
    final List<int> uniqueIds = _uniqueIds(questionIds);
    await _db.transaction((Transaction txn) async {
      final Map<String, Object?> source =
          await _requireGroup(txn, fromGroupId, 'source');
      final Map<String, Object?> destination =
          await _requireGroup(txn, toGroupId, 'destination');
      final int bankId = source['bank_id'] as int;
      if ((destination['bank_id'] as int) != bankId) {
        throw ArgumentError(
          'Cannot move questions between study groups of different banks',
        );
      }
      if (uniqueIds.isNotEmpty) {
        await _requireQuestionsInBank(txn, uniqueIds, bankId);
        await _requireMemberships(txn, fromGroupId, uniqueIds);
      }
      if (uniqueIds.isEmpty || fromGroupId == toGroupId) return;

      final Set<int> alreadyInDestination = await _existingQuestionIds(
        txn,
        toGroupId,
        uniqueIds,
      );
      final List<int> toInsert = <int>[
        for (final int questionId in uniqueIds)
          if (!alreadyInDestination.contains(questionId)) questionId,
      ];
      if (toInsert.isNotEmpty) {
        final List<Map<String, Object?>> rows = await txn.rawQuery(
          'SELECT COALESCE(MAX(position), -1) AS p FROM group_questions WHERE group_id = ?',
          <Object?>[toGroupId],
        );
        int position = ((rows.first['p'] as int?) ?? -1) + 1;
        final Batch batch = txn.batch();
        for (final int questionId in toInsert) {
          batch.insert(
            'group_questions',
            <String, Object?>{
              'group_id': toGroupId,
              'question_id': questionId,
              'position': position++,
            },
            conflictAlgorithm: ConflictAlgorithm.ignore,
          );
        }
        await batch.commit(noResult: true);
      }

      final String placeholders =
          List<String>.filled(uniqueIds.length, '?').join(', ');
      await txn.delete(
        'group_questions',
        where: 'group_id = ? AND question_id IN ($placeholders)',
        whereArgs: <Object?>[fromGroupId, ...uniqueIds],
      );
    });
  }

  List<int> _uniqueIds(Iterable<int> ids) {
    final Set<int> seen = <int>{};
    return <int>[
      for (final int id in ids)
        if (seen.add(id)) id,
    ];
  }

  Future<Map<String, Object?>> _requireGroup(
    DatabaseExecutor ex,
    int groupId,
    String role,
  ) async {
    final List<Map<String, Object?>> rows = await ex.query(
      'study_groups',
      columns: <String>['id', 'bank_id'],
      where: 'id = ?',
      whereArgs: <Object?>[groupId],
      limit: 1,
    );
    if (rows.isEmpty) {
      throw ArgumentError('Unknown $role study group $groupId');
    }
    return rows.first;
  }

  Future<void> _requireQuestionsInBank(
    DatabaseExecutor ex,
    List<int> questionIds,
    int bankId,
  ) async {
    if (questionIds.isEmpty) return;
    final String placeholders =
        List<String>.filled(questionIds.length, '?').join(', ');
    final List<Map<String, Object?>> rows = await ex.query(
      'questions',
      columns: <String>['id'],
      where: 'bank_id = ? AND is_deleted = 0 AND id IN ($placeholders)',
      whereArgs: <Object?>[bankId, ...questionIds],
    );
    if (rows.length != questionIds.length) {
      throw ArgumentError(
        'Unknown question id or question belongs to another bank',
      );
    }
  }

  Future<void> _requireMemberships(
    DatabaseExecutor ex,
    int groupId,
    List<int> questionIds,
  ) async {
    if (questionIds.isEmpty) return;
    final Set<int> existing = await _existingQuestionIds(
      ex,
      groupId,
      questionIds,
    );
    for (final int questionId in questionIds) {
      if (!existing.contains(questionId)) {
        throw ArgumentError(
          'Question $questionId is not in source study group $groupId',
        );
      }
    }
  }

  Future<Set<int>> _existingQuestionIds(
    DatabaseExecutor ex,
    int groupId,
    List<int> questionIds,
  ) async {
    if (questionIds.isEmpty) return <int>{};
    final String placeholders =
        List<String>.filled(questionIds.length, '?').join(', ');
    final List<Map<String, Object?>> rows = await ex.query(
      'group_questions',
      columns: <String>['question_id'],
      where: 'group_id = ? AND question_id IN ($placeholders)',
      whereArgs: <Object?>[groupId, ...questionIds],
    );
    return rows
        .map((Map<String, Object?> row) => row['question_id'] as int)
        .toSet();
  }

  Future<int> _nextPosition(int bankId) async {
    final List<Map<String, Object?>> rows = await _db.rawQuery(
      'SELECT COALESCE(MAX(position), -1) AS p FROM study_groups WHERE bank_id = ?',
      <Object?>[bankId],
    );
    return ((rows.first['p'] as int?) ?? -1) + 1;
  }

  /// group id -> its question ids, in group order, for every group in a bank.
  Future<Map<int, List<int>>> _membershipForBank(int bankId) async {
    final List<Map<String, Object?>> rows = await _db.rawQuery('''
      SELECT gq.group_id AS group_id, gq.question_id AS question_id
      FROM group_questions gq
      JOIN study_groups g ON g.id = gq.group_id
      JOIN questions q ON q.id = gq.question_id AND q.is_deleted = 0
      WHERE g.bank_id = ?
      ORDER BY gq.group_id ASC, gq.position ASC, gq.question_id ASC
    ''', <Object?>[bankId]);
    final Map<int, List<int>> result = <int, List<int>>{};
    for (final Map<String, Object?> row in rows) {
      final int groupId = row['group_id'] as int;
      result.putIfAbsent(groupId, () => <int>[]).add(row['question_id'] as int);
    }
    return result;
  }

  StudyGroup _fromRow(Map<String, Object?> row) {
    return StudyGroup(
      id: row['id'] as int?,
      bankId: row['bank_id'] as int,
      name: (row['name'] as String?) ?? '',
      description: (row['description'] as String?) ?? '',
      color: row['color'] as int?,
      icon: row['icon'] as String?,
      position: (row['position'] as int?) ?? 0,
      sessionCount: (row['session_count'] as int?) ?? 0,
      lastStudiedAt: _date(row['last_studied_at']),
      createdAt: _date(row['created_at']),
      updatedAt: _date(row['updated_at']),
    );
  }

  DateTime? _date(Object? value) {
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    return null;
  }
}
