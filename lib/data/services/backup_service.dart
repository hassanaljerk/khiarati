import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../../core/constants/app_constants.dart';
import '../../domain/entities/app_preferences.dart';
import '../../domain/entities/app_settings.dart';
import '../../domain/entities/study_mode.dart';
import '../database/app_database.dart';
import '../repositories/settings_repository.dart';

/// Whole-database backup and restore as one self-describing JSON document.
///
/// Legacy `KHIARATI_BACKUP_V1` documents (no `schemaVersion`) remain accepted;
/// current exports add `schemaVersion: 2`, the app version and non-secret
/// settings preferences. API keys never enter shared preferences, SQLite or
/// backups — they live only in flutter_secure_storage.
///
/// Restore is **merge-oriented by default**: new records are inserted inside
/// one transaction, identical existing records are skipped, and conflicting
/// identifiers are reported and skipped rather than overwriting student data.
/// The optional explicit `replace` mode is only used by tests/administrative
/// callers; the UI never calls it.
class BackupService {
  BackupService(this._appDatabase, {SettingsRepository? settings})
      : _settings = settings;

  final AppDatabase _appDatabase;
  final SettingsRepository? _settings;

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

  /// Parses and validates [raw] without touching the database.
  Future<BackupPreview> preview(String raw) async {
    final _ParsedBackup parsed = _parse(raw);
    final List<BackupTablePreview> tablePreviews = <BackupTablePreview>[];
    int totalNew = 0;
    int totalExisting = 0;
    int totalConflicts = 0;
    for (final String table in _tables) {
      final List<Map<String, Object?>> incoming =
          parsed.tables[table] ?? const <Map<String, Object?>>[];
      int newRows = 0;
      int existingRows = 0;
      int conflicts = 0;
      for (final Map<String, Object?> row in incoming) {
        final String state = await _classifyRow(table, row);
        if (state == 'new') {
          newRows++;
        } else if (state == 'existing') {
          existingRows++;
        } else {
          conflicts++;
        }
      }
      totalNew += newRows;
      totalExisting += existingRows;
      totalConflicts += conflicts;
      tablePreviews.add(
        BackupTablePreview(
          table: table,
          incoming: incoming.length,
          newRows: newRows,
          existingRows: existingRows,
          conflicts: conflicts,
        ),
      );
    }
    bool preferencesChanged = false;
    if (parsed.settings != null && _settings != null) {
      final AppSettings current = await _settings.load();
      preferencesChanged = !_sameSettings(current, parsed.settings!);
    }
    return BackupPreview(
      schemaVersion: parsed.schemaVersion,
      databaseVersion: parsed.databaseVersion,
      appVersion: parsed.appVersion,
      tables: tablePreviews,
      totalNew: totalNew,
      totalExisting: totalExisting,
      totalConflicts: totalConflicts,
      settings: parsed.settings,
      preferencesChanged: preferencesChanged,
    );
  }

  /// Validates [raw] and merges it into the library (or replaces it when
  /// [replace] is explicitly true). The database write is one transaction: any
  /// failure rolls back completely and leaves the existing library intact.
  Future<BackupRestoreReport> restore(String raw,
      {bool replace = false}) async {
    final _ParsedBackup parsed = _parse(raw);
    final BackupRestoreReport report;
    try {
      report = await _runRestoreTransaction(parsed, replace: replace);
    } on DatabaseException {
      throw const BackupException('invalid');
    }

    if (parsed.settings != null && _settings != null) {
      // Apply restored non-secret preferences only after the DB commit succeeds.
      await _settings.save(parsed.settings!);
    }
    return report;
  }

  Future<BackupRestoreReport> _runRestoreTransaction(
    _ParsedBackup parsed, {
    required bool replace,
  }) {
    return _appDatabase.db
        .transaction<BackupRestoreReport>((Transaction txn) async {
      if (replace) {
        for (final String table in _tables.reversed) {
          await txn.delete(table);
        }
      }
      int added = 0;
      int existing = 0;
      int conflicts = 0;
      final Map<String, BackupTablePreview> perTable =
          <String, BackupTablePreview>{};
      for (final String table in _tables) {
        final List<Map<String, Object?>> incoming =
            parsed.tables[table] ?? const <Map<String, Object?>>[];
        int tableNew = 0;
        int tableExisting = 0;
        int tableConflicts = 0;
        for (final Map<String, Object?> row in incoming) {
          final String state =
              replace ? 'new' : await _classifyRow(table, row, executor: txn);
          if (state == 'existing') {
            tableExisting++;
            continue;
          }
          if (state == 'conflict') {
            tableConflicts++;
            continue;
          }
          await txn.insert(table, row);
          tableNew++;
        }
        added += tableNew;
        existing += tableExisting;
        conflicts += tableConflicts;
        perTable[table] = BackupTablePreview(
          table: table,
          incoming: incoming.length,
          newRows: tableNew,
          existingRows: tableExisting,
          conflicts: tableConflicts,
        );
      }
      return BackupRestoreReport(
        added: added,
        existing: existing,
        conflicts: conflicts,
        tables: perTable,
        settings: parsed.settings,
      );
    });
  }

