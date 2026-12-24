import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../../core/constants/app_constants.dart';
import '../../domain/entities/question_stats.dart';
import '../../domain/services/learning_engine.dart';
import '../database/app_database.dart';

/// Whole-database backup and restore, as a single self-describing JSON
/// document. All rows and learning history are exported so a backup preserves
/// the student's complete library.
///
/// Restore is deliberately **additive**: existing local rows are never deleted
/// or overwritten. Backup rows are matched against existing logical records,
/// new rows are inserted with their foreign keys remapped when IDs collide, and
/// duplicate attempts are skipped so restoring the same backup twice is safe.
class BackupService {
  BackupService(this._appDatabase);

  final AppDatabase _appDatabase;

  static const LearningEngine _engine = LearningEngine();

  /// Ordered parent-first for foreign keys, and child-first when reversed.
  static const List<String> _tables = <String>[
    'banks',
    'questions',
    'options',
    'question_stats',
    'attempts',
    'study_groups',
    'group_questions',
  ];

  /// Tables exported by every historical backup version.
  static const List<String> _coreTables = <String>[
    'banks',
    'questions',
    'options',
    'question_stats',
    'attempts',
  ];

  Future<String> export() async {
    final Map<String, Object?> payload = <String, Object?>{
      'format': AppConstants.backupFormatId,
      'version': AppConstants.databaseVersion,
      'exportedAt': DateTime.now().millisecondsSinceEpoch,
      'tables': <String, Object?>{},
    };

    final Map<String, Object?> tables = <String, Object?>{};
    for (final String table in _tables) {
      tables[table] = await _appDatabase.db.query(table);
    }
    payload['tables'] = tables;

    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// Deletes every row in every table (foreign keys respected) but keeps the
  /// schema. Used only by the strongly-confirmed "reset all data" action.
  Future<void> wipe() async {
    await _appDatabase.db.transaction((Transaction txn) async {
      for (final String table in _tables.reversed) {
        await txn.delete(table);
      }
    });
  }

  /// Validates [raw] and merges its contents into the library without deleting
  /// or overwriting any existing local data.
  ///
  /// Throws [BackupException] with a code when the document is not a valid
  /// Khiarati backup; the database is not modified in that case. The merge runs
  /// in one transaction, so a database error also rolls the whole restore back.
  Future<void> restore(
    String raw, {
    int masteryThreshold = AppConstants.defaultMasteryThreshold,
  }) async {
    final Map<String, List<Map<String, Object?>>> tables =
        _decodeAndValidate(raw);
    await _appDatabase.db.transaction((Transaction txn) async {
      await _mergeInto(txn, tables, masteryThreshold);
    });
  }

  // -------------------------------------------------------------------------
  // Validation
  // -------------------------------------------------------------------------

  Map<String, List<Map<String, Object?>>> _decodeAndValidate(String raw) {
    final Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException {
      throw const BackupException('syntax');
    }
    if (decoded is! Map) throw const BackupException('format');

    final Map<String, Object?> root = _stringKeyed(decoded);
    if (root['format'] != AppConstants.backupFormatId) {
      throw const BackupException('format');
    }
    final Object? rawVersion = root['version'];
    if (rawVersion is! int ||
        rawVersion < 1 ||
        rawVersion > AppConstants.databaseVersion) {
      throw const BackupException('version');
    }

    final Object? rawTables = root['tables'];
    if (rawTables is! Map) throw const BackupException('format');

    for (final Object? key in rawTables.keys) {
      if (key is! String || !_tables.contains(key)) {
        throw BackupException('table:$key');
      }
    }

    final Map<String, List<Map<String, Object?>>> tables =
        <String, List<Map<String, Object?>>>{};
    for (final String table in _tables) {
      if (!rawTables.containsKey(table)) {
        if (_coreTables.contains(table)) {
          throw BackupException('table:$table');
        }
        // Older backups predate study groups. Missing optional tables are
        // treated as empty, never as a request to delete local rows.
        tables[table] = <Map<String, Object?>>[];
        continue;
      }
      final Object? rawRows = rawTables[table];
      if (rawRows is! List) throw BackupException('table:$table');
      final List<Map<String, Object?>> rows = <Map<String, Object?>>[];
      for (final Object? row in rawRows) {
        if (row is! Map) throw BackupException('table:$table');
        rows.add(_stringKeyed(row));
      }
      tables[table] = rows;
    }

    _validateTableRows(tables);
    return tables;
  }

  void _validateTableRows(
    Map<String, List<Map<String, Object?>>> tables,
  ) {
    final Set<int> bankIds = <int>{};
    for (final Map<String, Object?> row in tables['banks']!) {
      final int id = _positiveInt(row, 'id', 'banks');
      if (!bankIds.add(id)) throw const BackupException('duplicate:banks');
      _string(row, 'title', 'banks');
      _string(row, 'description', 'banks');
      _string(row, 'language', 'banks');
      _int(row, 'created_at', 'banks');
      _int(row, 'updated_at', 'banks');
    }

    final Set<int> questionIds = <int>{};
    final Set<String> questionKeys = <String>{};
    for (final Map<String, Object?> row in tables['questions']!) {
      final int id = _positiveInt(row, 'id', 'questions');
      if (!questionIds.add(id)) {
        throw const BackupException('duplicate:questions');
      }
      final int bankId = _positiveInt(row, 'bank_id', 'questions');
      if (!bankIds.contains(bankId)) {
        throw const BackupException('reference:questions');
      }
      final String externalId = _string(row, 'external_id', 'questions');
      if (!questionKeys.add('$bankId\u0000$externalId')) {
        throw const BackupException('duplicate:questions');
      }
      _string(row, 'text', 'questions');
      _nonNegativeInt(row, 'correct_index', 'questions');
      _string(row, 'explanation', 'questions');
      _string(row, 'topic', 'questions');
      _string(row, 'difficulty', 'questions');
      _int(row, 'created_at', 'questions');
      _int(row, 'updated_at', 'questions');
    }

    final Set<int> optionIds = <int>{};
    final Set<String> optionKeys = <String>{};
    for (final Map<String, Object?> row in tables['options']!) {
      final int id = _positiveInt(row, 'id', 'options');
      if (!optionIds.add(id)) throw const BackupException('duplicate:options');
      final int questionId = _positiveInt(row, 'question_id', 'options');
      if (!questionIds.contains(questionId)) {
        throw const BackupException('reference:options');
      }
      final int position = _nonNegativeInt(row, 'position', 'options');
      if (!optionKeys.add('$questionId\u0000$position')) {
        throw const BackupException('duplicate:options');
      }
      _string(row, 'text', 'options');
    }

    final Set<int> statsQuestionIds = <int>{};
    for (final Map<String, Object?> row in tables['question_stats']!) {
      final int questionId = _positiveInt(row, 'question_id', 'question_stats');
      if (!statsQuestionIds.add(questionId)) {
        throw const BackupException('duplicate:question_stats');
      }
      if (!questionIds.contains(questionId)) {
        throw const BackupException('reference:question_stats');
      }
      _nonNegativeInt(row, 'total_attempts', 'question_stats');
      _nonNegativeInt(row, 'correct_attempts', 'question_stats');
      _nonNegativeInt(row, 'incorrect_attempts', 'question_stats');
      _nonNegativeInt(row, 'consecutive_correct', 'question_stats');
      _nonNegativeInt(row, 'consecutive_incorrect', 'question_stats');
      _flag(row, 'is_mastered', 'question_stats');
      _nullableInt(row, 'last_attempted_at', 'question_stats');
      _nullableNonNegativeInt(row, 'last_selected_index', 'question_stats');
      _nullableInt(row, 'first_attempted_at', 'question_stats');
    }

    final Set<int> attemptIds = <int>{};
    for (final Map<String, Object?> row in tables['attempts']!) {
      final int id = _positiveInt(row, 'id', 'attempts');
      if (!attemptIds.add(id)) {
        throw const BackupException('duplicate:attempts');
      }
      final int questionId = _positiveInt(row, 'question_id', 'attempts');
      if (!questionIds.contains(questionId)) {
        throw const BackupException('reference:attempts');
      }
      final int selectedIndex = _int(row, 'selected_index', 'attempts');
      if (selectedIndex < -1) throw const BackupException('table:attempts');
      _flag(row, 'is_correct', 'attempts');
      _int(row, 'attempted_at', 'attempts');
    }

    final Set<int> groupIds = <int>{};
    for (final Map<String, Object?> row in tables['study_groups']!) {
      final int id = _positiveInt(row, 'id', 'study_groups');
      if (!groupIds.add(id)) {
        throw const BackupException('duplicate:study_groups');
      }
      final int bankId = _positiveInt(row, 'bank_id', 'study_groups');
      if (!bankIds.contains(bankId)) {
        throw const BackupException('reference:study_groups');
      }
      _string(row, 'name', 'study_groups');
      _string(row, 'description', 'study_groups');
      _nullableInt(row, 'color', 'study_groups');
      _nullableString(row, 'icon', 'study_groups');
      _nonNegativeInt(row, 'position', 'study_groups');
      _nonNegativeInt(row, 'session_count', 'study_groups');
      _nullableInt(row, 'last_studied_at', 'study_groups');
      _int(row, 'created_at', 'study_groups');
      _int(row, 'updated_at', 'study_groups');
    }

    final Set<String> membershipKeys = <String>{};
    for (final Map<String, Object?> row in tables['group_questions']!) {
      final int groupId = _positiveInt(row, 'group_id', 'group_questions');
      final int questionId =
          _positiveInt(row, 'question_id', 'group_questions');
      if (!groupIds.contains(groupId) || !questionIds.contains(questionId)) {
        throw const BackupException('reference:group_questions');
      }
      if (!membershipKeys.add('$groupId\u0000$questionId')) {
        throw const BackupException('duplicate:group_questions');
      }
      _nonNegativeInt(row, 'position', 'group_questions');
    }
  }

  int _int(Map<String, Object?> row, String column, String table) {
    final Object? value = row[column];
    if (value is! int) throw BackupException('table:$table');
    return value;
  }

  int _positiveInt(Map<String, Object?> row, String column, String table) {
    final int value = _int(row, column, table);
    if (value <= 0) throw BackupException('table:$table');
    return value;
  }

  int _nonNegativeInt(
    Map<String, Object?> row,
    String column,
    String table,
  ) {
    final int value = _int(row, column, table);
    if (value < 0) throw BackupException('table:$table');
    return value;
  }

  int? _nullableInt(
    Map<String, Object?> row,
    String column,
    String table,
  ) {
    final Object? value = row[column];
    if (value == null) return null;
    if (value is! int) throw BackupException('table:$table');
    return value;
  }

  int? _nullableNonNegativeInt(
    Map<String, Object?> row,
    String column,
    String table,
  ) {
    final int? value = _nullableInt(row, column, table);
    if (value != null && value < 0) throw BackupException('table:$table');
    return value;
  }

  int _flag(Map<String, Object?> row, String column, String table) {
    final int value = _int(row, column, table);
    if (value != 0 && value != 1) throw BackupException('table:$table');
    return value;
  }

  String _string(Map<String, Object?> row, String column, String table) {
    final Object? value = row[column];
    if (value is! String) throw BackupException('table:$table');
    return value;
  }

  String? _nullableString(
    Map<String, Object?> row,
    String column,
    String table,
  ) {
    final Object? value = row[column];
    if (value == null) return null;
    if (value is! String) throw BackupException('table:$table');
    return value;
  }

  Map<String, Object?> _stringKeyed(Map<Object?, Object?> map) => map.map(
        (Object? key, Object? value) =>
            MapEntry<String, Object?>('$key', value),
      );

  // -------------------------------------------------------------------------
  // Additive merge
  // -------------------------------------------------------------------------

  Future<void> _mergeInto(
    Transaction txn,
    Map<String, List<Map<String, Object?>>> tables,
    int masteryThreshold,
  ) async {
    // Load existing local state once, inside the transaction.
    final Map<int, Map<String, Object?>> localBankById =
        <int, Map<String, Object?>>{};
    final Map<String, List<int>> localBanksByTitle = <String, List<int>>{};
    final Set<int> usedBankIds = <int>{};
    for (final Map<String, Object?> row
        in await txn.query('banks', orderBy: 'id ASC')) {
      final int id = row['id'] as int;
      usedBankIds.add(id);
      localBankById[id] = row;
      localBanksByTitle
          .putIfAbsent(_normalized(row['title'] as String), () => <int>[])
          .add(id);
    }

    final Set<int> usedQuestionIds = <int>{};
    final Map<int, Map<String, int>> localQuestionsByBank =
        <int, Map<String, int>>{};
    for (final Map<String, Object?> row in await txn.query(
      'questions',
      columns: <String>['id', 'bank_id', 'external_id'],
      orderBy: 'id ASC',
    )) {
      final int id = row['id'] as int;
      final int bankId = row['bank_id'] as int;
      usedQuestionIds.add(id);
      localQuestionsByBank.putIfAbsent(
          bankId, () => <String, int>{})[row['external_id'] as String] = id;
    }

    final Set<int> usedOptionIds = <int>{};
    for (final Map<String, Object?> row
        in await txn.query('options', columns: <String>['id'])) {
      usedOptionIds.add(row['id'] as int);
    }

    final Map<int, Map<String, Object?>> localStatsByQuestion =
        <int, Map<String, Object?>>{};
    for (final Map<String, Object?> row in await txn.query('question_stats')) {
      localStatsByQuestion[row['question_id'] as int] =
          Map<String, Object?>.of(row);
    }

    final Set<int> usedAttemptIds = <int>{};
    final Map<int, Map<String, int>> localAttemptCounts =
        <int, Map<String, int>>{};
    for (final Map<String, Object?> row in await txn.query(
      'attempts',
      columns: <String>[
        'id',
        'question_id',
        'selected_index',
        'is_correct',
        'attempted_at',
      ],
    )) {
      usedAttemptIds.add(row['id'] as int);
      final Map<String, int> counts = localAttemptCounts.putIfAbsent(
        row['question_id'] as int,
        () => <String, int>{},
      );
      final String signature = _attemptSignature(
        row['attempted_at'] as int,
        row['selected_index'] as int,
        row['is_correct'] as int,
      );
      counts[signature] = (counts[signature] ?? 0) + 1;
    }

    final Map<int, Map<String, Object?>> localGroupById =
        <int, Map<String, Object?>>{};
    final Map<String, List<int>> localGroupsByName = <String, List<int>>{};
    final Set<int> usedGroupIds = <int>{};
    for (final Map<String, Object?> row in await txn.query(
      'study_groups',
      columns: <String>['id', 'bank_id', 'name'],
      orderBy: 'id ASC',
    )) {
      final int id = row['id'] as int;
      usedGroupIds.add(id);
      localGroupById[id] = row;
      localGroupsByName
          .putIfAbsent(
            _groupKey(row['bank_id'] as int, row['name'] as String),
            () => <int>[],
          )
          .add(id);
    }

    final Set<String> existingMemberships = <String>{};
    final Map<int, int> maxPositionByGroup = <int, int>{};
    final Set<int> groupsWithLocalMemberships = <int>{};
    for (final Map<String, Object?> row in await txn.query(
      'group_questions',
      columns: <String>['group_id', 'question_id', 'position'],
    )) {
      final int groupId = row['group_id'] as int;
      final int questionId = row['question_id'] as int;
      final int position = row['position'] as int;
      existingMemberships.add(_membershipKey(groupId, questionId));
      groupsWithLocalMemberships.add(groupId);
      final int? current = maxPositionByGroup[groupId];
      if (current == null || position > current) {
        maxPositionByGroup[groupId] = position;
      }
    }

    final Map<int, List<Map<String, Object?>>> optionsByQuestion =
        <int, List<Map<String, Object?>>>{};
    for (final Map<String, Object?> row in tables['options']!) {
      optionsByQuestion
          .putIfAbsent(
              row['question_id'] as int, () => <Map<String, Object?>>[])
          .add(row);
    }
    final Map<int, Map<String, Object?>> backupStatsByQuestion =
        <int, Map<String, Object?>>{};
    for (final Map<String, Object?> row in tables['question_stats']!) {
      backupStatsByQuestion[row['question_id'] as int] = row;
    }
    final Map<int, List<Map<String, Object?>>> attemptsByQuestion =
        <int, List<Map<String, Object?>>>{};
    for (final Map<String, Object?> row in tables['attempts']!) {
      attemptsByQuestion
          .putIfAbsent(
            row['question_id'] as int,
            () => <Map<String, Object?>>[],
          )
          .add(row);
    }

    final Map<int, int> bankIdMap = <int, int>{};
    final Map<int, int> questionIdMap = <int, int>{};
    final Map<int, int> groupIdMap = <int, int>{};
    final Set<int> claimedLocalBanks = <int>{};
    final Set<int> claimedLocalGroups = <int>{};

    // 1. Banks: match by same id + title or by title among unclaimed local
    // banks; otherwise insert (preserving the backup id when it is free).
    for (final Map<String, Object?> row in tables['banks']!) {
      final int backupId = row['id'] as int;
      final String title = _normalized(row['title'] as String);
      int? matched;
      final Map<String, Object?>? sameId = localBankById[backupId];
      if (sameId != null &&
          !claimedLocalBanks.contains(backupId) &&
          _normalized(sameId['title'] as String) == title) {
        matched = backupId;
      } else {
        final List<int>? candidates = localBanksByTitle[title];
        if (candidates != null) {
          for (final int candidate in candidates) {
            if (!claimedLocalBanks.contains(candidate)) {
              matched = candidate;
              break;
            }
          }
        }
      }
      if (matched != null) {
        claimedLocalBanks.add(matched);
        bankIdMap[backupId] = matched;
        continue;
      }
      final Map<String, Object?> insert = Map<String, Object?>.of(row);
      if (usedBankIds.contains(backupId)) insert.remove('id');
      final int newId = await txn.insert('banks', insert);
      usedBankIds.add(newId);
      bankIdMap[backupId] = newId;
    }

    // 2. Questions and options: identity is (mapped bank, external_id).
    // Existing matched questions keep their local content and options.
    for (final Map<String, Object?> row in tables['questions']!) {
      final int backupId = row['id'] as int;
      final int mappedBankId = bankIdMap[row['bank_id'] as int]!;
      final String externalId = row['external_id'] as String;
      final Map<String, int> bankQuestions = localQuestionsByBank.putIfAbsent(
        mappedBankId,
        () => <String, int>{},
      );
      final int? existingId = bankQuestions[externalId];
      if (existingId != null) {
        questionIdMap[backupId] = existingId;
        continue;
      }

      final Map<String, Object?> insert = Map<String, Object?>.of(row);
      insert['bank_id'] = mappedBankId;
      if (usedQuestionIds.contains(backupId)) insert.remove('id');
      final int newId = await txn.insert('questions', insert);
      usedQuestionIds.add(newId);
      bankQuestions[externalId] = newId;
      questionIdMap[backupId] = newId;

      for (final Map<String, Object?> option
          in optionsByQuestion[backupId] ?? const <Map<String, Object?>>[]) {
        final Map<String, Object?> optionInsert =
            Map<String, Object?>.of(option);
        optionInsert['question_id'] = newId;
        final int optionId = option['id'] as int;
        if (usedOptionIds.contains(optionId)) optionInsert.remove('id');
        final int insertedOptionId = await txn.insert('options', optionInsert);
        usedOptionIds.add(insertedOptionId);
      }
    }

    // 3. Learning history for every backup question, using the mapped id.
    for (final Map<String, Object?> row in tables['questions']!) {
      final int backupId = row['id'] as int;
      final int mappedQuestionId = questionIdMap[backupId]!;
      await _mergeQuestionHistory(
        txn,
        mappedQuestionId: mappedQuestionId,
        backupStats: backupStatsByQuestion[backupId],
        backupAttempts:
            attemptsByQuestion[backupId] ?? const <Map<String, Object?>>[],
        localStatsByQuestion: localStatsByQuestion,
        localAttemptCounts: localAttemptCounts,
        usedAttemptIds: usedAttemptIds,
        masteryThreshold: masteryThreshold,
      );
    }

    // 4. Study groups: identity is (mapped bank, normalized name). Existing
    // local groups are preserved untouched.
    for (final Map<String, Object?> row in tables['study_groups']!) {
      final int backupId = row['id'] as int;
      final int mappedBankId = bankIdMap[row['bank_id'] as int]!;
      final String name = _normalized(row['name'] as String);
      int? matched;
      final Map<String, Object?>? sameId = localGroupById[backupId];
      if (sameId != null &&
          !claimedLocalGroups.contains(backupId) &&
          sameId['bank_id'] == mappedBankId &&
          _normalized(sameId['name'] as String) == name) {
        matched = backupId;
      } else {
        final List<int>? candidates =
            localGroupsByName[_groupKey(mappedBankId, name)];
        if (candidates != null) {
          for (final int candidate in candidates) {
            if (!claimedLocalGroups.contains(candidate)) {
              matched = candidate;
              break;
            }
          }
        }
      }
      if (matched != null) {
        claimedLocalGroups.add(matched);
        groupIdMap[backupId] = matched;
        continue;
      }
      final Map<String, Object?> insert = Map<String, Object?>.of(row);
      insert['bank_id'] = mappedBankId;
      if (usedGroupIds.contains(backupId)) insert.remove('id');
      final int newId = await txn.insert('study_groups', insert);
      usedGroupIds.add(newId);
      groupIdMap[backupId] = newId;
    }

    // 5. Group memberships: remap both sides and never duplicate or remove an
    // existing membership. Existing groups get new memberships appended.
    for (final Map<String, Object?> row in tables['group_questions']!) {
      final int mappedGroupId = groupIdMap[row['group_id'] as int]!;
      final int mappedQuestionId = questionIdMap[row['question_id'] as int]!;
      final String key = _membershipKey(mappedGroupId, mappedQuestionId);
      if (!existingMemberships.add(key)) continue;
      int position = row['position'] as int;
      if (groupsWithLocalMemberships.contains(mappedGroupId)) {
        position = (maxPositionByGroup[mappedGroupId] ?? -1) + 1;
      }
      final int? current = maxPositionByGroup[mappedGroupId];
      if (current == null || position > current) {
        maxPositionByGroup[mappedGroupId] = position;
      }
      await txn.insert('group_questions', <String, Object?>{
        'group_id': mappedGroupId,
        'question_id': mappedQuestionId,
        'position': position,
      });
    }
  }

  Future<void> _mergeQuestionHistory(
    Transaction txn, {
    required int mappedQuestionId,
    required Map<String, Object?>? backupStats,
    required List<Map<String, Object?>> backupAttempts,
    required Map<int, Map<String, Object?>> localStatsByQuestion,
    required Map<int, Map<String, int>> localAttemptCounts,
    required Set<int> usedAttemptIds,
    required int masteryThreshold,
  }) async {
    final Map<String, int> localCounts = localAttemptCounts.putIfAbsent(
      mappedQuestionId,
      () => <String, int>{},
    );
    final List<Map<String, Object?>> sortedBackup =
        List<Map<String, Object?>>.of(
      backupAttempts,
    )..sort(_compareAttempts);
    final Map<String, int> backupCounts = <String, int>{};
    for (final Map<String, Object?> row in sortedBackup) {
      final String signature = _attemptSignature(
        row['attempted_at'] as int,
        row['selected_index'] as int,
        row['is_correct'] as int,
      );
      backupCounts[signature] = (backupCounts[signature] ?? 0) + 1;
    }

    // Attempts are matched as a multiset per signature, not as a set: two
    // independent attempts with identical timestamps and answers inside one
    // backup are both preserved, while restoring the same backup again matches
    // the already-present copies and inserts nothing.
    final Map<String, int> matched = <String, int>{};
    final List<Map<String, Object?>> missing = <Map<String, Object?>>[];
    for (final Map<String, Object?> row in sortedBackup) {
      final String signature = _attemptSignature(
        row['attempted_at'] as int,
        row['selected_index'] as int,
        row['is_correct'] as int,
      );
      final int alreadyLocal = localCounts[signature] ?? 0;
      final int consumed = matched[signature] ?? 0;
      if (consumed < alreadyLocal) {
        matched[signature] = consumed + 1;
        continue;
      }
      missing.add(row);
    }
    for (final MapEntry<String, int> entry in backupCounts.entries) {
      final int existing = localCounts[entry.key] ?? 0;
      if (entry.value > existing) localCounts[entry.key] = entry.value;
    }

    for (final Map<String, Object?> row in missing) {
      final Map<String, Object?> insert = Map<String, Object?>.of(row);
      insert['question_id'] = mappedQuestionId;
      final int attemptId = row['id'] as int;
      if (usedAttemptIds.contains(attemptId)) insert.remove('id');
      final int insertedId = await txn.insert('attempts', insert);
      usedAttemptIds.add(insertedId);
    }

    final Map<String, Object?>? local = localStatsByQuestion[mappedQuestionId];
    if (local == null) {
      if (backupStats != null) {
        final Map<String, Object?> insert =
            Map<String, Object?>.of(backupStats);
        insert['question_id'] = mappedQuestionId;
        await txn.insert('question_stats', insert);
        localStatsByQuestion[mappedQuestionId] = insert;
      } else if (missing.isNotEmpty) {
        final Map<String, Object?> computed = _statsFromAttempts(
          mappedQuestionId,
          missing,
          masteryThreshold,
        );
        await txn.insert('question_stats', computed);
        localStatsByQuestion[mappedQuestionId] = computed;
      }
      return;
    }
    if (missing.isEmpty) return;

    final Map<String, Object?> merged = _mergeStatsWithMissingAttempts(
      local,
      mappedQuestionId,
      missing,
      backupStats,
      masteryThreshold,
    );
    await txn.update(
      'question_stats',
      merged,
      where: 'question_id = ?',
      whereArgs: <Object?>[mappedQuestionId],
    );
    localStatsByQuestion[mappedQuestionId] = merged;
  }

  Map<String, Object?> _mergeStatsWithMissingAttempts(
    Map<String, Object?> local,
    int questionId,
    List<Map<String, Object?>> missingAttempts,
    Map<String, Object?>? backupStats,
    int masteryThreshold,
  ) {
    final int localLast = local['last_attempted_at'] as int? ?? 0;
    final bool hadLocalLast = local['last_attempted_at'] != null;
    int addedCorrect = 0;
    int addedFirst = missingAttempts.first['attempted_at'] as int;
    int addedLast = missingAttempts.first['attempted_at'] as int;
    for (final Map<String, Object?> attempt in missingAttempts) {
      if ((attempt['is_correct'] as int) == 1) addedCorrect++;
      final int at = attempt['attempted_at'] as int;
      if (at < addedFirst) addedFirst = at;
      if (at > addedLast) addedLast = at;
    }

    int? firstAttemptedAt = _minInt(
      local['first_attempted_at'] as int?,
      addedFirst,
    );
    int? lastAttemptedAt = _maxInt(
      local['last_attempted_at'] as int?,
      addedLast,
    );
    if (backupStats != null) {
      firstAttemptedAt = _minInt(
        firstAttemptedAt,
        backupStats['first_attempted_at'] as int?,
      );
      lastAttemptedAt = _maxInt(
        lastAttemptedAt,
        backupStats['last_attempted_at'] as int?,
      );
    }

    // Only attempts newer than (or simultaneous with) the local last answer
    // may advance the local streak and mastery; older historical attempts are
    // added to cumulative counts without rewinding newer local progress.
    QuestionStats streakState = _statsFromRow(local, questionId);
    for (final Map<String, Object?> attempt in missingAttempts) {
      final int at = attempt['attempted_at'] as int;
      if (!hadLocalLast || at >= localLast) {
        streakState = _engine.applyAnswer(
          stats: streakState,
          questionId: questionId,
          correct: (attempt['is_correct'] as int) == 1,
          selectedIndex: attempt['selected_index'] as int,
          now: DateTime.fromMillisecondsSinceEpoch(at),
          masteryThreshold: masteryThreshold,
        );
      }
    }

    int? lastSelectedIndex = local['last_selected_index'] as int?;
    if (!hadLocalLast ||
        (lastAttemptedAt != null && lastAttemptedAt > localLast)) {
      Map<String, Object?>? latest;
      for (final Map<String, Object?> attempt in missingAttempts) {
        if (attempt['attempted_at'] == lastAttemptedAt) latest = attempt;
      }
      if (latest != null) {
        final int selected = latest['selected_index'] as int;
        lastSelectedIndex = selected >= 0 ? selected : null;
      } else if (backupStats != null &&
          backupStats['last_attempted_at'] == lastAttemptedAt) {
        final int? selected = backupStats['last_selected_index'] as int?;
        lastSelectedIndex = selected != null && selected >= 0 ? selected : null;
      }
    }

    final int total = (local['total_attempts'] as int) + missingAttempts.length;
    return <String, Object?>{
      'question_id': questionId,
      'total_attempts': total,
      'correct_attempts': (local['correct_attempts'] as int) + addedCorrect,
      'incorrect_attempts': (local['incorrect_attempts'] as int) +
          (missingAttempts.length - addedCorrect),
      'consecutive_correct': streakState.consecutiveCorrect,
      'consecutive_incorrect': streakState.consecutiveIncorrect,
      'is_mastered': streakState.isMastered ? 1 : 0,
      'last_attempted_at': lastAttemptedAt,
      'last_selected_index': lastSelectedIndex,
      'first_attempted_at': firstAttemptedAt,
    };
  }

  Map<String, Object?> _statsFromAttempts(
    int questionId,
    List<Map<String, Object?>> attempts,
    int masteryThreshold,
  ) {
    QuestionStats? state;
    for (final Map<String, Object?> attempt in attempts) {
      state = _engine.applyAnswer(
        stats: state,
        questionId: questionId,
        correct: (attempt['is_correct'] as int) == 1,
        selectedIndex: attempt['selected_index'] as int,
        now: DateTime.fromMillisecondsSinceEpoch(
          attempt['attempted_at'] as int,
        ),
        masteryThreshold: masteryThreshold,
      );
    }
    final QuestionStats stats = state!;
    return <String, Object?>{
      'question_id': questionId,
      'total_attempts': stats.totalAttempts,
      'correct_attempts': stats.correctAttempts,
      'incorrect_attempts': stats.incorrectAttempts,
      'consecutive_correct': stats.consecutiveCorrect,
      'consecutive_incorrect': stats.consecutiveIncorrect,
      'is_mastered': stats.isMastered ? 1 : 0,
      'last_attempted_at': stats.lastAttemptedAt?.millisecondsSinceEpoch,
      'last_selected_index':
          stats.lastSelectedIndex != null && stats.lastSelectedIndex! >= 0
              ? stats.lastSelectedIndex
              : null,
      'first_attempted_at': stats.firstAttemptedAt?.millisecondsSinceEpoch,
    };
  }

  QuestionStats _statsFromRow(
    Map<String, Object?> row,
    int questionId,
  ) {
    return QuestionStats(
      questionId: questionId,
      totalAttempts: row['total_attempts'] as int,
      correctAttempts: row['correct_attempts'] as int,
      incorrectAttempts: row['incorrect_attempts'] as int,
      consecutiveCorrect: row['consecutive_correct'] as int,
      consecutiveIncorrect: row['consecutive_incorrect'] as int,
      isMastered: (row['is_mastered'] as int) == 1,
      lastAttemptedAt: _dateFromInt(row['last_attempted_at'] as int?),
      lastSelectedIndex: row['last_selected_index'] as int?,
      firstAttemptedAt: _dateFromInt(row['first_attempted_at'] as int?),
    );
  }

  DateTime? _dateFromInt(int? value) =>
      value == null ? null : DateTime.fromMillisecondsSinceEpoch(value);

  int? _minInt(int? a, int? b) {
    if (a == null) return b;
    if (b == null) return a;
    return a < b ? a : b;
  }

  int? _maxInt(int? a, int? b) {
    if (a == null) return b;
    if (b == null) return a;
    return a > b ? a : b;
  }

  int _compareAttempts(Map<String, Object?> a, Map<String, Object?> b) {
    final int byTime =
        (a['attempted_at'] as int).compareTo(b['attempted_at'] as int);
    if (byTime != 0) return byTime;
    return (a['id'] as int).compareTo(b['id'] as int);
  }

  String _attemptSignature(int attemptedAt, int selectedIndex, int isCorrect) =>
      '$attemptedAt\u0000$selectedIndex\u0000$isCorrect';

  String _normalized(String value) => value.trim().toLowerCase();

  String _groupKey(int bankId, String name) =>
      '$bankId\u0000${_normalized(name)}';

  String _membershipKey(int groupId, int questionId) =>
      '$groupId\u0000$questionId';
}

/// A restore failure with a stable code the UI can localise.
class BackupException implements Exception {
  const BackupException(this.code);
  final String code;

  @override
  String toString() => 'BackupException($code)';
}
