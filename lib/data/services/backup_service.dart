import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../../core/constants/app_constants.dart';
import '../../domain/entities/app_preferences.dart';
import '../../domain/entities/app_settings.dart';
import '../../domain/entities/question_stats.dart';
import '../../domain/entities/study_mode.dart';
import '../../domain/services/learning_engine.dart';
import '../database/app_database.dart';
import '../repositories/settings_repository.dart';

/// Whole-database backup and restore as one self-describing JSON document.
///
/// Legacy `KHIARATI_BACKUP_V1` documents (no `schemaVersion`) remain accepted;
/// current exports add `schemaVersion: 2`, the app version and non-secret
/// settings preferences. API keys never enter shared preferences, SQLite or
/// backups — they live only in flutter_secure_storage.
///
/// Restore is deliberately **additive**: existing local rows are never deleted
/// or overwritten. Backup rows are matched against existing logical records,
/// new rows are inserted with their foreign keys remapped when IDs collide, and
/// duplicate attempts are skipped as a multiset so restoring the same backup
/// twice is safe. The database write is one transaction; any validation or
/// database error rolls back completely.
class BackupService {
  BackupService(this._appDatabase, {SettingsRepository? settings})
      : _settings = settings;

  final AppDatabase _appDatabase;
  final SettingsRepository? _settings;

  static const LearningEngine _engine = LearningEngine();

  /// Parent-before-child order used for export, insert and restore.
  static const List<String> _tables = <String>[
    'materials',
    'sources',
    'banks',
    'chapters',
    'lectures',
    'questions',
    'options',
    'question_stats',
    'attempts',
    'study_groups',
    'group_questions',
    'notes',
    'bookmarks',
    'terms',
    'flashcards',
    'flashcard_reviews',
    'exams',
    'exam_questions',
  ];

  /// Tables exported by every historical backup version. Missing optional
  /// tables are treated as empty and never cause local rows to be removed.
  static const Set<String> _coreTables = <String>{
    'banks',
    'questions',
    'options',
    'question_stats',
    'attempts',
  };

  static const Map<String, List<String>> _columns = <String, List<String>>{
    'materials': <String>[
      'id',
      'title',
      'description',
      'source_kind',
      'source_text',
      'source_file_name',
      'source_file_path',
      'icon',
      'created_at',
      'updated_at',
    ],
    'sources': <String>[
      'id',
      'material_id',
      'kind',
      'title',
      'text',
      'file_name',
      'file_path',
      'created_at',
      'updated_at',
    ],
    'banks': <String>[
      'id',
      'material_id',
      'title',
      'description',
      'language',
      'question_type',
      'resource_kind',
      'target_count',
      'created_at',
      'updated_at',
    ],
    'chapters': <String>[
      'id',
      'bank_id',
      'title',
      'description',
      'position',
      'created_at',
      'updated_at',
    ],
    'lectures': <String>[
      'id',
      'chapter_id',
      'title',
      'description',
      'position',
      'created_at',
      'updated_at',
    ],
    'questions': <String>[
      'id',
      'bank_id',
      'external_id',
      'text',
      'correct_index',
      'explanation',
      'answer_text',
      'accepted_answers',
      'learning_objective',
      'source_language',
      'target_language',
      'dedupe_key',
      'topic',
      'difficulty',
      'lecture_id',
      'question_type',
      'is_deleted',
      'created_at',
      'updated_at',
    ],
    'options': <String>['id', 'question_id', 'position', 'text'],
    'question_stats': <String>[
      'question_id',
      'total_attempts',
      'correct_attempts',
      'incorrect_attempts',
      'consecutive_correct',
      'consecutive_incorrect',
      'is_mastered',
      'last_attempted_at',
      'last_selected_index',
      'first_attempted_at',
    ],
    'attempts': <String>[
      'id',
      'question_id',
      'selected_index',
      'is_correct',
      'attempted_at',
    ],
    'study_groups': <String>[
      'id',
      'bank_id',
      'name',
      'description',
      'color',
      'icon',
      'position',
      'session_count',
      'last_studied_at',
      'created_at',
      'updated_at',
    ],
    'group_questions': <String>['group_id', 'question_id', 'position'],
    'notes': <String>[
      'id',
      'bank_id',
      'lecture_id',
      'chapter_id',
      'question_id',
      'title',
      'body',
      'created_at',
      'updated_at',
    ],
    'bookmarks': <String>['id', 'question_id', 'created_at'],
    'terms': <String>[
      'id',
      'bank_id',
      'lecture_id',
      'term_ar',
      'term_en',
      'note',
      'created_at',
      'updated_at',
    ],
    'flashcards': <String>[
      'id',
      'bank_id',
      'lecture_id',
      'front',
      'back',
      'explanation',
      'created_at',
      'updated_at',
    ],
    'flashcard_reviews': <String>[
      'flashcard_id',
      'known_count',
      'unknown_count',
      'consecutive_known',
      'is_mastered',
      'last_reviewed_at',
    ],
    'exams': <String>[
      'id',
      'bank_id',
      'bank_title',
      'subject_scope',
      'total_questions',
      'correct_count',
      'answered_count',
      'duration_seconds',
      'started_at',
      'finished_at',
    ],
    'exam_questions': <String>[
      'id',
      'exam_id',
      'question_id',
      'question_text',
      'topic',
      'selected_index',
      'correct_index',
      'is_correct',
      'position',
    ],
  };

  static const Map<String, Map<String, Object?>> _defaults =
      <String, Map<String, Object?>>{
    'materials': <String, Object?>{
      'description': '',
      'source_kind': '',
      'source_text': '',
      'source_file_name': '',
      'source_file_path': '',
      'icon': '',
    },
    'sources': <String, Object?>{
      'kind': 'text',
      'title': '',
      'text': '',
      'file_name': '',
      'file_path': '',
    },
    'banks': <String, Object?>{
      'material_id': null,
      'description': '',
      'language': 'en',
      'question_type': 'multipleChoice',
      'resource_kind': 'questions',
      'target_count': 0,
    },
    'chapters': <String, Object?>{
      'description': '',
      'position': 0,
    },
    'lectures': <String, Object?>{
      'description': '',
      'position': 0,
    },
    'questions': <String, Object?>{
      'explanation': '',
      'answer_text': '',
      'accepted_answers': '[]',
      'learning_objective': '',
      'source_language': '',
      'target_language': '',
      'dedupe_key': '',
      'topic': '',
      'difficulty': 'unspecified',
      'lecture_id': null,
      'question_type': 'mcq',
      'is_deleted': 0,
    },
    'question_stats': <String, Object?>{
      'last_attempted_at': null,
      'last_selected_index': null,
      'first_attempted_at': null,
    },
    'study_groups': <String, Object?>{
      'description': '',
      'color': null,
      'icon': null,
      'position': 0,
      'session_count': 0,
      'last_studied_at': null,
    },
    'group_questions': <String, Object?>{'position': 0},
    'notes': <String, Object?>{
      'lecture_id': null,
      'chapter_id': null,
      'question_id': null,
      'body': '',
    },
    'terms': <String, Object?>{'lecture_id': null, 'note': ''},
    'flashcards': <String, Object?>{'lecture_id': null, 'explanation': ''},
    'flashcard_reviews': <String, Object?>{
      'known_count': 0,
      'unknown_count': 0,
      'consecutive_known': 0,
      'is_mastered': 0,
      'last_reviewed_at': null,
    },
    'exams': <String, Object?>{'bank_id': null, 'subject_scope': ''},
    'exam_questions': <String, Object?>{
      'question_id': null,
      'topic': '',
      'selected_index': null,
      'is_correct': 0,
      'position': 0,
    },
  };

