import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../core/constants/app_constants.dart';
import 'schema_sql.dart';

/// Owns the SQLite connection and its schema.
///
/// The database is the local store of record: question banks, questions,
/// options, learning history, attempts and study groups all live here and
/// survive app restarts and upgrades. Learning history is protected by foreign
/// keys that cascade only from a bank or question the user explicitly deleted.
class AppDatabase {
  AppDatabase._(this.db);

  final Database db;

  /// Opens (and, on first run, creates) the database.
  ///
  /// A [factory] and [path] can be supplied so tests can run the real SQLite
  /// engine through `sqflite_common_ffi` against a temporary file.
  static Future<AppDatabase> open({
    DatabaseFactory? factory,
    String? path,
  }) async {
    final DatabaseFactory effectiveFactory = factory ?? databaseFactory;
    final String databasePath = path ??
        p.join(
          await effectiveFactory.getDatabasesPath(),
          AppConstants.databaseName,
        );

    final Database database = await effectiveFactory.openDatabase(
      databasePath,
      options: OpenDatabaseOptions(
        version: AppConstants.databaseVersion,
        onConfigure: _onConfigure,
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
        onDowngrade: _onDowngrade,
      ),
    );
    return AppDatabase._(database);
  }

  Future<void> close() => db.close();

  static Future<void> _onConfigure(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
    await _rejectUserDefinedTriggers(db);
    await _rejectVirtualTables(db);
  }

  /// Rejects every user-defined trigger before any migration or repair write.
  ///
  /// Triggers are outside the canonical Khiarati schema and can execute
  /// arbitrary DML in response to the material INSERT or bank UPDATE statements
  /// performed during compatibility repair.
  static Future<void> _rejectUserDefinedTriggers(Database db) async {
    final List<Map<String, Object?>> rows = await db.rawQuery(
      "SELECT name, tbl_name FROM sqlite_master WHERE type = 'trigger' "
      'ORDER BY name',
    );
    if (rows.isEmpty) return;
    final List<String> descriptions = rows.map((Map<String, Object?> row) {
      final String name = '${row['name']}';
      final String table = '${row['tbl_name'] ?? ''}';
      return table.isEmpty
          ? 'trigger "$name"'
          : 'trigger "$name" on table "$table"';
    }).toList();
    throw StateError(
      'Unsupported SQLite trigger(s) detected: '
      '${descriptions.join(', ')}. Triggers are outside the canonical '
      'Khiarati schema and can modify user data during migration or repair. '
      'Refusing to open or modify the database.',
    );
  }

  /// Rejects virtual tables before any migration or repair write can execute.
  ///
  /// The canonical schema uses ordinary tables only. Virtual table modules can
  /// hide columns and metadata that older table_info/index_info pragmas cannot
  /// verify safely.
  static Future<void> _rejectVirtualTables(Database db) async {
    final List<Map<String, Object?>> rows = await db.rawQuery(
      "SELECT name, sql FROM sqlite_master WHERE type = 'table' "
      "AND name NOT LIKE 'sqlite_%' AND name <> 'android_metadata' "
      'ORDER BY name',
    );
    final List<String> virtualTables = <String>[];
    for (final Map<String, Object?> row in rows) {
      if (isVirtualTableSql(row['sql'] as String?)) {
        virtualTables.add('"${row['name']}"');
      }
    }
    if (virtualTables.isEmpty) return;
    throw StateError(
      'Unsupported SQLite virtual table(s) detected: '
      '${virtualTables.join(', ')}. CREATE VIRTUAL TABLE definitions are '
      'outside the canonical Khiarati schema and cannot be verified safely. '
      'Refusing to open or modify the database.',
    );
  }

  /// Refuses to downgrade or mutate a database created by a newer app version.
  static Future<void> _onDowngrade(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    throw StateError(
      'Unsupported Khiarati database downgrade from v$oldVersion to '
      'v$newVersion. This app cannot open a database created by a newer '
      'version and will not modify it.',
    );
  }

  static Future<void> _onCreate(Database db, int version) async {
    await _createCoreTables(db);
    await _createSubjectSourceTable(db);
    await _createAiGenerationTables(db);
    await _createStudyGroupTables(db);
    await _createCurriculumTables(db);
    await _createStudyToolTables(db, includeV6Columns: true);
    await _createTermTables(db);
    await _createV6Tables(db);
  }

  static Future<void> _createCoreTables(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE materials (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        source_kind TEXT NOT NULL DEFAULT '',
        source_text TEXT NOT NULL DEFAULT '',
        source_file_name TEXT NOT NULL DEFAULT '',
        source_file_path TEXT NOT NULL DEFAULT '',
        icon TEXT NOT NULL DEFAULT '',
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE banks (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        material_id INTEGER REFERENCES materials(id) ON DELETE CASCADE,
        title TEXT NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        language TEXT NOT NULL DEFAULT 'en',
        question_type TEXT NOT NULL DEFAULT 'multipleChoice',
        resource_kind TEXT NOT NULL DEFAULT 'questions',
        target_count INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE questions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        bank_id INTEGER NOT NULL REFERENCES banks(id) ON DELETE CASCADE,
        external_id TEXT NOT NULL,
        text TEXT NOT NULL,
        correct_index INTEGER NOT NULL DEFAULT 0,
        explanation TEXT NOT NULL DEFAULT '',
        answer_text TEXT NOT NULL DEFAULT '',
        accepted_answers TEXT NOT NULL DEFAULT '[]',
        learning_objective TEXT NOT NULL DEFAULT '',
        source_language TEXT NOT NULL DEFAULT '',
        target_language TEXT NOT NULL DEFAULT '',
        dedupe_key TEXT NOT NULL DEFAULT '',
        topic TEXT NOT NULL DEFAULT '',
        difficulty TEXT NOT NULL DEFAULT 'unspecified',
        lecture_id INTEGER REFERENCES lectures(id) ON DELETE SET NULL,
        question_type TEXT NOT NULL DEFAULT 'mcq',
        is_deleted INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        UNIQUE(bank_id, external_id)
      )
    ''');

    await db.execute('''
      CREATE TABLE options (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        question_id INTEGER NOT NULL REFERENCES questions(id) ON DELETE CASCADE,
        position INTEGER NOT NULL,
        text TEXT NOT NULL,
        UNIQUE(question_id, position)
      )
    ''');

    await db.execute('''
      CREATE TABLE question_stats (
        question_id INTEGER PRIMARY KEY REFERENCES questions(id) ON DELETE CASCADE,
        total_attempts INTEGER NOT NULL DEFAULT 0,
        correct_attempts INTEGER NOT NULL DEFAULT 0,
        incorrect_attempts INTEGER NOT NULL DEFAULT 0,
        consecutive_correct INTEGER NOT NULL DEFAULT 0,
        consecutive_incorrect INTEGER NOT NULL DEFAULT 0,
        is_mastered INTEGER NOT NULL DEFAULT 0,
        last_attempted_at INTEGER,
        last_selected_index INTEGER,
        first_attempted_at INTEGER
      )
    ''');

    await db.execute('''
      CREATE TABLE attempts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        question_id INTEGER NOT NULL REFERENCES questions(id) ON DELETE CASCADE,
        selected_index INTEGER NOT NULL,
        is_correct INTEGER NOT NULL,
        attempted_at INTEGER NOT NULL
      )
    ''');

    await db.execute('CREATE INDEX idx_questions_bank ON questions(bank_id)');
    await db.execute(
      'CREATE UNIQUE INDEX idx_questions_dedupe ON questions(bank_id, dedupe_key) '
      "WHERE dedupe_key <> ''",
    );
    await db
        .execute('CREATE INDEX idx_questions_lecture ON questions(lecture_id)');
    await db.execute(
      'CREATE INDEX idx_options_question ON options(question_id)',
    );
    await db.execute(
      'CREATE INDEX idx_attempts_question ON attempts(question_id)',
    );
    await db
        .execute('CREATE INDEX idx_attempts_time ON attempts(attempted_at)');
  }

  /// Multiple study sources (text and PDF) that belong to one subject
  /// (material). Existing single-source material columns are copied here when
  /// the v9 migration runs, and remain for backward-compatible readers.
  static Future<void> _createSubjectSourceTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE sources (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        material_id INTEGER NOT NULL REFERENCES materials(id) ON DELETE CASCADE,
        kind TEXT NOT NULL DEFAULT 'text',
        title TEXT NOT NULL DEFAULT '',
        text TEXT NOT NULL DEFAULT '',
        file_name TEXT NOT NULL DEFAULT '',
        file_path TEXT NOT NULL DEFAULT '',
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_sources_material ON sources(material_id)',
    );
  }

  /// Study groups are organizational collections of a bank's questions. A
  /// question may belong to several groups, so membership is a many-to-many
  /// join table; progress is never duplicated — it stays on the question.
  static Future<void> _createStudyGroupTables(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE study_groups (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        bank_id INTEGER NOT NULL REFERENCES banks(id) ON DELETE CASCADE,
        name TEXT NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        color INTEGER,
        icon TEXT,
        position INTEGER NOT NULL DEFAULT 0,
        session_count INTEGER NOT NULL DEFAULT 0,
        last_studied_at INTEGER,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE group_questions (
        group_id INTEGER NOT NULL REFERENCES study_groups(id) ON DELETE CASCADE,
        question_id INTEGER NOT NULL REFERENCES questions(id) ON DELETE CASCADE,
        position INTEGER NOT NULL DEFAULT 0,
        PRIMARY KEY (group_id, question_id)
      )
    ''');