  Future<String> _classifyRow(
    String table,
    Map<String, Object?> row, {
    DatabaseExecutor? executor,
  }) async {
    final DatabaseExecutor ex = executor ?? _appDatabase.db;
    final List<String> pk = _primaryKeys[table]!;
    if (pk.any((String column) => !row.containsKey(column))) return 'conflict';
    final List<Map<String, Object?>> byPk = await ex.query(
      table,
      where: pk.map((String c) => '$c = ?').join(' AND '),
      whereArgs: <Object?>[for (final String c in pk) row[c]],
      limit: 1,
    );
    if (byPk.isNotEmpty) {
      return _sameRow(byPk.first, row) ? 'existing' : 'conflict';
    }
    // Additional uniqueness rules beyond the primary key.
    if (table == 'questions' &&
        row['bank_id'] != null &&
        row['external_id'] != null) {
      final List<Map<String, Object?>> sameIdentity = await ex.query(
        'questions',
        where: 'bank_id = ? AND external_id = ?',
        whereArgs: <Object?>[row['bank_id'], row['external_id']],
        limit: 1,
      );
      if (sameIdentity.isNotEmpty) return 'conflict';
    }
    if (table == 'options' &&
        row['question_id'] != null &&
        row['position'] != null) {
      final List<Map<String, Object?>> samePosition = await ex.query(
        'options',
        where: 'question_id = ? AND position = ?',
        whereArgs: <Object?>[row['question_id'], row['position']],
        limit: 1,
      );
      if (samePosition.isNotEmpty) return 'conflict';
    }
    if (table == 'bookmarks' && row['question_id'] != null) {
      final List<Map<String, Object?>> sameQuestion = await ex.query(
        'bookmarks',
        where: 'question_id = ?',
        whereArgs: <Object?>[row['question_id']],
        limit: 1,
      );
      if (sameQuestion.isNotEmpty) return 'conflict';
    }
    return 'new';
  }

  bool _sameRow(Map<String, Object?> existing, Map<String, Object?> incoming) {
    for (final MapEntry<String, Object?> entry in incoming.entries) {
      if (!existing.containsKey(entry.key)) continue;
      if (!_sameValue(existing[entry.key], entry.value)) return false;
    }
    return true;
  }

  bool _sameValue(Object? a, Object? b) {
    if (a == b) return true;
    if (a is num && b is num) return a.toDouble() == b.toDouble();
    return '$a' == '$b';
  }

  bool _sameSettings(AppSettings a, AppSettings b) {
    return a.language == b.language &&
        a.theme == b.theme &&
        a.masteryThreshold == b.masteryThreshold &&
        a.defaultStudyMode == b.defaultStudyMode &&
        a.randomOrder == b.randomOrder;
  }

  _ParsedBackup _parse(String raw) {
    final Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException {
      throw const BackupException('syntax');
    }
    if (decoded is! Map) throw const BackupException('format');
    final Map<String, Object?> root = decoded.map(
      (Object? key, Object? value) => MapEntry<String, Object?>('$key', value),
    );
    if (root['format'] != AppConstants.backupFormatId) {
      throw const BackupException('format');
    }
    final Object? rawTables = root['tables'];
    if (rawTables is! Map) throw const BackupException('format');

    final Map<String, List<Map<String, Object?>>> tables =
        <String, List<Map<String, Object?>>>{};
    for (final String table in _tables) {
      final Object? rows = rawTables[table];
      if (rows != null && rows is! List) {
        throw BackupException('table:$table');
      }
      final List<Map<String, Object?>> parsed = <Map<String, Object?>>[];
      if (rows is List) {
        for (final Object? row in rows) {
          if (row is! Map) throw BackupException('table:$table');
          parsed.add(
            row.map(
              (Object? key, Object? value) =>
                  MapEntry<String, Object?>('$key', value),
            ),
          );
        }
      }
      tables[table] = parsed;
    }

    int? schemaVersion;
    if (root['schemaVersion'] is num) {
      schemaVersion = (root['schemaVersion'] as num).toInt();
    }
    final int? dbVersion =
        root['version'] is num ? (root['version'] as num).toInt() : null;
    final String? appVersion = root['appVersion'] as String?;

    AppSettings? settings;
    final Object? rawPrefs = root['preferences'];
    if (rawPrefs is Map) {
      final Map<String, Object?> prefs = rawPrefs.map(
        (Object? key, Object? value) =>
            MapEntry<String, Object?>('$key', value),
      );
      final int threshold = prefs['masteryThreshold'] is num
          ? (prefs['masteryThreshold'] as num).toInt()
          : AppConstants.defaultMasteryThreshold;
      settings = AppSettings(
        language: AppLanguage.fromName(prefs['language'] as String?),
        theme: ThemePreference.fromName(prefs['theme'] as String?),
        masteryThreshold:
            threshold < 1 ? AppConstants.defaultMasteryThreshold : threshold,
        defaultStudyMode: StudyMode.fromName(
          prefs['defaultStudyMode'] as String?,
        ),
        randomOrder: prefs['randomOrder'] == true,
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