  static const Map<String, List<String>> _primaryKeys = <String, List<String>>{
    'materials': <String>['id'],
    'sources': <String>['id'],
    'banks': <String>['id'],
    'chapters': <String>['id'],
    'lectures': <String>['id'],
    'questions': <String>['id'],
    'options': <String>['id'],
    'question_stats': <String>['question_id'],
    'attempts': <String>['id'],
    'study_groups': <String>['id'],
    'group_questions': <String>['group_id', 'question_id'],
    'notes': <String>['id'],
    'bookmarks': <String>['id'],
    'terms': <String>['id'],
    'flashcards': <String>['id'],
    'flashcard_reviews': <String>['flashcard_id'],
    'exams': <String>['id'],
    'exam_questions': <String>['id'],
  };

  Future<String> export() async {
    final Map<String, Object?> tables = <String, Object?>{};
    for (final String table in _tables) {
      tables[table] = await _appDatabase.db.query(table);
    }
    final Map<String, Object?> payload = <String, Object?>{
      'format': AppConstants.backupFormatId,
      'schemaVersion': AppConstants.backupSchemaVersion,
      'version': AppConstants.databaseVersion,
      'appVersion': AppConstants.appVersion,
      'exportedAt': DateTime.now().millisecondsSinceEpoch,
      'preferences': await _exportPreferences(),
      'tables': tables,
    };
    final String encoded = const JsonEncoder.withIndent('  ').convert(payload);
    // Verify our own output is valid, parseable JSON before handing it out.
    jsonDecode(encoded);
    return encoded;
  }

  Future<Map<String, Object?>?> _exportPreferences() async {
    final SettingsRepository? repo = _settings;
    if (repo == null) return null;
    final AppSettings s = await repo.load();
    return <String, Object?>{
      'language': s.language.name,
      'theme': s.theme.name,
      'masteryThreshold': s.masteryThreshold,
      'defaultStudyMode': s.defaultStudyMode.name,
      'randomOrder': s.randomOrder,
    };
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

  /// Analyzes [raw] without changing the database. The merge is simulated in a
  /// transaction that is always rolled back, so the preview counts are exactly
  /// what [restore] would add or skip for the current local data.
  Future<BackupPreview> preview(String raw) async {
    final _ParsedBackup parsed = _parse(raw);
    final AppSettings? currentSettings =
        _settings == null ? null : await _settings!.load();
    final int masteryThreshold = parsed.settings?.masteryThreshold ??
        currentSettings?.masteryThreshold ??
        AppConstants.defaultMasteryThreshold;
    final BackupRestoreReport report = await _dryRunMerge(
      parsed,
      masteryThreshold: masteryThreshold,
    );
    bool preferencesChanged = false;
    if (parsed.settings != null && currentSettings != null) {
      preferencesChanged = !_sameSettings(currentSettings, parsed.settings!);
    }
    final List<BackupTablePreview> tablePreviews = <BackupTablePreview>[
      for (final String table in _tables)
        report.tables[table] ??
            BackupTablePreview(
              table: table,
              incoming: 0,
              newRows: 0,
              existingRows: 0,
              conflicts: 0,
            ),
    ];
    return BackupPreview(
      schemaVersion: parsed.schemaVersion,
      databaseVersion: parsed.databaseVersion,
      appVersion: parsed.appVersion,
      tables: tablePreviews,
      totalNew: report.added,
      totalExisting: report.existing,
      totalConflicts: report.conflicts,
      settings: parsed.settings,
      preferencesChanged: preferencesChanged,
    );
  }

  Future<BackupRestoreReport> _dryRunMerge(
    _ParsedBackup parsed, {
    required int masteryThreshold,
  }) async {
    try {
      await _appDatabase.db.transaction<BackupRestoreReport>(
        (Transaction txn) async {
          final BackupRestoreReport report = await _mergeInto(
            txn,
            parsed,
            masteryThreshold: masteryThreshold,
          );
          throw _PreviewRollback(report);
        },
      );
    } on _PreviewRollback catch (rollback) {
      return rollback.report;
    } on DatabaseException {
      throw const BackupException('invalid');
    }
    throw StateError('Preview transaction did not roll back');
  }

  /// Validates [raw] and merges it additively into the library. Existing local
  /// rows are never deleted or overwritten; [replace] is accepted only for
  /// source compatibility and is intentionally ignored (restore is always an
  /// additive merge).
  Future<BackupRestoreReport> restore(
    String raw, {
    bool replace = false,
  }) async {
    final _ParsedBackup parsed = _parse(raw);
    final int masteryThreshold = parsed.settings?.masteryThreshold ??
        (_settings == null
            ? AppConstants.defaultMasteryThreshold
            : (await _settings!.load()).masteryThreshold);
    final BackupRestoreReport report;
    try {
      report = await _appDatabase.db.transaction<BackupRestoreReport>(
        (Transaction txn) => _mergeInto(
          txn,
          parsed,
          masteryThreshold: masteryThreshold,
        ),
      );
    } on DatabaseException {
      throw const BackupException('invalid');
    }

    if (parsed.settings != null && _settings != null) {
      // Apply restored non-secret preferences only after the DB commit succeeds.
      await _settings.save(parsed.settings!);
    }
    return report;
  }

  // -------------------------------------------------------------------------
  // Parsing and validation
  // -------------------------------------------------------------------------

  _ParsedBackup _parse(String raw) {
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
    if (rawVersion != null) {
      if (rawVersion is! int ||
          rawVersion < 1 ||
          rawVersion > AppConstants.databaseVersion) {
        throw const BackupException('version');
      }
    }
    final int? dbVersion = rawVersion is int ? rawVersion : null;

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
      final Object? rows = rawTables[table];
      if (rows == null) {
        if (_coreTables.contains(table)) {
          throw BackupException('table:$table');
        }
        tables[table] = <Map<String, Object?>>[];
        continue;
      }
      if (rows is! List) throw BackupException('table:$table');
      final List<Map<String, Object?>> parsedRows = <Map<String, Object?>>[];
      for (final Object? row in rows) {
        if (row is! Map) throw BackupException('table:$table');
        parsedRows.add(_normalizeRow(table, _stringKeyed(row)));
      }
      tables[table] = parsedRows;
    }

    _validateTables(tables);

    int? schemaVersion;
    final Object? rawSchemaVersion = root['schemaVersion'];
    if (rawSchemaVersion != null) {
      if (rawSchemaVersion is! int ||
          rawSchemaVersion < 1 ||
          rawSchemaVersion > AppConstants.backupSchemaVersion) {
        throw const BackupException('version');
      }
      schemaVersion = rawSchemaVersion;
    }
    String? appVersion;
    final Object? rawAppVersion = root['appVersion'];
    if (rawAppVersion != null) {
      if (rawAppVersion is! String) throw const BackupException('format');
      appVersion = rawAppVersion;
    }

    AppSettings? settings;
    final Object? rawPrefs = root['preferences'];
    if (rawPrefs != null) {
      if (rawPrefs is! Map) throw const BackupException('preferences');
      final Map<String, Object?> prefs = _stringKeyed(rawPrefs);
      String? languageName;
      if (prefs['language'] != null) {
        if (prefs['language'] is! String) {
          throw const BackupException('preferences');
        }
        languageName = prefs['language'] as String;
      }
      String? themeName;
      if (prefs['theme'] != null) {
        if (prefs['theme'] is! String) {
          throw const BackupException('preferences');
        }
        themeName = prefs['theme'] as String;
      }
      int threshold = AppConstants.defaultMasteryThreshold;
      if (prefs['masteryThreshold'] != null) {
        if (prefs['masteryThreshold'] is! int) {
          throw const BackupException('preferences');
        }
        final int rawThreshold = prefs['masteryThreshold'] as int;
        if (AppConstants.masteryThresholdOptions.contains(rawThreshold)) {
          threshold = rawThreshold;
        }
      }
      String? defaultModeName;
      if (prefs['defaultStudyMode'] != null) {
        if (prefs['defaultStudyMode'] is! String) {
          throw const BackupException('preferences');
        }
        defaultModeName = prefs['defaultStudyMode'] as String;
      }
      bool randomOrder = false;
      if (prefs['randomOrder'] != null) {
        if (prefs['randomOrder'] is! bool) {
          throw const BackupException('preferences');
        }
        randomOrder = prefs['randomOrder'] as bool;
      }
      settings = AppSettings(
        language: AppLanguage.fromName(languageName),
        theme: ThemePreference.fromName(themeName),
        masteryThreshold: threshold,
        defaultStudyMode: StudyMode.fromName(defaultModeName),
        randomOrder: randomOrder,
        showOnboarding: false,
      );
    }

    return _ParsedBackup(
      schemaVersion: schemaVersion ?? 1,
      databaseVersion: dbVersion,
      appVersion: appVersion,
      tables: tables,
      settings: settings,
    );
  }

