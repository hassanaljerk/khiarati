import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../../core/constants/app_constants.dart';
import '../database/app_database.dart';

/// Whole-database backup and restore, as a single self-describing JSON
/// document. Rows are copied verbatim (including ids and learning history) so a
/// restore reproduces the library exactly.
///
/// The document is validated before a single row is touched, and the restore is
/// one transaction: a bad backup leaves the existing library intact.
class BackupService {
  BackupService(this._appDatabase);

  final AppDatabase _appDatabase;

  static const List<String> _tables = <String>[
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
  ];
  // terms follows banks/lectures and only references them, so it can be
  // restored at the end without breaking foreign keys.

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

  /// Validates [raw] and replaces the library with its contents.
  ///
  /// Throws [BackupException] with a code when the document is not a valid
  /// Khiarati backup; the database is not modified in that case.
  Future<void> restore(String raw) async {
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

    await _appDatabase.db.transaction((Transaction txn) async {
      // Delete children before parents to respect foreign keys.
      for (final String table in _tables.reversed) {
        await txn.delete(table);
      }
      // Insert parents before children.
      for (final String table in _tables) {
        final Batch batch = txn.batch();
        for (final Map<String, Object?> row in tables[table]!) {
          batch.insert(
            table,
            row,
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
        await batch.commit(noResult: true);
      }
    });
  }
}

/// A restore failure with a stable code the UI can localise.
class BackupException implements Exception {
  const BackupException(this.code);
  final String code;

  @override
  String toString() => 'BackupException($code)';
}