    await db.execute(
      'CREATE INDEX idx_study_groups_bank ON study_groups(bank_id)',
    );
    await db.execute(
      'CREATE INDEX idx_group_questions_question ON group_questions(question_id)',
    );
  }

  /// Subjects (banks) are organized as chapters, and each chapter holds
  /// lectures. A question may belong to one lecture; deleting a lecture keeps
  /// the question and its history (lecture_id becomes NULL).
  static Future<void> _createCurriculumTables(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE chapters (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        bank_id INTEGER NOT NULL REFERENCES banks(id) ON DELETE CASCADE,
        title TEXT NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        position INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE lectures (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        chapter_id INTEGER NOT NULL REFERENCES chapters(id) ON DELETE CASCADE,
        title TEXT NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        position INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');

    await db.execute(
      'CREATE INDEX idx_chapters_bank ON chapters(bank_id)',
    );
    await db.execute(
      'CREATE INDEX idx_lectures_chapter ON lectures(chapter_id)',
    );
  }

  /// Notes and bookmarks belong to the study tools. Bookmarks are a single
  /// flag per question and cascade only when the question is deleted; notes
  /// belong to a subject (and optionally a lecture) and cascade with the
  /// subject only.
  static Future<void> _createStudyToolTables(
    DatabaseExecutor db, {
    bool includeV6Columns = false,
  }) async {
    final String v6Columns = includeV6Columns
        ? '        chapter_id INTEGER REFERENCES chapters(id) ON DELETE SET NULL,\n'
            '        question_id INTEGER REFERENCES questions(id) ON DELETE SET NULL,\n'
        : '';
    await db.execute('''
      CREATE TABLE notes (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        bank_id INTEGER NOT NULL REFERENCES banks(id) ON DELETE CASCADE,
        lecture_id INTEGER REFERENCES lectures(id) ON DELETE SET NULL,
$v6Columns        title TEXT NOT NULL,
        body TEXT NOT NULL DEFAULT '',
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE bookmarks (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        question_id INTEGER NOT NULL UNIQUE REFERENCES questions(id) ON DELETE CASCADE,
        created_at INTEGER NOT NULL
      )
    ''');

    await db.execute('CREATE INDEX idx_notes_bank ON notes(bank_id)');
    await db.execute(
      'CREATE INDEX idx_bookmarks_question ON bookmarks(question_id)',
    );
  }

  /// Terminology written in both Arabic and English, owned by a subject
  /// (optionally linked to a lecture). Deleting a lecture or subject never
  /// touches learning history.
  static Future<void> _createTermTables(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE terms (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        bank_id INTEGER NOT NULL REFERENCES banks(id) ON DELETE CASCADE,
        lecture_id INTEGER REFERENCES lectures(id) ON DELETE SET NULL,
        term_ar TEXT NOT NULL,
        term_en TEXT NOT NULL,
        note TEXT NOT NULL DEFAULT '',
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');
    await db.execute('CREATE INDEX idx_terms_bank ON terms(bank_id)');
    await db.execute('CREATE INDEX idx_terms_lecture ON terms(lecture_id)');
  }

  /// Custom flashcards, review history, and separate exam history (v6).
  static Future<void> _createV6Tables(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE flashcards (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        bank_id INTEGER NOT NULL REFERENCES banks(id) ON DELETE CASCADE,
        lecture_id INTEGER REFERENCES lectures(id) ON DELETE SET NULL,
        front TEXT NOT NULL,
        back TEXT NOT NULL,
        explanation TEXT NOT NULL DEFAULT '',
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE flashcard_reviews (
        flashcard_id INTEGER PRIMARY KEY REFERENCES flashcards(id) ON DELETE CASCADE,
        known_count INTEGER NOT NULL DEFAULT 0,
        unknown_count INTEGER NOT NULL DEFAULT 0,
        consecutive_known INTEGER NOT NULL DEFAULT 0,
        is_mastered INTEGER NOT NULL DEFAULT 0,
        last_reviewed_at INTEGER
      )
    ''');
    await db.execute('''
      CREATE TABLE exams (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        bank_id INTEGER,
        bank_title TEXT NOT NULL,
        subject_scope TEXT NOT NULL DEFAULT '',
        total_questions INTEGER NOT NULL,
        correct_count INTEGER NOT NULL,
        answered_count INTEGER NOT NULL,
        duration_seconds INTEGER NOT NULL,
        started_at INTEGER NOT NULL,
        finished_at INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE exam_questions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        exam_id INTEGER NOT NULL REFERENCES exams(id) ON DELETE CASCADE,
        question_id INTEGER,
        question_text TEXT NOT NULL,
        topic TEXT NOT NULL DEFAULT '',
        selected_index INTEGER,
        correct_index INTEGER NOT NULL,
        is_correct INTEGER NOT NULL DEFAULT 0,
        position INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute('CREATE INDEX idx_flashcards_bank ON flashcards(bank_id)');
    await db.execute(
      'CREATE INDEX idx_flashcard_reviews_flashcard ON flashcard_reviews(flashcard_id)',
    );
    await db.execute('CREATE INDEX idx_exams_bank ON exams(bank_id)');
    await db.execute(
      'CREATE INDEX idx_exam_questions_exam ON exam_questions(exam_id)',
    );
    await db.execute(
      'CREATE INDEX idx_questions_type_deleted ON questions(question_type, is_deleted)',
    );
  }

  /// Dedicated AI generation operation records. They persist real stage and
  /// count events so the progress screen can restore an unfinished or failed
  /// operation after a restart. Source text/path is retained for a safe retry;
  /// API keys are never stored here.
  static Future<void> _createAiGenerationTables(
    DatabaseExecutor db, {
    bool includeV8Columns = true,
  }) async {
    await db.execute('''
      CREATE TABLE ai_generation_operations (
        id TEXT PRIMARY KEY,
        material_id INTEGER NOT NULL REFERENCES materials(id) ON DELETE CASCADE,
        material_title TEXT NOT NULL,
        bank_id INTEGER REFERENCES banks(id) ON DELETE SET NULL,
        bank_title TEXT NOT NULL DEFAULT '',
        question_type TEXT NOT NULL,
        difficulty TEXT NOT NULL,
        output_language TEXT NOT NULL,
        requested_count INTEGER NOT NULL,
        generated_count INTEGER NOT NULL DEFAULT 0,
        completed_batches INTEGER NOT NULL DEFAULT 0,
        rejected_duplicates INTEGER NOT NULL DEFAULT 0,
        status TEXT NOT NULL,
        stage TEXT NOT NULL,
        model TEXT NOT NULL,
        source_kind TEXT NOT NULL,
        source_title TEXT NOT NULL DEFAULT '',
        source_text TEXT NOT NULL DEFAULT '',
        source_file_path TEXT NOT NULL DEFAULT '',
        ${includeV8Columns ? 'source_remote_uri TEXT NOT NULL DEFAULT \'\',' : ''}
        ${includeV8Columns ? "resource_kind TEXT NOT NULL DEFAULT 'questions'," : ''}
        source_language TEXT NOT NULL DEFAULT 'ar',
        target_language TEXT NOT NULL DEFAULT 'en',
        error_code TEXT NOT NULL DEFAULT '',
        error_detail TEXT NOT NULL DEFAULT '',
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        started_at INTEGER,
        finished_at INTEGER
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_ai_ops_material ON ai_generation_operations(material_id)',
    );
    await db.execute(
      'CREATE INDEX idx_ai_ops_status ON ai_generation_operations(status)',
    );
  }

  // -------------------------------------------------------------------------
  // Schema fingerprint preflight and isolated v1.0.1 compatibility repair
  // -------------------------------------------------------------------------
  //
  // Historical migration blocks below are intentionally unchanged. Before
  // executing them, the actual SQLite schema is compared against exact
  // structural fingerprints for every supported schema version (v1..v9).
  //
  // * Case A: actual schema == declared oldVersion -> run original migrations.
  // * Case B: actual schema is complete v9 while oldVersion < 9 (the v1.0.1
  //   downgrade-version mismatch) -> skip all historical DDL/backfills and run
  //   only the isolated compatibility repair.
  // * Case C: partial, unknown, inconsistent or unsupported schema -> fail
  //   closed without writing anything.
  //
  // Fingerprint scope:
  // - Captured: tables, columns (type/NOT NULL/default/PK/hidden), table
  //   options (AUTOINCREMENT/WITHOUT ROWID/STRICT), explicit indexes,
  //   autoindexes/constraints, foreign keys (including MATCH), and views.
  // - Unsupported and rejected as unknown: CHECK constraints, column-level
  //   COLLATE declarations, constraint ON CONFLICT policies, DEFERRABLE /
  //   INITIALLY DEFERRED clauses, and virtual tables. These are absent from
  //   the canonical v9 schema and are rejected rather than normalized with a
  //   fragile parser. Virtual tables are rejected in onConfigure and again at
  //   the start of _onUpgrade before any write.
  // - Rejected before any migration or repair write: user-defined SQLite
  //   triggers. They are not part of the canonical schema and can execute
  //   arbitrary DML in response to repair's material INSERT and bank UPDATE.
  //   The guard runs in onConfigure (before onCreate/onUpgrade) and again at
  //   the start of _onUpgrade as defense in depth. Existing triggers are left
  //   untouched because opening is rejected before any write.
  // - Intentionally outside the table fingerprint: SQLite internal
  //   (`sqlite_*`) tables and Android `android_metadata`.
  static final List<_SchemaFingerprint> _schemaFingerprints =
      _buildSchemaFingerprints();

  static Future<bool> _preflightSchemaCompatibility(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    if (newVersion != AppConstants.databaseVersion) {
      throw StateError(
        'Unsupported Khiarati database migration target v$newVersion '
        '(expected v${AppConstants.databaseVersion}).',
      );
    }
    if (oldVersion < 1 || oldVersion >= newVersion) {
      throw StateError(
        'Unsupported Khiarati database migration from v$oldVersion to '
        'v$newVersion. Refusing to modify the database.',
      );
    }

    final _ActualSchema actual = await _readActualSchema(db);
    final _SchemaFingerprint? detected = _matchSchemaFingerprint(actual);
    if (detected == null) {
      throw StateError(_schemaMismatchMessage(actual, oldVersion));
    }

    if (detected.version == AppConstants.databaseVersion &&
        oldVersion < AppConstants.databaseVersion) {
      // Actual schema is already the complete v9 schema. Do not replay any
      // historical DDL or v9 legacy-source backfill; repair only null-material
      // banks created by v1.0.1.
      await _repairLoweredV9Schema(db);
      return true;
    }

    if (detected.version != oldVersion) {
      throw StateError(
        'Inconsistent Khiarati database schema: declared version '
        'v$oldVersion, but the actual schema matches v${detected.version}. '
        'Only a complete v9 schema with a lowered user_version can be '
        'repaired automatically. Refusing to modify the database.',
      );
    }

    // Case A: continue with the original historical migration blocks below.
    return false;
  }

  static Future<_ActualSchema> _readActualSchema(Database db) async {
    final List<Map<String, Object?>> tableRows = await db.rawQuery(
      "SELECT name, sql FROM sqlite_master WHERE type = 'table' "
      "AND name NOT LIKE 'sqlite_%' AND name <> 'android_metadata' "
      'ORDER BY name',
    );
    final List<Map<String, Object?>> viewRows = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'view' ORDER BY name",
    );
    final List<String> views = <String>[
      for (final Map<String, Object?> row in viewRows) '${row['name']}',
    ]..sort();
    final List<Map<String, Object?>> indexSqlRows = await db.rawQuery(
      "SELECT name, sql FROM sqlite_master WHERE type = 'index' "
      'AND sql IS NOT NULL',
    );
    final Map<String, String> indexSql = <String, String>{
      for (final Map<String, Object?> row in indexSqlRows)
        '${row['name']}': '${row['sql']}',
    };
    final Map<String, _TableFingerprint> tables = <String, _TableFingerprint>{};

    for (final Map<String, Object?> row in tableRows) {
      final String table = '${row['name']}';
      final String quoted = table.replaceAll('"', '""');
      final String? tableSql = row['sql'] as String?;
      final List<String> unsupportedFeatures =
          findUnsupportedTableFeatures(tableSql);
      if (unsupportedFeatures.isNotEmpty) {
        throw StateError(
          'Unsupported table schema feature(s) in "$table": '
          '${unsupportedFeatures.join(', ')}. The schema cannot be verified '
          'safely. Refusing to modify the database.',
        );
      }
      final _TableOptions options = _tableOptions(tableSql);
      final List<String> matchClauses = _sqlMatchClauses(tableSql);

      final List<Map<String, Object?>> columnRows =
          await _readTableColumns(db, quoted);
      final List<String> columns = columnRows.map((Map<String, Object?> c) {
        final Object? rawDefault = c['dflt_value'];
        return _col(
          '${c['name']}',
          '${c['type'] ?? ''}',
          (c['notnull'] as int?) ?? 0,
          rawDefault == null ? null : '$rawDefault',
          (c['pk'] as int?) ?? 0,
          (c['hidden'] as int?) ?? 0,
        );
      }).toList()
        ..sort();

      final List<String> explicitIndexes = <String>[];
      final List<String> autoIndexes = <String>[];
      final List<Map<String, Object?>> indexRows =
          await db.rawQuery('PRAGMA index_list("$quoted")');
      for (final Map<String, Object?> index in indexRows) {
        final String indexName = '${index['name']}';
        final bool hasIndexListMetadata = index.containsKey('origin') &&
            index.containsKey('partial') &&
            index['origin'] != null &&
            index['partial'] != null;
        if (!hasIndexListMetadata) {
          throw StateError(
            'Unsupported SQLite index metadata for index "$indexName" on '
            'table "$table": PRAGMA index_list does not expose the origin and '
            'partial columns. The canonical v9 schema requires partial-index '
            'metadata support (SQLite 3.8.0 or newer) and cannot be verified '
            'safely. Refusing to modify the database.',
          );
        }
        final String origin = '${index['origin']}';
        final int unique = ((index['unique'] as int?) ?? 0) == 1 ? 1 : 0;
        final int partial = ((index['partial'] as int?) ?? 0) == 1 ? 1 : 0;
        final List<List<Object?>> indexColumns = await _readIndexColumns(
          db,
          indexName,
          indexSql: indexSql[indexName],
          tableSql: tableSql,
          isAutoIndex: origin != 'c',
        );
        if (origin == 'c') {
          explicitIndexes.add(
            _explicitIndexFingerprint(
              indexName,
              table,
              unique,
              partial,
              indexColumns,
              _indexPredicate(indexSql[indexName]),
            ),
          );
        } else {
          autoIndexes.add(
            _autoIndexFingerprint(origin, unique, partial, indexColumns),
          );
        }
      }
      explicitIndexes.sort();
      autoIndexes.sort();

      final List<String> foreignKeys = <String>[];
      final List<Map<String, Object?>> fkRows =
          await db.rawQuery('PRAGMA foreign_key_list("$quoted")');
      for (final Map<String, Object?> fk in fkRows) {
        foreignKeys.add(
          _foreignKeyFingerprint(
            (fk['id'] as int?) ?? 0,
            (fk['seq'] as int?) ?? 0,
            '${fk['table']}',
            '${fk['from']}',
            '${fk['to']}',
            '${fk['on_update'] ?? ''}',
            '${fk['on_delete'] ?? ''}',
            '${fk['match'] ?? ''}',
          ),
        );
      }
      foreignKeys.sort();

      tables[table] = _TableFingerprint(
        columns: columns,
        explicitIndexes: explicitIndexes,
        autoIndexes: autoIndexes,
        foreignKeys: foreignKeys,
        autoIncrement: options.autoIncrement,
        withoutRowid: options.withoutRowid,
        strict: options.strict,
        matchClauses: matchClauses,
      );
    }

    return _ActualSchema(tables: tables, views: views);
  }

  static Future<List<Map<String, Object?>>> _readTableColumns(
    Database db,
    String quotedTable,
  ) async {
    List<Map<String, Object?>> rows = const <Map<String, Object?>>[];
    try {
      rows = await db.rawQuery('PRAGMA table_xinfo("$quotedTable")');
    } catch (_) {
      rows = const <Map<String, Object?>>[];
    }
    if (rows.isNotEmpty) return rows;
    // Fallback for older SQLite builds without table_xinfo (generated columns
    // are not supported there, so hidden is always 0).
    final List<Map<String, Object?>> base =
        await db.rawQuery('PRAGMA table_info("$quotedTable")');
    return <Map<String, Object?>>[
      for (final Map<String, Object?> row in base)
        <String, Object?>{...row, 'hidden': 0},
    ];
  }

  static Future<List<List<Object?>>> _readIndexColumns(
    Database db,
    String indexName, {
    required String? indexSql,
    required String? tableSql,
    required bool isAutoIndex,
  }) async {
    final String quoted = indexName.replaceAll('"', '""');
    List<Map<String, Object?>>? xinfoRows;
    try {
      xinfoRows = await db.rawQuery('PRAGMA index_xinfo("$quoted")');
    } catch (_) {
      xinfoRows = null;
    }
    List<Map<String, Object?>>? infoRows;
    try {
      infoRows = await db.rawQuery('PRAGMA index_info("$quoted")');
    } catch (_) {
      infoRows = null;
    }
    return resolveIndexColumnMetadata(
      indexName: indexName,
      indexSql: indexSql,
      tableSql: tableSql,
      xinfoRows: xinfoRows,
      indexInfoRows: infoRows,
      isAutoIndex: isAutoIndex,
    );
  }

  static _TableOptions _tableOptions(String? sql) {
    if (sql == null) {
      return const _TableOptions(
        autoIncrement: false,
        withoutRowid: false,
        strict: false,
      );
    }
    final Set<String> words = _sqlKeywords(sql);
    return _TableOptions(
      autoIncrement: words.contains('AUTOINCREMENT'),
      withoutRowid: words.contains('WITHOUT') && words.contains('ROWID'),
      strict: words.contains('STRICT'),
    );
  }

  static Set<String> _sqlKeywords(String sql) {
    return _sqlTokens(sql).toSet();
  }

  static List<String> _sqlTokens(String sql) {
    return schemaSqlWords(sql);
  }

  static List<String> _sqlMatchClauses(String? sql) {
    return parseForeignKeyMatchClauses(sql);
  }

  static String? _indexPredicate(String? sql) {
    if (sql == null) return null;
    final String? tail = _afterWhereKeyword(sql);
    if (tail == null) return null;
    final String normalized = _normalizeSqlFragment(tail);
    return normalized.isEmpty ? null : normalized;
  }

  static String? _afterWhereKeyword(String sql) {
    int i = 0;
    while (i < sql.length) {
      final String ch = sql[i];
      if (ch == "'" || ch == '"' || ch == '`' || ch == '[') {
        final String close = ch == '[' ? ']' : ch;
        i++;
        while (i < sql.length) {
          if (ch != '[' &&
              sql[i] == close &&
              i + 1 < sql.length &&
              sql[i + 1] == close) {
            i += 2;
            continue;
          }
          if (sql[i] == close) {
            i++;
            break;
          }
          i++;
        }
        continue;
      }
      if (ch == '-' && i + 1 < sql.length && sql[i + 1] == '-') {
        i += 2;
        while (i < sql.length && sql[i] != '\n' && sql[i] != '\r') {
          i++;
        }
        continue;
      }
      if (ch == '/' && i + 1 < sql.length && sql[i + 1] == '*') {
        i += 2;
        while (i + 1 < sql.length && !(sql[i] == '*' && sql[i + 1] == '/')) {
          i++;
        }
        i = i + 2 > sql.length ? sql.length : i + 2;
        continue;
      }
      if (i + 5 <= sql.length &&
          sql.substring(i, i + 5).toUpperCase() == 'WHERE') {
        final String before = i > 0 ? sql[i - 1] : '';
        final String after = i + 5 < sql.length ? sql[i + 5] : '';
        if (!_isSqlWordChar(before) && !_isSqlWordChar(after)) {
          return sql.substring(i + 5);
        }
      }
      i++;
    }
    return null;
  }

  static String _normalizeSqlFragment(String sql) {
    final StringBuffer out = StringBuffer();
    int i = 0;
    bool pendingSpace = false;
    String? quote;
    while (i < sql.length) {
      final String ch = sql[i];
      if (quote != null) {
        out.write(ch);
        i++;
        if (quote == "'" || quote == '"') {
          if (ch == quote) {
            if (i < sql.length && sql[i] == quote) {
              out.write(quote);
              i++;
            } else {
              quote = null;
            }
          }
        } else if (ch == quote) {
          quote = null;
        }
        continue;
      }
      if (ch == "'" || ch == '"' || ch == '`' || ch == '[') {
        if (pendingSpace && out.isNotEmpty) out.write(' ');
        pendingSpace = false;
        out.write(ch);
        quote = ch == '[' ? ']' : ch;
        i++;
        continue;
      }
      if (ch.trim().isEmpty) {
        pendingSpace = true;
        i++;
        continue;
      }
      if (pendingSpace && out.isNotEmpty) out.write(' ');
      pendingSpace = false;
      out.write(ch.toLowerCase());
      i++;
    }
    return out.toString().trim();
  }

  static _SchemaFingerprint? _matchSchemaFingerprint(_ActualSchema actual) {
    for (final _SchemaFingerprint candidate in _schemaFingerprints) {
      if (candidate.matches(actual)) return candidate;
    }
    return null;
  }

  static _SchemaFingerprint? _fingerprintForVersion(int version) {
    for (final _SchemaFingerprint fingerprint in _schemaFingerprints) {
      if (fingerprint.version == version) return fingerprint;
    }
    return null;
  }

  static String _schemaMismatchMessage(
    _ActualSchema actual,
    int oldVersion,
  ) {
    final List<String> actualTables = actual.tables.keys.toList()..sort();
    final _SchemaFingerprint? expected = _fingerprintForVersion(oldVersion);
    final List<String> differences = <String>[];

    void addDefinitionDifferences({
      required String table,
      required String category,
      required List<String> expectedList,
      required List<String> actualList,
      required String Function(String) describe,
      String Function(String)? duplicateIdentity,
    }) {
      final Map<String, int> expectedCounts = <String, int>{};
      final Map<String, int> actualCounts = <String, int>{};
      for (final String item in expectedList) {
        expectedCounts[item] = (expectedCounts[item] ?? 0) + 1;
      }
      for (final String item in actualList) {
        actualCounts[item] = (actualCounts[item] ?? 0) + 1;
      }
      final Set<String> exactKeys = <String>{
        ...expectedCounts.keys,
        ...actualCounts.keys,
      };
      final List<String> sortedKeys = exactKeys.toList()..sort();
      final List<String> missingItems = <String>[];
      final List<String> unexpectedItems = <String>[];
      final List<String> duplicateItems = <String>[];
      for (final String key in sortedKeys) {
        final int expectedCount = expectedCounts[key] ?? 0;
        final int actualCount = actualCounts[key] ?? 0;
        if (actualCount < expectedCount) {
          missingItems.add(
            '${describe(key)} (expected $expectedCount, found $actualCount)',
          );
        } else if (actualCount > expectedCount) {
          if (duplicateIdentity == null && actualCount > 1) {
            duplicateItems.add(
              '${describe(key)} (expected $expectedCount, '
              'found $actualCount)',
            );
          } else {
            unexpectedItems.add(
              '${describe(key)} (expected $expectedCount, '
              'found $actualCount)',
            );
          }
        }
      }
      if (duplicateIdentity != null) {
        final Map<String, List<String>> expectedGroups =
            <String, List<String>>{};
        final Map<String, List<String>> actualGroups = <String, List<String>>{};
        for (final String item in expectedList) {
          expectedGroups
              .putIfAbsent(duplicateIdentity(item), () => <String>[])
              .add(item);
        }
        for (final String item in actualList) {
          actualGroups
              .putIfAbsent(duplicateIdentity(item), () => <String>[])
              .add(item);
        }
        final List<String> groupKeys = <String>{
          ...expectedGroups.keys,
          ...actualGroups.keys,
        }.toList()
          ..sort();
        for (final String key in groupKeys) {
          final List<String> expectedGroup =
              expectedGroups[key] ?? const <String>[];
          final List<String> actualGroup =
              actualGroups[key] ?? const <String>[];
          if (actualGroup.length > expectedGroup.length &&
              actualGroup.length > 1) {
            final List<String> sortedActual = List<String>.of(actualGroup)
              ..sort();
            duplicateItems.add(
              '${sortedActual.map(describe).join(', ')} '
              '(expected ${expectedGroup.length}, '
              'found ${actualGroup.length})',
            );
          }
        }
      }
      if (missingItems.isNotEmpty) {
        differences.add(
          'missing $category in $table: ${missingItems.join(', ')}',
        );
      }
      if (unexpectedItems.isNotEmpty) {
        differences.add(
          'unexpected $category in $table: ${unexpectedItems.join(', ')}',
        );
      }
      if (duplicateItems.isNotEmpty) {
        differences.add(
          'duplicate $category in $table: ${duplicateItems.join(', ')}',
        );
      }
    }

    if (expected != null) {
      final List<String> missingTables = expected.tables.keys
          .where((String table) => !actual.tables.containsKey(table))
          .toList()
        ..sort();
      final List<String> unexpectedTables = actual.tables.keys
          .where((String table) => !expected.tables.containsKey(table))
          .toList()
        ..sort();
      if (missingTables.isNotEmpty) {
        differences.add('missing tables: ${missingTables.join(', ')}');
      }
      if (unexpectedTables.isNotEmpty) {
        differences.add('unexpected tables: ${unexpectedTables.join(', ')}');
      }
      final List<String> expectedTableNames = expected.tables.keys.toList()
        ..sort();
      for (final String table in expectedTableNames) {
        final _TableFingerprint exp = expected.tables[table]!;
        final _TableFingerprint? act = actual.tables[table];
        if (act == null) continue;
        addDefinitionDifferences(
          table: table,
          category: 'columns',
          expectedList: exp.columns,
          actualList: act.columns,
          describe: _describeColumn,
        );
        if (exp.autoIncrement != act.autoIncrement) {
          differences.add(
            'table option AUTOINCREMENT mismatch in $table '
            '(expected ${exp.autoIncrement}, found ${act.autoIncrement})',
          );
        }
        if (exp.withoutRowid != act.withoutRowid) {
          differences.add(
            'table option WITHOUT ROWID mismatch in $table '
            '(expected ${exp.withoutRowid}, found ${act.withoutRowid})',
          );
        }
        if (exp.strict != act.strict) {
          differences.add(
            'table option STRICT mismatch in $table '
            '(expected ${exp.strict}, found ${act.strict})',
          );
        }
        if (!_sameStringList(exp.matchClauses, act.matchClauses)) {
          differences.add(
            'foreign-key MATCH clauses mismatch in $table '
            '(expected ${exp.matchClauses}, found ${act.matchClauses})',
          );
        }
        addDefinitionDifferences(
          table: table,
          category: 'explicit indexes',
          expectedList: exp.explicitIndexes,
          actualList: act.explicitIndexes,
          describe: _describeIndex,
          duplicateIdentity: _explicitIndexShapeKey,
        );
        addDefinitionDifferences(
          table: table,
          category: 'autoindexes/constraints',
          expectedList: exp.autoIndexes,
          actualList: act.autoIndexes,
          describe: _describeAutoIndex,
        );
        addDefinitionDifferences(
          table: table,
          category: 'foreign keys',
          expectedList: exp.foreignKeys,
          actualList: act.foreignKeys,
          describe: _describeForeignKey,
          duplicateIdentity: _foreignKeyRelationshipKey,
        );
      }
    }
    if (actual.views.isNotEmpty) {
      differences.add(
        'unexpected views: ${actual.views.join(', ')} '
        '(expected 0, found ${actual.views.length})',
      );
    }
    final String detail = differences.isEmpty
        ? 'Actual tables: ${actualTables.join(', ')}.'
        : differences.join('; ');
    return 'Unrecognized or partial Khiarati database schema: declared '
        'version v$oldVersion, but the schema matches no supported version '
        'v1-v9. $detail Refusing to modify the database.';
  }

  /// Runs inside sqflite's exclusive open/upgrade transaction. Uses only
  /// SELECT/INSERT/UPDATE/PRAGMA statements: no CREATE, ALTER or DROP.
  static Future<void> _repairLoweredV9Schema(Database db) async {
    final List<Map<String, Object?>> banks = await db.query(
      'banks',
      columns: <String>[
        'id',
        'title',
        'description',
        'created_at',
        'updated_at',
      ],
      where: 'material_id IS NULL',
      orderBy: 'id ASC',
    );

    for (final Map<String, Object?> bank in banks) {
      final int bankId = bank['id'] as int;
      final String bankTitle = '${bank['title'] ?? ''}';
      try {
        // Always create a distinct material, even for equal bank titles.
        final int materialId = await db.insert('materials', <String, Object?>{
          'title': (bank['title'] as String?) ?? '',
          'description': (bank['description'] as String?) ?? '',
          'created_at': (bank['created_at'] as int?) ?? 0,
          'updated_at': (bank['updated_at'] as int?) ?? 0,
        });
        final int updated = await db.update(
          'banks',
          <String, Object?>{'material_id': materialId},
          where: 'id = ? AND material_id IS NULL',
          whereArgs: <Object?>[bankId],
        );
        if (updated != 1) {
          throw StateError(
            'Compatibility repair failed: bank $bankId was not updated exactly '
            'once. Rolling back.',
          );
        }
      } catch (error) {
        if (error is StateError) rethrow;
        throw StateError(
          'Compatibility repair failed while repairing bank $bankId '
          '("$bankTitle"): $error',
        );
      }
    }

    final List<Map<String, Object?>> remaining = await db.rawQuery(
      'SELECT COUNT(*) AS c FROM banks WHERE material_id IS NULL',
    );
    final int remainingNull = (remaining.first['c'] as int?) ?? 0;
    if (remainingNull != 0) {
      throw StateError(
        'Compatibility repair failed: $remainingNull bank(s) still have a '
        'NULL material_id. Rolling back.',
      );
    }

    final List<Map<String, Object?>> foreignKeyErrors =
        await db.rawQuery('PRAGMA foreign_key_check');
    if (foreignKeyErrors.isNotEmpty) {
      throw StateError(
        'Compatibility repair failed foreign-key validation: '
        '${foreignKeyErrors.take(5).toList()}. Rolling back.',
      );
    }

    final List<Map<String, Object?>> integrity = await db.rawQuery(
      'PRAGMA integrity_check',
    );
    final bool integrityOk = integrity.length == 1 &&
        '${integrity.first.values.first}'.toLowerCase() == 'ok';
    if (!integrityOk) {
      throw StateError(
        'Compatibility repair failed integrity check: '
        '${integrity.take(5).toList()}. Rolling back.',
      );
    }
  }

  static List<_SchemaFingerprint> _buildSchemaFingerprints() {
    final Map<String, _TableBuilder> builders = <String, _TableBuilder>{};
    final List<_SchemaFingerprint> snapshots = <_SchemaFingerprint>[];

    void addTable(
      String name,
      List<String> columns, {
      required bool autoIncrement,
      bool withoutRowid = false,
      bool strict = false,
      List<String> matchClauses = const <String>[],
    }) {
      builders[name] = _TableBuilder(
        columns: List<String>.of(columns),
        autoIncrement: autoIncrement,
        withoutRowid: withoutRowid,
        strict: strict,
        matchClauses: List<String>.of(matchClauses),
      );
    }

    void addColumns(String table, List<String> columns) {
      builders[table]!.columns.addAll(columns);
    }

    void setExplicitIndexes(String table, List<String> specs) {
      final List<String> list = builders[table]!.explicitIndexes;
      list.clear();
      list.addAll(specs);
    }

    void setAutoIndexes(String table, List<String> specs) {
      final List<String> list = builders[table]!.autoIndexes;
      list.clear();
      list.addAll(specs);
    }

    void setForeignKeys(String table, List<String> specs) {
      final List<String> list = builders[table]!.foreignKeys;
      list.clear();
      list.addAll(specs);
    }

    void snapshot(int version) {
      final Map<String, _TableFingerprint> tables =
          <String, _TableFingerprint>{};
      final List<String> names = builders.keys.toList()..sort();
      for (final String name in names) {
        final _TableBuilder b = builders[name]!;
        tables[name] = _TableFingerprint(
          columns: List<String>.of(b.columns)..sort(),
          explicitIndexes: List<String>.of(b.explicitIndexes)..sort(),
          autoIndexes: List<String>.of(b.autoIndexes)..sort(),
          foreignKeys: List<String>.of(b.foreignKeys)..sort(),
          autoIncrement: b.autoIncrement,
          withoutRowid: b.withoutRowid,
          strict: b.strict,
          matchClauses: List<String>.of(b.matchClauses)..sort(),
        );
      }
      snapshots.add(_SchemaFingerprint(version: version, tables: tables));
    }

    // v1
    addTable(
      'attempts',
      <String>[
        _col('attempted_at', 'INTEGER', 1, null, 0, 0),
        _col('id', 'INTEGER', 0, null, 1, 0),
        _col('is_correct', 'INTEGER', 1, null, 0, 0),
        _col('question_id', 'INTEGER', 1, null, 0, 0),
        _col('selected_index', 'INTEGER', 1, null, 0, 0),
      ],
      autoIncrement: true,
    );
    addTable(
      'banks',
      <String>[
        _col('created_at', 'INTEGER', 1, null, 0, 0),
        _col('description', 'TEXT', 1, '\'\'', 0, 0),
        _col('id', 'INTEGER', 0, null, 1, 0),
        _col('language', 'TEXT', 1, '\'en\'', 0, 0),
        _col('title', 'TEXT', 1, null, 0, 0),
        _col('updated_at', 'INTEGER', 1, null, 0, 0),
      ],
      autoIncrement: true,
    );
    addTable(
      'options',
      <String>[
        _col('id', 'INTEGER', 0, null, 1, 0),
        _col('position', 'INTEGER', 1, null, 0, 0),
        _col('question_id', 'INTEGER', 1, null, 0, 0),
        _col('text', 'TEXT', 1, null, 0, 0),
      ],
      autoIncrement: true,
    );
    addTable(
      'question_stats',
      <String>[
        _col('consecutive_correct', 'INTEGER', 1, '0', 0, 0),
        _col('consecutive_incorrect', 'INTEGER', 1, '0', 0, 0),
        _col('correct_attempts', 'INTEGER', 1, '0', 0, 0),
        _col('first_attempted_at', 'INTEGER', 0, null, 0, 0),
        _col('incorrect_attempts', 'INTEGER', 1, '0', 0, 0),
        _col('is_mastered', 'INTEGER', 1, '0', 0, 0),
        _col('last_attempted_at', 'INTEGER', 0, null, 0, 0),
        _col('last_selected_index', 'INTEGER', 0, null, 0, 0),
        _col('question_id', 'INTEGER', 0, null, 1, 0),
        _col('total_attempts', 'INTEGER', 1, '0', 0, 0),
      ],
      autoIncrement: false,
    );
    addTable(
      'questions',
      <String>[
        _col('bank_id', 'INTEGER', 1, null, 0, 0),
        _col('correct_index', 'INTEGER', 1, '0', 0, 0),
        _col('created_at', 'INTEGER', 1, null, 0, 0),
        _col('difficulty', 'TEXT', 1, '\'unspecified\'', 0, 0),
        _col('explanation', 'TEXT', 1, '\'\'', 0, 0),
        _col('external_id', 'TEXT', 1, null, 0, 0),
        _col('id', 'INTEGER', 0, null, 1, 0),
        _col('text', 'TEXT', 1, null, 0, 0),
        _col('topic', 'TEXT', 1, '\'\'', 0, 0),
        _col('updated_at', 'INTEGER', 1, null, 0, 0),
      ],
      autoIncrement: true,
    );
    setExplicitIndexes('attempts', <String>[
      _explicitIndexFingerprint('idx_attempts_question', 'attempts', 0, 0,
          <List<Object?>>[_ix('question_id', 0, 'BINARY')], null),
      _explicitIndexFingerprint('idx_attempts_time', 'attempts', 0, 0,
          <List<Object?>>[_ix('attempted_at', 0, 'BINARY')], null),
    ]);
    setForeignKeys('attempts', <String>[
      _foreignKeyFingerprint(0, 0, 'questions', 'question_id', 'id',
          'NO ACTION', 'CASCADE', 'NONE'),
    ]);
    setExplicitIndexes('options', <String>[
      _explicitIndexFingerprint('idx_options_question', 'options', 0, 0,
          <List<Object?>>[_ix('question_id', 0, 'BINARY')], null),
    ]);
    setAutoIndexes('options', <String>[
      _autoIndexFingerprint('u', 1, 0, <List<Object?>>[
        _ix('question_id', 0, 'BINARY'),
        _ix('position', 0, 'BINARY')
      ]),
    ]);
    setForeignKeys('options', <String>[
      _foreignKeyFingerprint(0, 0, 'questions', 'question_id', 'id',
          'NO ACTION', 'CASCADE', 'NONE'),
    ]);
    setForeignKeys('question_stats', <String>[
      _foreignKeyFingerprint(0, 0, 'questions', 'question_id', 'id',
          'NO ACTION', 'CASCADE', 'NONE'),
    ]);
    setExplicitIndexes('questions', <String>[
      _explicitIndexFingerprint('idx_questions_bank', 'questions', 0, 0,
          <List<Object?>>[_ix('bank_id', 0, 'BINARY')], null),
    ]);
    setAutoIndexes('questions', <String>[
      _autoIndexFingerprint('u', 1, 0, <List<Object?>>[
        _ix('bank_id', 0, 'BINARY'),
        _ix('external_id', 0, 'BINARY')
      ]),
    ]);
    setForeignKeys('questions', <String>[
      _foreignKeyFingerprint(
          0, 0, 'banks', 'bank_id', 'id', 'NO ACTION', 'CASCADE', 'NONE'),
    ]);
    snapshot(1);

    // v2
    addTable(
      'group_questions',
      <String>[
        _col('group_id', 'INTEGER', 1, null, 1, 0),
        _col('position', 'INTEGER', 1, '0', 0, 0),
        _col('question_id', 'INTEGER', 1, null, 2, 0),
      ],
      autoIncrement: false,
    );
    addTable(
      'study_groups',
      <String>[
        _col('bank_id', 'INTEGER', 1, null, 0, 0),
        _col('color', 'INTEGER', 0, null, 0, 0),
        _col('created_at', 'INTEGER', 1, null, 0, 0),
        _col('description', 'TEXT', 1, '\'\'', 0, 0),
        _col('icon', 'TEXT', 0, null, 0, 0),
        _col('id', 'INTEGER', 0, null, 1, 0),
        _col('last_studied_at', 'INTEGER', 0, null, 0, 0),
        _col('name', 'TEXT', 1, null, 0, 0),
        _col('position', 'INTEGER', 1, '0', 0, 0),
        _col('session_count', 'INTEGER', 1, '0', 0, 0),
        _col('updated_at', 'INTEGER', 1, null, 0, 0),
      ],
      autoIncrement: true,
    );
    setExplicitIndexes('group_questions', <String>[
      _explicitIndexFingerprint(
          'idx_group_questions_question',
          'group_questions',
          0,
          0,
          <List<Object?>>[_ix('question_id', 0, 'BINARY')],
          null),
    ]);
    setAutoIndexes('group_questions', <String>[
      _autoIndexFingerprint('pk', 1, 0, <List<Object?>>[
        _ix('group_id', 0, 'BINARY'),
        _ix('question_id', 0, 'BINARY')
      ]),
    ]);
    setForeignKeys('group_questions', <String>[
      _foreignKeyFingerprint(0, 0, 'questions', 'question_id', 'id',
          'NO ACTION', 'CASCADE', 'NONE'),
      _foreignKeyFingerprint(1, 0, 'study_groups', 'group_id', 'id',
          'NO ACTION', 'CASCADE', 'NONE'),
    ]);
    setExplicitIndexes('study_groups', <String>[
      _explicitIndexFingerprint('idx_study_groups_bank', 'study_groups', 0, 0,
          <List<Object?>>[_ix('bank_id', 0, 'BINARY')], null),
    ]);
    setForeignKeys('study_groups', <String>[
      _foreignKeyFingerprint(
          0, 0, 'banks', 'bank_id', 'id', 'NO ACTION', 'CASCADE', 'NONE'),
    ]);
    snapshot(2);

    // v3
    addTable(
      'chapters',
      <String>[
        _col('bank_id', 'INTEGER', 1, null, 0, 0),
        _col('created_at', 'INTEGER', 1, null, 0, 0),
        _col('description', 'TEXT', 1, '\'\'', 0, 0),
        _col('id', 'INTEGER', 0, null, 1, 0),
        _col('position', 'INTEGER', 1, '0', 0, 0),
        _col('title', 'TEXT', 1, null, 0, 0),
        _col('updated_at', 'INTEGER', 1, null, 0, 0),
      ],
      autoIncrement: true,
    );
    addTable(
      'lectures',
      <String>[
        _col('chapter_id', 'INTEGER', 1, null, 0, 0),
        _col('created_at', 'INTEGER', 1, null, 0, 0),
        _col('description', 'TEXT', 1, '\'\'', 0, 0),
        _col('id', 'INTEGER', 0, null, 1, 0),
        _col('position', 'INTEGER', 1, '0', 0, 0),
        _col('title', 'TEXT', 1, null, 0, 0),
        _col('updated_at', 'INTEGER', 1, null, 0, 0),
      ],
      autoIncrement: true,
    );
    addColumns('questions', <String>[
      _col('lecture_id', 'INTEGER', 0, null, 0, 0),
    ]);
    setExplicitIndexes('chapters', <String>[
      _explicitIndexFingerprint('idx_chapters_bank', 'chapters', 0, 0,
          <List<Object?>>[_ix('bank_id', 0, 'BINARY')], null),
    ]);
    setForeignKeys('chapters', <String>[
      _foreignKeyFingerprint(
          0, 0, 'banks', 'bank_id', 'id', 'NO ACTION', 'CASCADE', 'NONE'),
    ]);
    setExplicitIndexes('lectures', <String>[
      _explicitIndexFingerprint('idx_lectures_chapter', 'lectures', 0, 0,
          <List<Object?>>[_ix('chapter_id', 0, 'BINARY')], null),
    ]);
    setForeignKeys('lectures', <String>[
      _foreignKeyFingerprint(
          0, 0, 'chapters', 'chapter_id', 'id', 'NO ACTION', 'CASCADE', 'NONE'),
    ]);
    setExplicitIndexes('questions', <String>[
      _explicitIndexFingerprint('idx_questions_bank', 'questions', 0, 0,
          <List<Object?>>[_ix('bank_id', 0, 'BINARY')], null),
      _explicitIndexFingerprint('idx_questions_lecture', 'questions', 0, 0,
          <List<Object?>>[_ix('lecture_id', 0, 'BINARY')], null),
    ]);
    setForeignKeys('questions', <String>[
      _foreignKeyFingerprint(0, 0, 'lectures', 'lecture_id', 'id', 'NO ACTION',
          'SET NULL', 'NONE'),
      _foreignKeyFingerprint(
          1, 0, 'banks', 'bank_id', 'id', 'NO ACTION', 'CASCADE', 'NONE'),
    ]);
    snapshot(3);

    // v4
    addTable(
      'bookmarks',
      <String>[
        _col('created_at', 'INTEGER', 1, null, 0, 0),
        _col('id', 'INTEGER', 0, null, 1, 0),
        _col('question_id', 'INTEGER', 1, null, 0, 0),
      ],
      autoIncrement: true,
    );
    addTable(
      'notes',
      <String>[
        _col('bank_id', 'INTEGER', 1, null, 0, 0),
        _col('body', 'TEXT', 1, '\'\'', 0, 0),
        _col('created_at', 'INTEGER', 1, null, 0, 0),
        _col('id', 'INTEGER', 0, null, 1, 0),
        _col('lecture_id', 'INTEGER', 0, null, 0, 0),
        _col('title', 'TEXT', 1, null, 0, 0),
        _col('updated_at', 'INTEGER', 1, null, 0, 0),
      ],
      autoIncrement: true,
    );
    setExplicitIndexes('bookmarks', <String>[
      _explicitIndexFingerprint('idx_bookmarks_question', 'bookmarks', 0, 0,
          <List<Object?>>[_ix('question_id', 0, 'BINARY')], null),
    ]);
    setAutoIndexes('bookmarks', <String>[
      _autoIndexFingerprint(
          'u', 1, 0, <List<Object?>>[_ix('question_id', 0, 'BINARY')]),
    ]);
    setForeignKeys('bookmarks', <String>[
      _foreignKeyFingerprint(0, 0, 'questions', 'question_id', 'id',
          'NO ACTION', 'CASCADE', 'NONE'),
    ]);
    setExplicitIndexes('notes', <String>[
      _explicitIndexFingerprint('idx_notes_bank', 'notes', 0, 0,
          <List<Object?>>[_ix('bank_id', 0, 'BINARY')], null),
    ]);
    setForeignKeys('notes', <String>[
      _foreignKeyFingerprint(0, 0, 'lectures', 'lecture_id', 'id', 'NO ACTION',
          'SET NULL', 'NONE'),
      _foreignKeyFingerprint(
          1, 0, 'banks', 'bank_id', 'id', 'NO ACTION', 'CASCADE', 'NONE'),
    ]);
    snapshot(4);

    // v5
    addTable(
      'terms',
      <String>[
        _col('bank_id', 'INTEGER', 1, null, 0, 0),
        _col('created_at', 'INTEGER', 1, null, 0, 0),
        _col('id', 'INTEGER', 0, null, 1, 0),
        _col('lecture_id', 'INTEGER', 0, null, 0, 0),
        _col('note', 'TEXT', 1, '\'\'', 0, 0),
        _col('term_ar', 'TEXT', 1, null, 0, 0),
        _col('term_en', 'TEXT', 1, null, 0, 0),
        _col('updated_at', 'INTEGER', 1, null, 0, 0),
      ],
      autoIncrement: true,
    );
    setExplicitIndexes('terms', <String>[
      _explicitIndexFingerprint('idx_terms_bank', 'terms', 0, 0,
          <List<Object?>>[_ix('bank_id', 0, 'BINARY')], null),
      _explicitIndexFingerprint('idx_terms_lecture', 'terms', 0, 0,
          <List<Object?>>[_ix('lecture_id', 0, 'BINARY')], null),
    ]);
    setForeignKeys('terms', <String>[
      _foreignKeyFingerprint(0, 0, 'lectures', 'lecture_id', 'id', 'NO ACTION',
          'SET NULL', 'NONE'),
      _foreignKeyFingerprint(
          1, 0, 'banks', 'bank_id', 'id', 'NO ACTION', 'CASCADE', 'NONE'),
    ]);
    snapshot(5);

    // v6
    addTable(
      'exam_questions',
      <String>[
        _col('correct_index', 'INTEGER', 1, null, 0, 0),
        _col('exam_id', 'INTEGER', 1, null, 0, 0),
        _col('id', 'INTEGER', 0, null, 1, 0),
        _col('is_correct', 'INTEGER', 1, '0', 0, 0),
        _col('position', 'INTEGER', 1, '0', 0, 0),
        _col('question_id', 'INTEGER', 0, null, 0, 0),
        _col('question_text', 'TEXT', 1, null, 0, 0),
        _col('selected_index', 'INTEGER', 0, null, 0, 0),
        _col('topic', 'TEXT', 1, '\'\'', 0, 0),
      ],
      autoIncrement: true,
    );
    addTable(
      'exams',
      <String>[
        _col('answered_count', 'INTEGER', 1, null, 0, 0),
        _col('bank_id', 'INTEGER', 0, null, 0, 0),
        _col('bank_title', 'TEXT', 1, null, 0, 0),
        _col('correct_count', 'INTEGER', 1, null, 0, 0),
        _col('duration_seconds', 'INTEGER', 1, null, 0, 0),
        _col('finished_at', 'INTEGER', 1, null, 0, 0),
        _col('id', 'INTEGER', 0, null, 1, 0),
        _col('started_at', 'INTEGER', 1, null, 0, 0),
        _col('subject_scope', 'TEXT', 1, '\'\'', 0, 0),
        _col('total_questions', 'INTEGER', 1, null, 0, 0),
      ],
      autoIncrement: true,
    );
    addTable(
      'flashcard_reviews',
      <String>[
        _col('consecutive_known', 'INTEGER', 1, '0', 0, 0),
        _col('flashcard_id', 'INTEGER', 0, null, 1, 0),
        _col('is_mastered', 'INTEGER', 1, '0', 0, 0),
        _col('known_count', 'INTEGER', 1, '0', 0, 0),
        _col('last_reviewed_at', 'INTEGER', 0, null, 0, 0),
        _col('unknown_count', 'INTEGER', 1, '0', 0, 0),
      ],
      autoIncrement: false,
    );
    addTable(
      'flashcards',
      <String>[
        _col('back', 'TEXT', 1, null, 0, 0),
        _col('bank_id', 'INTEGER', 1, null, 0, 0),
        _col('created_at', 'INTEGER', 1, null, 0, 0),
        _col('explanation', 'TEXT', 1, '\'\'', 0, 0),
        _col('front', 'TEXT', 1, null, 0, 0),
        _col('id', 'INTEGER', 0, null, 1, 0),
        _col('lecture_id', 'INTEGER', 0, null, 0, 0),
        _col('updated_at', 'INTEGER', 1, null, 0, 0),
      ],
      autoIncrement: true,
    );
    addColumns('notes', <String>[
      _col('chapter_id', 'INTEGER', 0, null, 0, 0),
      _col('question_id', 'INTEGER', 0, null, 0, 0),
    ]);
    addColumns('questions', <String>[
      _col('is_deleted', 'INTEGER', 1, '0', 0, 0),
      _col('question_type', 'TEXT', 1, '\'mcq\'', 0, 0),
    ]);
    setExplicitIndexes('exam_questions', <String>[
      _explicitIndexFingerprint('idx_exam_questions_exam', 'exam_questions', 0,
          0, <List<Object?>>[_ix('exam_id', 0, 'BINARY')], null),
    ]);
    setForeignKeys('exam_questions', <String>[
      _foreignKeyFingerprint(
          0, 0, 'exams', 'exam_id', 'id', 'NO ACTION', 'CASCADE', 'NONE'),
    ]);
    setExplicitIndexes('exams', <String>[
      _explicitIndexFingerprint('idx_exams_bank', 'exams', 0, 0,
          <List<Object?>>[_ix('bank_id', 0, 'BINARY')], null),
    ]);
    setExplicitIndexes('flashcard_reviews', <String>[
      _explicitIndexFingerprint(
          'idx_flashcard_reviews_flashcard',
          'flashcard_reviews',
          0,
          0,
          <List<Object?>>[_ix('flashcard_id', 0, 'BINARY')],
          null),
    ]);
    setForeignKeys('flashcard_reviews', <String>[
      _foreignKeyFingerprint(0, 0, 'flashcards', 'flashcard_id', 'id',
          'NO ACTION', 'CASCADE', 'NONE'),
    ]);
    setExplicitIndexes('flashcards', <String>[
      _explicitIndexFingerprint('idx_flashcards_bank', 'flashcards', 0, 0,
          <List<Object?>>[_ix('bank_id', 0, 'BINARY')], null),
    ]);
    setForeignKeys('flashcards', <String>[
      _foreignKeyFingerprint(0, 0, 'lectures', 'lecture_id', 'id', 'NO ACTION',
          'SET NULL', 'NONE'),
      _foreignKeyFingerprint(
          1, 0, 'banks', 'bank_id', 'id', 'NO ACTION', 'CASCADE', 'NONE'),
    ]);
    setForeignKeys('notes', <String>[
      _foreignKeyFingerprint(0, 0, 'questions', 'question_id', 'id',
          'NO ACTION', 'SET NULL', 'NONE'),
      _foreignKeyFingerprint(1, 0, 'chapters', 'chapter_id', 'id', 'NO ACTION',
          'SET NULL', 'NONE'),
      _foreignKeyFingerprint(2, 0, 'lectures', 'lecture_id', 'id', 'NO ACTION',
          'SET NULL', 'NONE'),
      _foreignKeyFingerprint(
          3, 0, 'banks', 'bank_id', 'id', 'NO ACTION', 'CASCADE', 'NONE'),
    ]);
    setExplicitIndexes('questions', <String>[
      _explicitIndexFingerprint('idx_questions_bank', 'questions', 0, 0,
          <List<Object?>>[_ix('bank_id', 0, 'BINARY')], null),
      _explicitIndexFingerprint('idx_questions_lecture', 'questions', 0, 0,
          <List<Object?>>[_ix('lecture_id', 0, 'BINARY')], null),
      _explicitIndexFingerprint(
          'idx_questions_type_deleted',
          'questions',
          0,
          0,
          <List<Object?>>[
            _ix('question_type', 0, 'BINARY'),
            _ix('is_deleted', 0, 'BINARY')
          ],
          null),
    ]);
    snapshot(6);

    // v7
    addTable(
      'ai_generation_operations',
      <String>[
        _col('bank_id', 'INTEGER', 0, null, 0, 0),
        _col('bank_title', 'TEXT', 1, '\'\'', 0, 0),
        _col('completed_batches', 'INTEGER', 1, '0', 0, 0),
        _col('created_at', 'INTEGER', 1, null, 0, 0),
        _col('difficulty', 'TEXT', 1, null, 0, 0),
        _col('error_code', 'TEXT', 1, '\'\'', 0, 0),
        _col('error_detail', 'TEXT', 1, '\'\'', 0, 0),
        _col('finished_at', 'INTEGER', 0, null, 0, 0),
        _col('generated_count', 'INTEGER', 1, '0', 0, 0),
        _col('id', 'TEXT', 0, null, 1, 0),
        _col('material_id', 'INTEGER', 1, null, 0, 0),
        _col('material_title', 'TEXT', 1, null, 0, 0),
        _col('model', 'TEXT', 1, null, 0, 0),
        _col('output_language', 'TEXT', 1, null, 0, 0),
        _col('question_type', 'TEXT', 1, null, 0, 0),
        _col('rejected_duplicates', 'INTEGER', 1, '0', 0, 0),
        _col('requested_count', 'INTEGER', 1, null, 0, 0),
        _col('source_file_path', 'TEXT', 1, '\'\'', 0, 0),
        _col('source_kind', 'TEXT', 1, null, 0, 0),
        _col('source_language', 'TEXT', 1, '\'ar\'', 0, 0),
        _col('source_text', 'TEXT', 1, '\'\'', 0, 0),
        _col('source_title', 'TEXT', 1, '\'\'', 0, 0),
        _col('stage', 'TEXT', 1, null, 0, 0),
        _col('started_at', 'INTEGER', 0, null, 0, 0),
        _col('status', 'TEXT', 1, null, 0, 0),
        _col('target_language', 'TEXT', 1, '\'en\'', 0, 0),
        _col('updated_at', 'INTEGER', 1, null, 0, 0),
      ],
      autoIncrement: false,
    );
    addColumns('banks', <String>[
      _col('material_id', 'INTEGER', 0, null, 0, 0),
      _col('question_type', 'TEXT', 1, '\'multipleChoice\'', 0, 0),
    ]);
    addTable(
      'materials',
      <String>[
        _col('created_at', 'INTEGER', 1, null, 0, 0),
        _col('description', 'TEXT', 1, '\'\'', 0, 0),
        _col('id', 'INTEGER', 0, null, 1, 0),
        _col('title', 'TEXT', 1, null, 0, 0),
        _col('updated_at', 'INTEGER', 1, null, 0, 0),
      ],
      autoIncrement: true,
    );
    addColumns('questions', <String>[
      _col('accepted_answers', 'TEXT', 1, '\'[]\'', 0, 0),
      _col('answer_text', 'TEXT', 1, '\'\'', 0, 0),
      _col('dedupe_key', 'TEXT', 1, '\'\'', 0, 0),
      _col('learning_objective', 'TEXT', 1, '\'\'', 0, 0),
      _col('source_language', 'TEXT', 1, '\'\'', 0, 0),
      _col('target_language', 'TEXT', 1, '\'\'', 0, 0),
    ]);
    setExplicitIndexes('ai_generation_operations', <String>[
      _explicitIndexFingerprint(
          'idx_ai_ops_material',
          'ai_generation_operations',
          0,
          0,
          <List<Object?>>[_ix('material_id', 0, 'BINARY')],
          null),
      _explicitIndexFingerprint('idx_ai_ops_status', 'ai_generation_operations',
          0, 0, <List<Object?>>[_ix('status', 0, 'BINARY')], null),
    ]);
    setAutoIndexes('ai_generation_operations', <String>[
      _autoIndexFingerprint(
          'pk', 1, 0, <List<Object?>>[_ix('id', 0, 'BINARY')]),
    ]);
    setForeignKeys('ai_generation_operations', <String>[
      _foreignKeyFingerprint(
          0, 0, 'banks', 'bank_id', 'id', 'NO ACTION', 'SET NULL', 'NONE'),
      _foreignKeyFingerprint(1, 0, 'materials', 'material_id', 'id',
          'NO ACTION', 'CASCADE', 'NONE'),
    ]);
    setForeignKeys('banks', <String>[
      _foreignKeyFingerprint(0, 0, 'materials', 'material_id', 'id',
          'NO ACTION', 'CASCADE', 'NONE'),
    ]);
    setExplicitIndexes('questions', <String>[
      _explicitIndexFingerprint('idx_questions_bank', 'questions', 0, 0,
          <List<Object?>>[_ix('bank_id', 0, 'BINARY')], null),
      _explicitIndexFingerprint(
          'idx_questions_dedupe',
          'questions',
          1,
          1,
          <List<Object?>>[
            _ix('bank_id', 0, 'BINARY'),
            _ix('dedupe_key', 0, 'BINARY')
          ],
          'dedupe_key <> \'\''),
      _explicitIndexFingerprint('idx_questions_lecture', 'questions', 0, 0,
          <List<Object?>>[_ix('lecture_id', 0, 'BINARY')], null),
      _explicitIndexFingerprint(
          'idx_questions_type_deleted',
          'questions',
          0,
          0,
          <List<Object?>>[
            _ix('question_type', 0, 'BINARY'),
            _ix('is_deleted', 0, 'BINARY')
          ],
          null),
    ]);
    snapshot(7);

    // v8
    addColumns('ai_generation_operations', <String>[
      _col('resource_kind', 'TEXT', 1, '\'questions\'', 0, 0),
      _col('source_remote_uri', 'TEXT', 1, '\'\'', 0, 0),
    ]);
    addColumns('banks', <String>[
      _col('resource_kind', 'TEXT', 1, '\'questions\'', 0, 0),
    ]);
    addColumns('materials', <String>[
      _col('source_file_name', 'TEXT', 1, '\'\'', 0, 0),
      _col('source_file_path', 'TEXT', 1, '\'\'', 0, 0),
      _col('source_kind', 'TEXT', 1, '\'\'', 0, 0),
      _col('source_text', 'TEXT', 1, '\'\'', 0, 0),
    ]);
    snapshot(8);

    // v9
    addColumns('banks', <String>[
      _col('target_count', 'INTEGER', 1, '0', 0, 0),
    ]);
    addColumns('materials', <String>[
      _col('icon', 'TEXT', 1, '\'\'', 0, 0),
    ]);
    addTable(
      'sources',
      <String>[
        _col('created_at', 'INTEGER', 1, null, 0, 0),
        _col('file_name', 'TEXT', 1, '\'\'', 0, 0),
        _col('file_path', 'TEXT', 1, '\'\'', 0, 0),
        _col('id', 'INTEGER', 0, null, 1, 0),
        _col('kind', 'TEXT', 1, '\'text\'', 0, 0),
        _col('material_id', 'INTEGER', 1, null, 0, 0),
        _col('text', 'TEXT', 1, '\'\'', 0, 0),
        _col('title', 'TEXT', 1, '\'\'', 0, 0),
        _col('updated_at', 'INTEGER', 1, null, 0, 0),
      ],
      autoIncrement: true,
    );
    setExplicitIndexes('sources', <String>[
      _explicitIndexFingerprint('idx_sources_material', 'sources', 0, 0,
          <List<Object?>>[_ix('material_id', 0, 'BINARY')], null),
    ]);
    setForeignKeys('sources', <String>[
      _foreignKeyFingerprint(0, 0, 'materials', 'material_id', 'id',
          'NO ACTION', 'CASCADE', 'NONE'),
    ]);
    snapshot(9);

    return snapshots;
  }

  /// Forward-only migrations. Every schema change appends an
  /// `if (oldVersion < N)` block here and bumps [AppConstants.databaseVersion].
  /// Migrations must be additive or must copy data forward; they may never drop
  /// a student's learning history.
  static Future<void> _onUpgrade(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    await _rejectUserDefinedTriggers(db);
    await _rejectVirtualTables(db);
    if (await _preflightSchemaCompatibility(db, oldVersion, newVersion)) {
      return;
    }
    if (oldVersion < 2) {
      // v2 adds study groups. Purely additive: existing banks, questions and
      // learning history are untouched.
      await _createStudyGroupTables(db);
    }
    if (oldVersion < 3) {
      // v3 adds subjects > chapters > lectures. Existing banks become the
      // subjects; existing questions stay in their bank with no lecture and
      // keep all learning history.
      await _createCurriculumTables(db);
      await db.execute(
        'ALTER TABLE questions ADD COLUMN '
        'lecture_id INTEGER REFERENCES lectures(id) ON DELETE SET NULL',
      );
      await db.execute(
        'CREATE INDEX idx_questions_lecture ON questions(lecture_id)',
      );
    }
    if (oldVersion < 4) {
      // v4 adds notes and bookmarks. Purely additive; no existing row moves.
      await _createStudyToolTables(db);
    }
    if (oldVersion < 5) {
      // v5 adds bilingual terminology. Purely additive.
      await _createTermTables(db);
    }
    if (oldVersion < 6) {
      // v6 adds the distinct True/False question type and soft-delete flag,
      // note relationships to chapters/questions, custom flashcards with their
      // own review stats, and exam history kept separate from practice
      // attempts. Purely additive: existing rows keep all history.
      await db.execute(
        "ALTER TABLE questions ADD COLUMN question_type TEXT NOT NULL DEFAULT 'mcq'",
      );
      await db.execute(
        'ALTER TABLE questions ADD COLUMN is_deleted INTEGER NOT NULL DEFAULT 0',
      );
      await db.execute(
        'ALTER TABLE notes ADD COLUMN chapter_id INTEGER '
        'REFERENCES chapters(id) ON DELETE SET NULL',
      );
      await db.execute(
        'ALTER TABLE notes ADD COLUMN question_id INTEGER '
        'REFERENCES questions(id) ON DELETE SET NULL',
      );
      await _createV6Tables(db);
    }
    if (oldVersion < 7) {
      // v7 adds the material > bank hierarchy, one question type per bank,
      // answer-based generated question columns, per-bank duplicate
      // fingerprints and durable AI-generation operation records. Every
      // existing bank becomes its own material with one bank (legacy flat
      // behavior preserved), and no question or learning history is touched.
      await db.execute('''
        CREATE TABLE materials (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          title TEXT NOT NULL,
          description TEXT NOT NULL DEFAULT '',
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL
        )
      ''');
      await db.execute(
        'ALTER TABLE banks ADD COLUMN material_id INTEGER '
        'REFERENCES materials(id) ON DELETE CASCADE',
      );
      await db.execute(
        'ALTER TABLE banks ADD COLUMN question_type TEXT NOT NULL '
        "DEFAULT 'multipleChoice'",
      );
      final List<Map<String, Object?>> banks =
          await db.query('banks', orderBy: 'id ASC');
      for (final Map<String, Object?> bank in banks) {
        final int materialId = await db.insert('materials', <String, Object?>{
          'title': (bank['title'] as String?) ?? '',
          'description': (bank['description'] as String?) ?? '',
          'created_at': (bank['created_at'] as int?) ?? 0,
          'updated_at': (bank['updated_at'] as int?) ?? 0,
        });
        await db.update(
          'banks',
          <String, Object?>{'material_id': materialId},
          where: 'id = ?',
          whereArgs: <Object?>[bank['id']],
        );
      }
      await db.execute(
        "ALTER TABLE questions ADD COLUMN answer_text TEXT NOT NULL DEFAULT ''",
      );
      await db.execute(
        'ALTER TABLE questions ADD COLUMN accepted_answers TEXT NOT NULL '
        "DEFAULT '[]'",
      );
      await db.execute(
        'ALTER TABLE questions ADD COLUMN learning_objective TEXT NOT NULL '
        "DEFAULT ''",
      );
      await db.execute(
        'ALTER TABLE questions ADD COLUMN source_language TEXT NOT NULL '
        "DEFAULT ''",
      );
      await db.execute(
        'ALTER TABLE questions ADD COLUMN target_language TEXT NOT NULL '
        "DEFAULT ''",
      );
      await db.execute(
        "ALTER TABLE questions ADD COLUMN dedupe_key TEXT NOT NULL DEFAULT ''",
      );
      await db.execute(
        'CREATE UNIQUE INDEX idx_questions_dedupe ON questions(bank_id, '
        "dedupe_key) WHERE dedupe_key <> ''",
      );
      await _createAiGenerationTables(db, includeV8Columns: false);
    }
    if (oldVersion < 8) {
      // v8 adds workspace source fields on materials, resource_kind on banks
      // and operations (questions vs flashcards), and remote file references
      // for large PDFs uploaded through the direct Gemini Files API. Purely
      // additive; existing rows and history are untouched.
      await db.execute(
        "ALTER TABLE materials ADD COLUMN source_kind TEXT NOT NULL DEFAULT ''",
      );
      await db.execute(
        "ALTER TABLE materials ADD COLUMN source_text TEXT NOT NULL DEFAULT ''",
      );
      await db.execute(
        'ALTER TABLE materials ADD COLUMN source_file_name TEXT NOT NULL '
        "DEFAULT ''",
      );
      await db.execute(
        'ALTER TABLE materials ADD COLUMN source_file_path TEXT NOT NULL '
        "DEFAULT ''",
      );
      await db.execute(
        'ALTER TABLE banks ADD COLUMN resource_kind TEXT NOT NULL '
        "DEFAULT 'questions'",
      );
      await db.execute(
        'ALTER TABLE ai_generation_operations ADD COLUMN source_remote_uri '
        "TEXT NOT NULL DEFAULT ''",
      );
      await db.execute(
        'ALTER TABLE ai_generation_operations ADD COLUMN resource_kind '
        "TEXT NOT NULL DEFAULT 'questions'",
      );
    }
    if (oldVersion < 9) {
      // v9 adds subject icons, per-bank generation targets and a dedicated
      // multi-source table belonging to each subject. Existing legacy source
      // fields are copied forward into source rows; questions and history are
      // untouched.
      await db.execute(
        "ALTER TABLE materials ADD COLUMN icon TEXT NOT NULL DEFAULT ''",
      );
      await db.execute(
        'ALTER TABLE banks ADD COLUMN target_count INTEGER NOT NULL DEFAULT 0',
      );
      await _createSubjectSourceTable(db);
      final List<Map<String, Object?>> legacy =
          await db.query('materials', orderBy: 'id ASC');
      for (final Map<String, Object?> material in legacy) {
        final String kind = (material['source_kind'] as String?) ?? '';
        final String text = (material['source_text'] as String?) ?? '';
        final String fileName = (material['source_file_name'] as String?) ?? '';
        final String filePath = (material['source_file_path'] as String?) ?? '';
        final bool hasText = text.trim().isNotEmpty;
        final bool hasFile =
            fileName.trim().isNotEmpty || filePath.trim().isNotEmpty;
        if (!hasText && !hasFile) continue;
        final String resolvedKind = kind == 'pdf' ? 'pdf' : 'text';
        final String title = resolvedKind == 'pdf'
            ? (fileName.trim().isEmpty ? 'PDF' : fileName.trim())
            : 'Text source';
        final int stamp = (material['updated_at'] as int?) ??
            (material['created_at'] as int?) ??
            0;
        await db.insert('sources', <String, Object?>{
          'material_id': material['id'],
          'kind': resolvedKind,
          'title': title,
          'text': resolvedKind == 'text' ? text : '',
          'file_name': fileName,
          'file_path': filePath,
          'created_at': (material['created_at'] as int?) ?? stamp,
          'updated_at': stamp,
        });
      }
    }
  }
}

class _TableOptions {
  const _TableOptions({
    required this.autoIncrement,
    required this.withoutRowid,
    required this.strict,
  });

  final bool autoIncrement;
  final bool withoutRowid;
  final bool strict;
}

class _TableBuilder {
  _TableBuilder({
    required this.columns,
    required this.autoIncrement,
    required this.withoutRowid,
    required this.strict,
    required this.matchClauses,
  });

  final List<String> columns;
  final List<String> explicitIndexes = <String>[];
  final List<String> autoIndexes = <String>[];
  final List<String> foreignKeys = <String>[];
  final bool autoIncrement;
  final bool withoutRowid;
  final bool strict;
  final List<String> matchClauses;
}

class _TableFingerprint {
  const _TableFingerprint({
    required this.columns,
    required this.explicitIndexes,
    required this.autoIndexes,
    required this.foreignKeys,
    required this.autoIncrement,
    required this.withoutRowid,
    required this.strict,
    required this.matchClauses,
  });

  final List<String> columns;
  final List<String> explicitIndexes;
  final List<String> autoIndexes;
  final List<String> foreignKeys;
  final bool autoIncrement;
  final bool withoutRowid;
  final bool strict;
  final List<String> matchClauses;

  bool matches(_TableFingerprint other) {
    return autoIncrement == other.autoIncrement &&
        withoutRowid == other.withoutRowid &&
        strict == other.strict &&
        _sameStringList(columns, other.columns) &&
        _sameStringList(explicitIndexes, other.explicitIndexes) &&
        _sameStringList(autoIndexes, other.autoIndexes) &&
        _sameStringList(foreignKeys, other.foreignKeys) &&
        _sameStringList(matchClauses, other.matchClauses);
  }
}

class _ActualSchema {
  const _ActualSchema({required this.tables, required this.views});

  final Map<String, _TableFingerprint> tables;
  final List<String> views;
}

class _SchemaFingerprint {
  const _SchemaFingerprint({required this.version, required this.tables});

  final int version;
  final Map<String, _TableFingerprint> tables;

  bool matches(_ActualSchema actual) {
    if (actual.views.isNotEmpty) return false;
    if (tables.length != actual.tables.length) return false;
    for (final MapEntry<String, _TableFingerprint> entry in tables.entries) {
      final _TableFingerprint? actualTable = actual.tables[entry.key];
      if (actualTable == null || !entry.value.matches(actualTable)) {
        return false;
      }
    }
    return true;
  }
}

bool _sameStringList(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (int i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

String _col(
  String name,
  String type,
  int notNull,
  String? defaultValue,
  int pk,
  int hidden,
) {
  return jsonEncode(<Object?>[
    name,
    type.trim().toUpperCase(),
    notNull == 0 ? 0 : 1,
    defaultValue,
    pk,
    hidden,
  ]);
}

List<Object?> _ix(String? name, int desc, String coll) {
  return <Object?>[
    name,
    desc == 0 ? 0 : 1,
    coll.trim().toUpperCase(),
  ];
}

String _explicitIndexFingerprint(
  String name,
  String table,
  int unique,
  int partial,
  List<List<Object?>> columns,
  String? predicate,
) {
  return jsonEncode(<Object?>[
    name,
    table,
    unique == 0 ? 0 : 1,
    partial == 0 ? 0 : 1,
    columns,
    predicate,
  ]);
}

String _autoIndexFingerprint(
  String origin,
  int unique,
  int partial,
  List<List<Object?>> columns,
) {
  return jsonEncode(<Object?>[
    origin.trim().toLowerCase(),
    unique == 0 ? 0 : 1,
    partial == 0 ? 0 : 1,
    columns,
  ]);
}

String _foreignKeyFingerprint(
  int id,
  int seq,
  String parentTable,
  String from,
  String to,
  String onUpdate,
  String onDelete,
  String match,
) {
  return jsonEncode(<Object?>[
    id,
    seq,
    parentTable,
    from,
    to,
    onUpdate.trim().toUpperCase(),
    onDelete.trim().toUpperCase(),
    match.trim().toUpperCase(),
  ]);
}

bool _isSqlWordChar(String ch) {
  if (ch.isEmpty) return false;
  final int c = ch.codeUnitAt(0);
  return (c >= 48 && c <= 57) ||
      (c >= 65 && c <= 90) ||
      (c >= 97 && c <= 122) ||
      c == 95;
}

String _describeIndex(String signature) {
  try {
    final Object? decoded = jsonDecode(signature);
    if (decoded is List<Object?> && decoded.length >= 6) {
      final List<Object?> cols = decoded[4] as List<Object?>;
      final String columns = cols
          .map((Object? col) => col is List<Object?>
              ? '${col[0]}${col[1] == 1 ? ' DESC' : ''}/${col[2]}'
              : '$col')
          .join(', ');
      final String predicate = decoded[5] == null ? '' : ' WHERE ${decoded[5]}';
      return '${decoded[0]} ON ${decoded[1]} '
          'unique=${decoded[2]} partial=${decoded[3]} '
          'columns=[$columns]$predicate';
    }
  } on FormatException {
    // Fall through to raw signature.
  }
  return signature;
}

String _describeAutoIndex(String signature) {
  try {
    final Object? decoded = jsonDecode(signature);
    if (decoded is List<Object?> && decoded.length >= 4) {
      final List<Object?> cols = decoded[3] as List<Object?>;
      final String columns = cols
          .map((Object? col) => col is List<Object?>
              ? '${col[0]}${col[1] == 1 ? ' DESC' : ''}/${col[2]}'
              : '$col')
          .join(', ');
      return 'origin=${decoded[0]} unique=${decoded[1]} '
          'partial=${decoded[2]} columns=[$columns]';
    }
  } on FormatException {
    // Fall through to raw signature.
  }
  return signature;
}

String _explicitIndexShapeKey(String signature) {
  try {
    final Object? decoded = jsonDecode(signature);
    if (decoded is List<Object?> && decoded.length >= 6) {
      return jsonEncode(<Object?>[
        decoded[1],
        decoded[2],
        decoded[3],
        decoded[4],
        decoded[5],
      ]);
    }
  } on FormatException {
    // Fall through to raw signature.
  }
  return signature;
}

String _foreignKeyRelationshipKey(String signature) {
  try {
    final Object? decoded = jsonDecode(signature);
    if (decoded is List<Object?> && decoded.length >= 8) {
      return jsonEncode(<Object?>[
        decoded[1],
        decoded[2],
        decoded[3],
        decoded[4],
        decoded[5],
        decoded[6],
        decoded[7],
      ]);
    }
  } on FormatException {
    // Fall through to raw signature.
  }
  return signature;
}

String _describeForeignKey(String signature) {
  try {
    final Object? decoded = jsonDecode(signature);
    if (decoded is List<Object?> && decoded.length >= 8) {
      return 'id=${decoded[0]} seq=${decoded[1]} '
          '${decoded[3]}->${decoded[2]}.${decoded[4]} '
          'ON UPDATE ${decoded[5]} ON DELETE ${decoded[6]} '
          'MATCH ${decoded[7]}';
    }
  } on FormatException {
    // Fall through to raw signature.
  }
  return signature;
}

String _describeColumn(String signature) {
  try {
    final Object? decoded = jsonDecode(signature);
    if (decoded is List<Object?> && decoded.length >= 6) {
      return '${decoded[0]} ${decoded[1]} '
          'notnull=${decoded[2]} default=${decoded[3]} '
          'pk=${decoded[4]} hidden=${decoded[5]}';
    }
  } on FormatException {
    // Fall through to raw signature.
  }
  return signature;
}