  Map<String, Object?> _normalizeRow(
    String table,
    Map<String, Object?> raw,
  ) {
    final List<String> columns = _columns[table]!;
    for (final String key in raw.keys) {
      if (!columns.contains(key)) {
        throw BackupException('table:$table');
      }
    }
    final Map<String, Object?> defaults =
        _defaults[table] ?? const <String, Object?>{};
    final Map<String, Object?> out = <String, Object?>{};
    for (final String column in columns) {
      if (raw.containsKey(column)) {
        out[column] = raw[column];
      } else if (defaults.containsKey(column)) {
        out[column] = defaults[column];
      } else {
        throw BackupException('table:$table');
      }
    }
    return out;
  }

  void _validateTables(
    Map<String, List<Map<String, Object?>>> tables,
  ) {
    final Set<int> materialIds = <int>{};
    for (final Map<String, Object?> row in tables['materials']!) {
      final int id = _positiveInt(row, 'id', 'materials');
      if (!materialIds.add(id)) {
        throw const BackupException('duplicate:materials');
      }
      _string(row, 'title', 'materials');
      _string(row, 'description', 'materials');
      _string(row, 'source_kind', 'materials');
      _string(row, 'source_text', 'materials');
      _string(row, 'source_file_name', 'materials');
      _string(row, 'source_file_path', 'materials');
      _string(row, 'icon', 'materials');
      _int(row, 'created_at', 'materials');
      _int(row, 'updated_at', 'materials');
    }

    final Set<int> sourceIds = <int>{};
    for (final Map<String, Object?> row in tables['sources']!) {
      final int id = _positiveInt(row, 'id', 'sources');
      if (!sourceIds.add(id)) {
        throw const BackupException('duplicate:sources');
      }
      final int materialId = _positiveInt(row, 'material_id', 'sources');
      if (!materialIds.contains(materialId)) {
        throw const BackupException('reference:sources');
      }
      _string(row, 'kind', 'sources');
      _string(row, 'title', 'sources');
      _string(row, 'text', 'sources');
      _string(row, 'file_name', 'sources');
      _string(row, 'file_path', 'sources');
      _int(row, 'created_at', 'sources');
      _int(row, 'updated_at', 'sources');
    }

    final Set<int> bankIds = <int>{};
    for (final Map<String, Object?> row in tables['banks']!) {
      final int id = _positiveInt(row, 'id', 'banks');
      if (!bankIds.add(id)) {
        throw const BackupException('duplicate:banks');
      }
      final int? materialId = _nullablePositiveInt(row, 'material_id', 'banks');
      if (materialId != null && !materialIds.contains(materialId)) {
        throw const BackupException('reference:banks');
      }
      _string(row, 'title', 'banks');
      _string(row, 'description', 'banks');
      _string(row, 'language', 'banks');
      _string(row, 'question_type', 'banks');
      _string(row, 'resource_kind', 'banks');
      _nonNegativeInt(row, 'target_count', 'banks');
      _int(row, 'created_at', 'banks');
      _int(row, 'updated_at', 'banks');
    }

    final Set<int> chapterIds = <int>{};
    for (final Map<String, Object?> row in tables['chapters']!) {
      final int id = _positiveInt(row, 'id', 'chapters');
      if (!chapterIds.add(id)) {
        throw const BackupException('duplicate:chapters');
      }
      final int bankId = _positiveInt(row, 'bank_id', 'chapters');
      if (!bankIds.contains(bankId)) {
        throw const BackupException('reference:chapters');
      }
      _string(row, 'title', 'chapters');
      _string(row, 'description', 'chapters');
      _nonNegativeInt(row, 'position', 'chapters');
      _int(row, 'created_at', 'chapters');
      _int(row, 'updated_at', 'chapters');
    }

    final Set<int> lectureIds = <int>{};
    for (final Map<String, Object?> row in tables['lectures']!) {
      final int id = _positiveInt(row, 'id', 'lectures');
      if (!lectureIds.add(id)) {
        throw const BackupException('duplicate:lectures');
      }
      final int chapterId = _positiveInt(row, 'chapter_id', 'lectures');
      if (!chapterIds.contains(chapterId)) {
        throw const BackupException('reference:lectures');
      }
      _string(row, 'title', 'lectures');
      _string(row, 'description', 'lectures');
      _nonNegativeInt(row, 'position', 'lectures');
      _int(row, 'created_at', 'lectures');
      _int(row, 'updated_at', 'lectures');
    }

    final Set<int> questionIds = <int>{};
    final Set<String> questionKeys = <String>{};
    final Set<String> dedupeKeys = <String>{};
    final Set<int> validLectureIds = lectureIds;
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
      _string(row, 'answer_text', 'questions');
      _string(row, 'accepted_answers', 'questions');
      _string(row, 'learning_objective', 'questions');
      _string(row, 'source_language', 'questions');
      _string(row, 'target_language', 'questions');
      final String dedupe = _string(row, 'dedupe_key', 'questions');
      if (dedupe.isNotEmpty && !dedupeKeys.add('$bankId\u0000$dedupe')) {
        throw const BackupException('duplicate:questions');
      }
      _string(row, 'topic', 'questions');
      _string(row, 'difficulty', 'questions');
      final int? lectureId =
          _nullablePositiveInt(row, 'lecture_id', 'questions');
      if (lectureId != null && !validLectureIds.contains(lectureId)) {
        throw const BackupException('reference:questions');
      }
      _string(row, 'question_type', 'questions');
      _flag(row, 'is_deleted', 'questions');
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
      _nullableNonNegativeInt(
        row,
        'last_selected_index',
        'question_stats',
      );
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

    final Set<int> noteIds = <int>{};
    for (final Map<String, Object?> row in tables['notes']!) {
      final int id = _positiveInt(row, 'id', 'notes');
      if (!noteIds.add(id)) throw const BackupException('duplicate:notes');
      final int bankId = _positiveInt(row, 'bank_id', 'notes');
      if (!bankIds.contains(bankId)) {
        throw const BackupException('reference:notes');
      }
      final int? lectureId = _nullablePositiveInt(row, 'lecture_id', 'notes');
      if (lectureId != null && !lectureIds.contains(lectureId)) {
        throw const BackupException('reference:notes');
      }
      final int? chapterId = _nullablePositiveInt(row, 'chapter_id', 'notes');
      if (chapterId != null && !chapterIds.contains(chapterId)) {
        throw const BackupException('reference:notes');
      }
      final int? questionId = _nullablePositiveInt(row, 'question_id', 'notes');
      if (questionId != null && !questionIds.contains(questionId)) {
        throw const BackupException('reference:notes');
      }
      _string(row, 'title', 'notes');
      _string(row, 'body', 'notes');
      _int(row, 'created_at', 'notes');
      _int(row, 'updated_at', 'notes');
    }

    final Set<int> bookmarkIds = <int>{};
    final Set<int> bookmarkedQuestionIds = <int>{};
    for (final Map<String, Object?> row in tables['bookmarks']!) {
      final int id = _positiveInt(row, 'id', 'bookmarks');
      if (!bookmarkIds.add(id)) {
        throw const BackupException('duplicate:bookmarks');
      }
      final int questionId = _positiveInt(row, 'question_id', 'bookmarks');
      if (!questionIds.contains(questionId)) {
        throw const BackupException('reference:bookmarks');
      }
      if (!bookmarkedQuestionIds.add(questionId)) {
        throw const BackupException('duplicate:bookmarks');
      }
      _int(row, 'created_at', 'bookmarks');
    }

    final Set<int> termIds = <int>{};
    for (final Map<String, Object?> row in tables['terms']!) {
      final int id = _positiveInt(row, 'id', 'terms');
      if (!termIds.add(id)) throw const BackupException('duplicate:terms');
      final int bankId = _positiveInt(row, 'bank_id', 'terms');
      if (!bankIds.contains(bankId)) {
        throw const BackupException('reference:terms');
      }
      final int? lectureId = _nullablePositiveInt(row, 'lecture_id', 'terms');
      if (lectureId != null && !lectureIds.contains(lectureId)) {
        throw const BackupException('reference:terms');
      }
      _string(row, 'term_ar', 'terms');
      _string(row, 'term_en', 'terms');
      _string(row, 'note', 'terms');
      _int(row, 'created_at', 'terms');
      _int(row, 'updated_at', 'terms');
    }

    final Set<int> flashcardIds = <int>{};
    for (final Map<String, Object?> row in tables['flashcards']!) {
      final int id = _positiveInt(row, 'id', 'flashcards');
      if (!flashcardIds.add(id)) {
        throw const BackupException('duplicate:flashcards');
      }
      final int bankId = _positiveInt(row, 'bank_id', 'flashcards');
      if (!bankIds.contains(bankId)) {
        throw const BackupException('reference:flashcards');
      }
      final int? lectureId =
          _nullablePositiveInt(row, 'lecture_id', 'flashcards');
      if (lectureId != null && !lectureIds.contains(lectureId)) {
        throw const BackupException('reference:flashcards');
      }
      _string(row, 'front', 'flashcards');
      _string(row, 'back', 'flashcards');
      _string(row, 'explanation', 'flashcards');
      _int(row, 'created_at', 'flashcards');
      _int(row, 'updated_at', 'flashcards');
    }

    final Set<int> reviewFlashcardIds = <int>{};
    for (final Map<String, Object?> row in tables['flashcard_reviews']!) {
      final int flashcardId =
          _positiveInt(row, 'flashcard_id', 'flashcard_reviews');
      if (!reviewFlashcardIds.add(flashcardId)) {
        throw const BackupException('duplicate:flashcard_reviews');
      }
      if (!flashcardIds.contains(flashcardId)) {
        throw const BackupException('reference:flashcard_reviews');
      }
      _nonNegativeInt(row, 'known_count', 'flashcard_reviews');
      _nonNegativeInt(row, 'unknown_count', 'flashcard_reviews');
      _nonNegativeInt(row, 'consecutive_known', 'flashcard_reviews');
      _flag(row, 'is_mastered', 'flashcard_reviews');
      _nullableInt(row, 'last_reviewed_at', 'flashcard_reviews');
    }

    final Set<int> examIds = <int>{};
    for (final Map<String, Object?> row in tables['exams']!) {
      final int id = _positiveInt(row, 'id', 'exams');
      if (!examIds.add(id)) throw const BackupException('duplicate:exams');
      _nullablePositiveInt(row, 'bank_id', 'exams');
      _string(row, 'bank_title', 'exams');
      _string(row, 'subject_scope', 'exams');
      _nonNegativeInt(row, 'total_questions', 'exams');
      _nonNegativeInt(row, 'correct_count', 'exams');
      _nonNegativeInt(row, 'answered_count', 'exams');
      _nonNegativeInt(row, 'duration_seconds', 'exams');
      _int(row, 'started_at', 'exams');
      _int(row, 'finished_at', 'exams');
    }

    final Set<int> examQuestionIds = <int>{};
    for (final Map<String, Object?> row in tables['exam_questions']!) {
      final int id = _positiveInt(row, 'id', 'exam_questions');
      if (!examQuestionIds.add(id)) {
        throw const BackupException('duplicate:exam_questions');
      }
      final int examId = _positiveInt(row, 'exam_id', 'exam_questions');
      if (!examIds.contains(examId)) {
        throw const BackupException('reference:exam_questions');
      }
      _nullablePositiveInt(row, 'question_id', 'exam_questions');
      _string(row, 'question_text', 'exam_questions');
      _string(row, 'topic', 'exam_questions');
      _nullableInt(row, 'selected_index', 'exam_questions');
      _nonNegativeInt(row, 'correct_index', 'exam_questions');
      _flag(row, 'is_correct', 'exam_questions');
      _nonNegativeInt(row, 'position', 'exam_questions');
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

  int? _nullableInt(Map<String, Object?> row, String column, String table) {
    final Object? value = row[column];
    if (value == null) return null;
    if (value is! int) throw BackupException('table:$table');
    return value;
  }

  int? _nullablePositiveInt(
    Map<String, Object?> row,
    String column,
    String table,
  ) {
    final int? value = _nullableInt(row, column, table);
    if (value != null && value <= 0) throw BackupException('table:$table');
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

  bool _sameSettings(AppSettings a, AppSettings b) {
    return a.language == b.language &&
        a.theme == b.theme &&
        a.masteryThreshold == b.masteryThreshold &&
        a.defaultStudyMode == b.defaultStudyMode &&
        a.randomOrder == b.randomOrder;
  }

  // -------------------------------------------------------------------------
  // Additive merge
  // -------------------------------------------------------------------------

  Future<BackupRestoreReport> _mergeInto(
    Transaction txn,
    _ParsedBackup parsed, {
    required int masteryThreshold,
  }) async {
    final Map<String, int> added = <String, int>{
      for (final String table in _tables) table: 0,
    };
    final Map<String, int> existing = <String, int>{
      for (final String table in _tables) table: 0,
    };
    void recordNew(String table) => added[table] = added[table]! + 1;
    void recordExisting(String table) => existing[table] = existing[table]! + 1;

    // Load every local table once, inside the transaction.
    final Map<String, List<Map<String, Object?>>> localRows =
        <String, List<Map<String, Object?>>>{};
    final Map<String, Set<int>> usedIds = <String, Set<int>>{};
    for (final String table in _tables) {
      final List<Map<String, Object?>> rows = await txn.query(table);
      localRows[table] = rows;
      final Set<int> ids = <int>{};
      for (final Map<String, Object?> row in rows) {
        final List<String> pk = _primaryKeys[table]!;
        if (pk.length == 1 && row[pk.first] is int) {
          ids.add(row[pk.first] as int);
        }
      }
      usedIds[table] = ids;
    }

    final Map<int, int> materialIdMap = <int, int>{};
    final Map<int, int> bankIdMap = <int, int>{};
    final Map<int, int> chapterIdMap = <int, int>{};
    final Map<int, int> lectureIdMap = <int, int>{};
    final Map<int, int> questionIdMap = <int, int>{};
    final Map<int, int> groupIdMap = <int, int>{};
    final Map<int, int> flashcardIdMap = <int, int>{};
    final Map<int, int> examIdMap = <int, int>{};

    // 1. Materials: identity is the normalized title among unclaimed local
    // materials. Existing local content always wins.
    final Set<int> claimedMaterials = <int>{};
    final Map<String, List<Map<String, Object?>>> localMaterialsByTitle =
        <String, List<Map<String, Object?>>>{};
    final Map<int, Map<String, Object?>> localMaterialById =
        <int, Map<String, Object?>>{};
    for (final Map<String, Object?> row in localRows['materials']!) {
      final int id = row['id'] as int;
      localMaterialById[id] = row;
      localMaterialsByTitle
          .putIfAbsent(_normalized(row['title'] as String),
              () => <Map<String, Object?>>[])
          .add(row);
    }

    for (final Map<String, Object?> row in parsed.tables['materials']!) {
      final int backupId = row['id'] as int;
      final String title = _normalized(row['title'] as String);
      int? matched;
      final Map<String, Object?>? sameId = localMaterialById[backupId];
      if (sameId != null &&
          !claimedMaterials.contains(backupId) &&
          _normalized(sameId['title'] as String) == title) {
        matched = backupId;
      } else {
        for (final Map<String, Object?> candidate
            in localMaterialsByTitle[title] ?? const <Map<String, Object?>>[]) {
          final int candidateId = candidate['id'] as int;
          if (!claimedMaterials.contains(candidateId)) {
            matched = candidateId;
            break;
          }
        }
      }
      if (matched != null) {
        claimedMaterials.add(matched);
        materialIdMap[backupId] = matched;
        recordExisting('materials');
        continue;
      }
      final int newId = await _insertPreservingId(
        txn,
        'materials',
        row,
        usedIds['materials']!,
      );
      materialIdMap[backupId] = newId;
      recordNew('materials');
    }

    // 2. Sources: exact logical row match under the mapped material.
    final Map<int, int> sourceIdMap = <int, int>{};
    await _mergeLeafTable(
      txn,
      table: 'sources',
      rows: parsed.tables['sources']!,
      localRows: localRows['sources']!,
      usedIds: usedIds['sources']!,
      idMap: sourceIdMap,
      mapRefs: (Map<String, Object?> row) => <String, Object?>{
        ...row,
        'material_id': materialIdMap[row['material_id'] as int],
      },
      recordNew: () => recordNew('sources'),
      recordExisting: () => recordExisting('sources'),
    );

    // 3. Banks: identity is (mapped material, normalized title). Old backups
    // without a material_id get a material derived from the bank so the bank
    // remains visible in the modern subject hierarchy.
    final Set<int> claimedBanks = <int>{};
    final Map<String, List<Map<String, Object?>>> localBanksByKey =
        <String, List<Map<String, Object?>>>{};
    final Map<int, Map<String, Object?>> localBankById =
        <int, Map<String, Object?>>{};
    for (final Map<String, Object?> row in localRows['banks']!) {
      final int id = row['id'] as int;
      localBankById[id] = row;
      final int? materialId = row['material_id'] as int?;
      final String key = _bankKey(materialId, row['title'] as String);
      localBanksByKey.putIfAbsent(key, () => <Map<String, Object?>>[]).add(row);
    }

    for (final Map<String, Object?> row in parsed.tables['banks']!) {
      final int backupId = row['id'] as int;
      int? mappedMaterialId;
      final Object? rawMaterial = row['material_id'];
      if (rawMaterial is int) {
        mappedMaterialId = materialIdMap[rawMaterial]!;
      } else {
        mappedMaterialId = await _resolveLegacyMaterial(
          txn,
          row,
          localRows['materials']!,
          localMaterialsByTitle,
          claimedMaterials,
          usedIds['materials']!,
          recordNew: () => recordNew('materials'),
        );
      }
      final String title = _normalized(row['title'] as String);
      final String key = _bankKey(mappedMaterialId, title);
      int? matched;
      final Map<String, Object?>? sameId = localBankById[backupId];
      if (sameId != null &&
          !claimedBanks.contains(backupId) &&
          sameId['material_id'] == mappedMaterialId &&
          _normalized(sameId['title'] as String) == title) {
        matched = backupId;
      } else {
        for (final Map<String, Object?> candidate
            in localBanksByKey[key] ?? const <Map<String, Object?>>[]) {
          final int candidateId = candidate['id'] as int;
          if (!claimedBanks.contains(candidateId)) {
            matched = candidateId;
            break;
          }
        }
      }
      if (matched != null) {
        claimedBanks.add(matched);
        bankIdMap[backupId] = matched;
        recordExisting('banks');
        continue;
      }
      final int newId = await _insertPreservingId(
        txn,
        'banks',
        <String, Object?>{...row, 'material_id': mappedMaterialId},
        usedIds['banks']!,
      );
      bankIdMap[backupId] = newId;
      recordNew('banks');
    }

    // 4. Chapters and 5. Lectures.
    final Set<int> claimedChapters = <int>{};
    final Map<String, List<Map<String, Object?>>> localChaptersByKey =
        <String, List<Map<String, Object?>>>{};
    final Map<int, Map<String, Object?>> localChapterById =
        <int, Map<String, Object?>>{};
    for (final Map<String, Object?> row in localRows['chapters']!) {
      final int id = row['id'] as int;
      localChapterById[id] = row;
      final String key =
          _parentTitleKey(row['bank_id'] as int, row['title'] as String);
      localChaptersByKey
          .putIfAbsent(key, () => <Map<String, Object?>>[])
          .add(row);
    }
    for (final Map<String, Object?> row in parsed.tables['chapters']!) {
      final int backupId = row['id'] as int;
      final int mappedBankId = bankIdMap[row['bank_id'] as int]!;
      final String title = _normalized(row['title'] as String);
      final String key = _parentTitleKey(mappedBankId, title);
      int? matched;
      final Map<String, Object?>? sameId = localChapterById[backupId];
      if (sameId != null &&
          !claimedChapters.contains(backupId) &&
          sameId['bank_id'] == mappedBankId &&
          _normalized(sameId['title'] as String) == title) {
        matched = backupId;
      } else {
        for (final Map<String, Object?> candidate
            in localChaptersByKey[key] ?? const <Map<String, Object?>>[]) {
          final int candidateId = candidate['id'] as int;
          if (!claimedChapters.contains(candidateId)) {
            matched = candidateId;
            break;
          }
        }
      }
      if (matched != null) {
        claimedChapters.add(matched);
        chapterIdMap[backupId] = matched;
        recordExisting('chapters');
        continue;
      }
      final int newId = await _insertPreservingId(
        txn,
        'chapters',
        <String, Object?>{...row, 'bank_id': mappedBankId},
        usedIds['chapters']!,
      );
      chapterIdMap[backupId] = newId;
      recordNew('chapters');
    }

    final Set<int> claimedLectures = <int>{};
    final Map<String, List<Map<String, Object?>>> localLecturesByKey =
        <String, List<Map<String, Object?>>>{};
    final Map<int, Map<String, Object?>> localLectureById =
        <int, Map<String, Object?>>{};
    for (final Map<String, Object?> row in localRows['lectures']!) {
      final int id = row['id'] as int;
      localLectureById[id] = row;
      final String key =
          _parentTitleKey(row['chapter_id'] as int, row['title'] as String);
      localLecturesByKey
          .putIfAbsent(key, () => <Map<String, Object?>>[])
          .add(row);
    }
    for (final Map<String, Object?> row in parsed.tables['lectures']!) {
      final int backupId = row['id'] as int;
      final int mappedChapterId = chapterIdMap[row['chapter_id'] as int]!;
      final String title = _normalized(row['title'] as String);
      final String key = _parentTitleKey(mappedChapterId, title);
      int? matched;
      final Map<String, Object?>? sameId = localLectureById[backupId];
      if (sameId != null &&
          !claimedLectures.contains(backupId) &&
          sameId['chapter_id'] == mappedChapterId &&
          _normalized(sameId['title'] as String) == title) {
        matched = backupId;
      } else {
        for (final Map<String, Object?> candidate
            in localLecturesByKey[key] ?? const <Map<String, Object?>>[]) {
          final int candidateId = candidate['id'] as int;
          if (!claimedLectures.contains(candidateId)) {
            matched = candidateId;
            break;
          }
        }
      }
      if (matched != null) {
        claimedLectures.add(matched);
        lectureIdMap[backupId] = matched;
        recordExisting('lectures');
        continue;
      }
      final int newId = await _insertPreservingId(
        txn,
        'lectures',
        <String, Object?>{...row, 'chapter_id': mappedChapterId},
        usedIds['lectures']!,
      );
      lectureIdMap[backupId] = newId;
      recordNew('lectures');
    }

    // 6. Questions and 7. Options.
    final Map<String, int> localQuestionsByBankExternal = <String, int>{};
    final Set<String> localDedupeKeys = <String>{};
    for (final Map<String, Object?> row in localRows['questions']!) {
      final int id = row['id'] as int;
      final int bankId = row['bank_id'] as int;
      localQuestionsByBankExternal[
          _bankExternalKey(bankId, row['external_id'] as String)] = id;
      final String dedupe = row['dedupe_key'] as String? ?? '';
      if (dedupe.isNotEmpty) {
        localDedupeKeys.add(_bankExternalKey(bankId, dedupe));
      }
    }
    final Map<int, List<Map<String, Object?>>> backupOptionsByQuestion =
        <int, List<Map<String, Object?>>>{};
    for (final Map<String, Object?> row in parsed.tables['options']!) {
      backupOptionsByQuestion
          .putIfAbsent(
            row['question_id'] as int,
            () => <Map<String, Object?>>[],
          )
          .add(row);
    }
    for (final Map<String, Object?> row in parsed.tables['questions']!) {
      final int backupId = row['id'] as int;
      final int mappedBankId = bankIdMap[row['bank_id'] as int]!;
      final String externalId = row['external_id'] as String;
      final String key = _bankExternalKey(mappedBankId, externalId);
      final int? existingQuestionId = localQuestionsByBankExternal[key];
      if (existingQuestionId != null) {
        questionIdMap[backupId] = existingQuestionId;
        recordExisting('questions');
        for (final Map<String, Object?> _
            in backupOptionsByQuestion[backupId] ??
                const <Map<String, Object?>>[]) {
          recordExisting('options');
        }
        continue;
      }
      final Map<String, Object?> insert = Map<String, Object?>.of(row);
      insert['bank_id'] = mappedBankId;
      final Object? rawLecture = row['lecture_id'];
      insert['lecture_id'] =
          rawLecture is int ? lectureIdMap[rawLecture] : null;
      final String dedupe = row['dedupe_key'] as String? ?? '';
      if (dedupe.isNotEmpty) {
        final String dedupeKey = _bankExternalKey(mappedBankId, dedupe);
        if (!localDedupeKeys.add(dedupeKey)) {
          insert['dedupe_key'] = '';
        }
      }
      final int newQuestionId = await _insertPreservingId(
        txn,
        'questions',
        insert,
        usedIds['questions']!,
      );
      questionIdMap[backupId] = newQuestionId;
      recordNew('questions');
      for (final Map<String, Object?> option
          in backupOptionsByQuestion[backupId] ??
              const <Map<String, Object?>>[]) {
        final int newOptionId = await _insertPreservingId(
          txn,
          'options',
          <String, Object?>{...option, 'question_id': newQuestionId},
          usedIds['options']!,
        );
        // Options are not referenced by other rows, only their count matters.
        if (newOptionId <= 0) {
          throw const BackupException('invalid');
        }
        recordNew('options');
      }
    }

    // 8. Learning history (question_stats + attempts) with multiset dedupe.
    final Map<int, Map<String, Object?>> localStatsByQuestion =
        <int, Map<String, Object?>>{};
    for (final Map<String, Object?> row in localRows['question_stats']!) {
      localStatsByQuestion[row['question_id'] as int] =
          Map<String, Object?>.of(row);
    }
    final Map<int, Map<String, int>> localAttemptCounts =
        <int, Map<String, int>>{};
    for (final Map<String, Object?> row in localRows['attempts']!) {
      final int questionId = row['question_id'] as int;
      final Map<String, int> counts = localAttemptCounts.putIfAbsent(
        questionId,
        () => <String, int>{},
      );
      final String signature = _attemptSignature(
        row['attempted_at'] as int,
        row['selected_index'] as int,
        row['is_correct'] as int,
      );
      counts[signature] = (counts[signature] ?? 0) + 1;
    }
    final Map<int, Map<String, Object?>> backupStatsByQuestion =
        <int, Map<String, Object?>>{};
    for (final Map<String, Object?> row in parsed.tables['question_stats']!) {
      backupStatsByQuestion[row['question_id'] as int] = row;
    }
    final Map<int, List<Map<String, Object?>>> backupAttemptsByQuestion =
        <int, List<Map<String, Object?>>>{};
    for (final Map<String, Object?> row in parsed.tables['attempts']!) {
      backupAttemptsByQuestion
          .putIfAbsent(
            row['question_id'] as int,
            () => <Map<String, Object?>>[],
          )
          .add(row);
    }
    for (final Map<String, Object?> row in parsed.tables['questions']!) {
      final int backupQuestionId = row['id'] as int;
      final int mappedQuestionId = questionIdMap[backupQuestionId]!;
      await _mergeQuestionHistory(
        txn,
        mappedQuestionId: mappedQuestionId,
        backupStats: backupStatsByQuestion[backupQuestionId],
        backupAttempts: backupAttemptsByQuestion[backupQuestionId] ??
            const <Map<String, Object?>>[],
        localStatsByQuestion: localStatsByQuestion,
        localAttemptCounts: localAttemptCounts,
        usedAttemptIds: usedIds['attempts']!,
        masteryThreshold: masteryThreshold,
        recordNewAttempt: () => recordNew('attempts'),
        recordExistingAttempt: () => recordExisting('attempts'),
        recordNewStats: () => recordNew('question_stats'),
        recordExistingStats: () => recordExisting('question_stats'),
      );
    }

    // 9. Study groups and 10. Group memberships.
    final Set<int> claimedGroups = <int>{};
    final Map<String, List<Map<String, Object?>>> localGroupsByKey =
        <String, List<Map<String, Object?>>>{};
    final Map<int, Map<String, Object?>> localGroupById =
        <int, Map<String, Object?>>{};
    for (final Map<String, Object?> row in localRows['study_groups']!) {
      final int id = row['id'] as int;
      localGroupById[id] = row;
      final String key = _parentTitleKey(
        row['bank_id'] as int,
        row['name'] as String,
      );
      localGroupsByKey
          .putIfAbsent(key, () => <Map<String, Object?>>[])
          .add(row);
    }
    for (final Map<String, Object?> row in parsed.tables['study_groups']!) {
      final int backupId = row['id'] as int;
      final int mappedBankId = bankIdMap[row['bank_id'] as int]!;
      final String name = _normalized(row['name'] as String);
      final String key = _parentTitleKey(mappedBankId, name);
      int? matched;
      final Map<String, Object?>? sameId = localGroupById[backupId];
      if (sameId != null &&
          !claimedGroups.contains(backupId) &&
          sameId['bank_id'] == mappedBankId &&
          _normalized(sameId['name'] as String) == name) {
        matched = backupId;
      } else {
        for (final Map<String, Object?> candidate
            in localGroupsByKey[key] ?? const <Map<String, Object?>>[]) {
          final int candidateId = candidate['id'] as int;
          if (!claimedGroups.contains(candidateId)) {
            matched = candidateId;
            break;
          }
        }
      }
      if (matched != null) {
        claimedGroups.add(matched);
        groupIdMap[backupId] = matched;
        recordExisting('study_groups');
        continue;
      }
      final int newId = await _insertPreservingId(
        txn,
        'study_groups',
        <String, Object?>{...row, 'bank_id': mappedBankId},
        usedIds['study_groups']!,
      );
      groupIdMap[backupId] = newId;
      recordNew('study_groups');
    }

    final Set<String> existingMemberships = <String>{};
    final Map<int, int> maxPositionByGroup = <int, int>{};
    final Set<int> groupsWithLocalMemberships = <int>{};
    for (final Map<String, Object?> row in localRows['group_questions']!) {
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
    for (final Map<String, Object?> row in parsed.tables['group_questions']!) {
      final int mappedGroupId = groupIdMap[row['group_id'] as int]!;
      final int mappedQuestionId = questionIdMap[row['question_id'] as int]!;
      final String key = _membershipKey(mappedGroupId, mappedQuestionId);
      if (!existingMemberships.add(key)) {
        recordExisting('group_questions');
        continue;
      }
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
      recordNew('group_questions');
    }

    // 11. Notes, terms, flashcards and exam history are matched as complete
    // logical rows under mapped foreign keys, preserving local copies and
    // avoiding duplicates when the same backup is restored twice.
    final Map<int, int> noteIdMap = <int, int>{};
    await _mergeLeafTable(
      txn,
      table: 'notes',
      rows: parsed.tables['notes']!,
      localRows: localRows['notes']!,
      usedIds: usedIds['notes']!,
      idMap: noteIdMap,
      mapRefs: (Map<String, Object?> row) => <String, Object?>{
        ...row,
        'bank_id': bankIdMap[row['bank_id'] as int],
        'lecture_id': row['lecture_id'] == null
            ? null
            : lectureIdMap[row['lecture_id'] as int],
        'chapter_id': row['chapter_id'] == null
            ? null
            : chapterIdMap[row['chapter_id'] as int],
        'question_id': row['question_id'] == null
            ? null
            : questionIdMap[row['question_id'] as int],
      },
      recordNew: () => recordNew('notes'),
      recordExisting: () => recordExisting('notes'),
    );

    // Bookmarks have a UNIQUE(question_id), so an existing local bookmark for
    // the mapped question always wins.
    final Map<int, int> localBookmarkByQuestion = <int, int>{};
    for (final Map<String, Object?> row in localRows['bookmarks']!) {
      localBookmarkByQuestion[row['question_id'] as int] = row['id'] as int;
    }
    final Map<int, int> bookmarkIdMap = <int, int>{};
    for (final Map<String, Object?> row in parsed.tables['bookmarks']!) {
      final int backupId = row['id'] as int;
      final int mappedQuestionId = questionIdMap[row['question_id'] as int]!;
      final int? existingBookmarkId = localBookmarkByQuestion[mappedQuestionId];
      if (existingBookmarkId != null) {
        bookmarkIdMap[backupId] = existingBookmarkId;
        recordExisting('bookmarks');
        continue;
      }
      final int newId = await _insertPreservingId(
        txn,
        'bookmarks',
        <String, Object?>{...row, 'question_id': mappedQuestionId},
        usedIds['bookmarks']!,
      );
      bookmarkIdMap[backupId] = newId;
      localBookmarkByQuestion[mappedQuestionId] = newId;
      recordNew('bookmarks');
    }

    final Map<int, int> termIdMap = <int, int>{};
    await _mergeLeafTable(
      txn,
      table: 'terms',
      rows: parsed.tables['terms']!,
      localRows: localRows['terms']!,
      usedIds: usedIds['terms']!,
      idMap: termIdMap,
      mapRefs: (Map<String, Object?> row) => <String, Object?>{
        ...row,
        'bank_id': bankIdMap[row['bank_id'] as int],
        'lecture_id': row['lecture_id'] == null
            ? null
            : lectureIdMap[row['lecture_id'] as int],
      },
      recordNew: () => recordNew('terms'),
      recordExisting: () => recordExisting('terms'),
    );

    await _mergeLeafTable(
      txn,
      table: 'flashcards',
      rows: parsed.tables['flashcards']!,
      localRows: localRows['flashcards']!,
      usedIds: usedIds['flashcards']!,
      idMap: flashcardIdMap,
      mapRefs: (Map<String, Object?> row) => <String, Object?>{
        ...row,
        'bank_id': bankIdMap[row['bank_id'] as int],
        'lecture_id': row['lecture_id'] == null
            ? null
            : lectureIdMap[row['lecture_id'] as int],
      },
      recordNew: () => recordNew('flashcards'),
      recordExisting: () => recordExisting('flashcards'),
    );

    final Map<int, int> localReviewByFlashcard = <int, int>{};
    for (final Map<String, Object?> row in localRows['flashcard_reviews']!) {
      localReviewByFlashcard[row['flashcard_id'] as int] =
          row['flashcard_id'] as int;
    }
    for (final Map<String, Object?> row
        in parsed.tables['flashcard_reviews']!) {
      final int mappedFlashcardId = flashcardIdMap[row['flashcard_id'] as int]!;
      if (localReviewByFlashcard.containsKey(mappedFlashcardId)) {
        recordExisting('flashcard_reviews');
        continue;
      }
      await txn.insert(
        'flashcard_reviews',
        <String, Object?>{
          ...row,
          'flashcard_id': mappedFlashcardId,
        },
      );
      localReviewByFlashcard[mappedFlashcardId] = mappedFlashcardId;
      recordNew('flashcard_reviews');
    }

    final Map<int, int> examQuestionIdMap = <int, int>{};
    await _mergeLeafTable(
      txn,
      table: 'exams',
      rows: parsed.tables['exams']!,
      localRows: localRows['exams']!,
      usedIds: usedIds['exams']!,
      idMap: examIdMap,
      mapRefs: (Map<String, Object?> row) {
        final Object? rawBank = row['bank_id'];
        final int? mappedBank = rawBank is int && bankIdMap.containsKey(rawBank)
            ? bankIdMap[rawBank]
            : null;
        return <String, Object?>{...row, 'bank_id': mappedBank};
      },
      recordNew: () => recordNew('exams'),
      recordExisting: () => recordExisting('exams'),
    );

    await _mergeLeafTable(
      txn,
      table: 'exam_questions',
      rows: parsed.tables['exam_questions']!,
      localRows: localRows['exam_questions']!,
      usedIds: usedIds['exam_questions']!,
      idMap: examQuestionIdMap,
      mapRefs: (Map<String, Object?> row) {
        final Object? rawQuestion = row['question_id'];
        final int? mappedQuestion =
            rawQuestion is int && questionIdMap.containsKey(rawQuestion)
                ? questionIdMap[rawQuestion]
                : null;
        return <String, Object?>{
          ...row,
          'exam_id': examIdMap[row['exam_id'] as int],
          'question_id': mappedQuestion,
        };
      },
      recordNew: () => recordNew('exam_questions'),
      recordExisting: () => recordExisting('exam_questions'),
    );

    final Map<String, BackupTablePreview> perTable =
        <String, BackupTablePreview>{};
    int totalAdded = 0;
    int totalExisting = 0;
    for (final String table in _tables) {
      final int incoming = parsed.tables[table]!.length;
      final int tableNew = added[table]!;
      final int tableExisting = existing[table]!;
      totalAdded += tableNew;
      totalExisting += tableExisting;
      perTable[table] = BackupTablePreview(
        table: table,
        incoming: incoming,
        newRows: tableNew,
        existingRows: tableExisting,
        conflicts: 0,
      );
    }
    return BackupRestoreReport(
      added: totalAdded,
      existing: totalExisting,
      conflicts: 0,
      tables: perTable,
      settings: parsed.settings,
    );
  }

  Future<int?> _resolveLegacyMaterial(
    Transaction txn,
    Map<String, Object?> bankRow,
    List<Map<String, Object?>> localMaterials,
    Map<String, List<Map<String, Object?>>> localMaterialsByTitle,
    Set<int> claimedMaterials,
    Set<int> usedMaterialIds, {
    required void Function() recordNew,
  }) async {
    final String title = _normalized(bankRow['title'] as String);
    // First reuse an unclaimed local material with the same title.
    for (final Map<String, Object?> candidate
        in localMaterialsByTitle[title] ?? const <Map<String, Object?>>[]) {
      final int candidateId = candidate['id'] as int;
      if (!claimedMaterials.contains(candidateId)) {
        claimedMaterials.add(candidateId);
        return candidateId;
      }
    }
    // Otherwise create a material for this legacy bank (not claimed as an
    // incoming match; it is a structural container for the restored bank).
    final int stamp = bankRow['created_at'] as int;
    final int updated = bankRow['updated_at'] as int;
    final int newId = await txn.insert('materials', <String, Object?>{
      'title': bankRow['title'],
      'description': bankRow['description'],
      'source_kind': '',
      'source_text': '',
      'source_file_name': '',
      'source_file_path': '',
      'icon': '',
      'created_at': stamp,
      'updated_at': updated,
    });
    usedMaterialIds.add(newId);
    recordNew();
    return newId;
  }

  Future<int> _insertPreservingId(
    Transaction txn,
    String table,
    Map<String, Object?> row,
    Set<int> usedIds,
  ) async {
    final Map<String, Object?> insert = Map<String, Object?>.of(row);
    final Object? rawId = insert['id'];
    if (rawId is int && usedIds.contains(rawId)) {
      insert.remove('id');
    }
    final int newId = await txn.insert(table, insert);
    usedIds.add(newId);
    return newId;
  }

  Future<void> _mergeLeafTable(
    Transaction txn, {
    required String table,
    required List<Map<String, Object?>> rows,
    required List<Map<String, Object?>> localRows,
    required Set<int> usedIds,
    required Map<int, int> idMap,
    required Map<String, Object?> Function(Map<String, Object?> row) mapRefs,
    required void Function() recordNew,
    required void Function() recordExisting,
  }) async {
    final List<String> columns = _columns[table]!;
    final List<String> signatureColumns = <String>[
      for (final String c in columns)
        if (c != 'id') c,
    ];
    final Map<String, List<Map<String, Object?>>> candidates =
        <String, List<Map<String, Object?>>>{};
    for (final Map<String, Object?> local in localRows) {
      final String signature = _signature(local, signatureColumns);
      candidates
          .putIfAbsent(signature, () => <Map<String, Object?>>[])
          .add(local);
    }
    final Map<String, int> consumed = <String, int>{};
    for (final Map<String, Object?> row in rows) {
      final Map<String, Object?> mapped = mapRefs(row);
      final String signature = _signature(mapped, signatureColumns);
      final List<Map<String, Object?>>? pool = candidates[signature];
      final int index = consumed[signature] ?? 0;
      if (pool != null && index < pool.length) {
        consumed[signature] = index + 1;
        idMap[row['id'] as int] = pool[index]['id'] as int;
        recordExisting();
        continue;
      }
      final int newId = await _insertPreservingId(
        txn,
        table,
        mapped,
        usedIds,
      );
      idMap[row['id'] as int] = newId;
      recordNew();
    }
  }

  String _signature(
    Map<String, Object?> row,
    List<String> columns,
  ) {
    final StringBuffer buffer = StringBuffer();
    for (final String column in columns) {
      final Object? value = row[column];
      buffer.write(
        value == null ? '\u0000null' : '\u0000${value.runtimeType}:$value',
      );
    }
    return buffer.toString();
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
    required void Function() recordNewAttempt,
    required void Function() recordExistingAttempt,
    required void Function() recordNewStats,
    required void Function() recordExistingStats,
  }) async {
    final Map<String, int> localCounts = localAttemptCounts.putIfAbsent(
      mappedQuestionId,
      () => <String, int>{},
    );
    final List<Map<String, Object?>> sortedBackup =
        List<Map<String, Object?>>.of(backupAttempts)..sort(_compareAttempts);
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
        recordExistingAttempt();
        continue;
      }
      missing.add(row);
    }
    for (final Map<String, Object?> row in missing) {
      final Map<String, Object?> insert = Map<String, Object?>.of(row);
      insert['question_id'] = mappedQuestionId;
      final int attemptId = await _insertPreservingId(
        txn,
        'attempts',
        insert,
        usedAttemptIds,
      );
      if (attemptId <= 0) throw const BackupException('invalid');
      recordNewAttempt();
    }

    final Map<String, Object?>? local = localStatsByQuestion[mappedQuestionId];
    if (local == null) {
      if (backupStats != null) {
        final Map<String, Object?> insert =
            Map<String, Object?>.of(backupStats);
        insert['question_id'] = mappedQuestionId;
        await txn.insert('question_stats', insert);
        localStatsByQuestion[mappedQuestionId] = insert;
        recordNewStats();
      } else if (missing.isNotEmpty) {
        final Map<String, Object?> computed = _statsFromAttempts(
          mappedQuestionId,
          missing,
          masteryThreshold,
        );
        await txn.insert('question_stats', computed);
        localStatsByQuestion[mappedQuestionId] = computed;
        recordNewStats();
      }
      return;
    }
    recordExistingStats();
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

  String _bankKey(int? materialId, String title) =>
      '${materialId ?? 'null'}\u0000${_normalized(title)}';

  String _parentTitleKey(int parentId, String name) =>
      '$parentId\u0000${_normalized(name)}';

  String _bankExternalKey(int bankId, String value) => '$bankId\u0000$value';

  String _membershipKey(int groupId, int questionId) =>
      '$groupId\u0000$questionId';
}

class _PreviewRollback implements Exception {
  const _PreviewRollback(this.report);

  final BackupRestoreReport report;
}

class _ParsedBackup {
  const _ParsedBackup({
    required this.schemaVersion,
    required this.databaseVersion,
    required this.appVersion,
    required this.tables,
    required this.settings,
  });

  final int schemaVersion;
  final int? databaseVersion;
  final String? appVersion;
  final Map<String, List<Map<String, Object?>>> tables;
  final AppSettings? settings;
}

class BackupTablePreview {
  const BackupTablePreview({
    required this.table,
    required this.incoming,
    required this.newRows,
    required this.existingRows,
    required this.conflicts,
  });

  final String table;
  final int incoming;
  final int newRows;
  final int existingRows;
  final int conflicts;
}

/// Result of analyzing a backup before restoring it. Never writes data.
class BackupPreview {
  const BackupPreview({
    required this.schemaVersion,
    required this.databaseVersion,
    required this.appVersion,
    required this.tables,
    required this.totalNew,
    required this.totalExisting,
    required this.totalConflicts,
    required this.settings,
    required this.preferencesChanged,
  });

  final int schemaVersion;
  final int? databaseVersion;
  final String? appVersion;
  final List<BackupTablePreview> tables;
  final int totalNew;
  final int totalExisting;
  final int totalConflicts;
  final AppSettings? settings;
  final bool preferencesChanged;

  bool get hasChanges => totalNew > 0 || preferencesChanged;
}

/// Outcome of a completed merge restore.
class BackupRestoreReport {
  const BackupRestoreReport({
    required this.added,
    required this.existing,
    required this.conflicts,
    required this.tables,
    required this.settings,
  });

  final int added;
  final int existing;
  final int conflicts;
  final Map<String, BackupTablePreview> tables;

  /// Non-secret preferences from the backup (already applied when a
  /// SettingsRepository was supplied).
  final AppSettings? settings;
}

/// A restore failure with a stable code the UI can localise.
class BackupException implements Exception {
  const BackupException(this.code);
  final String code;

  @override
  String toString() => 'BackupException($code)';
}
