import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../core/constants/app_constants.dart';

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
        onConfigure: (Database db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
      ),
    );
    return AppDatabase._(database);
  }

  Future<void> close() => db.close();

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
      CREATE TABLE IF NOT EXISTS materials (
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
      CREATE TABLE IF NOT EXISTS banks (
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
      CREATE TABLE IF NOT EXISTS questions (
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
      CREATE TABLE IF NOT EXISTS options (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        question_id INTEGER NOT NULL REFERENCES questions(id) ON DELETE CASCADE,
        position INTEGER NOT NULL,
        text TEXT NOT NULL,
        UNIQUE(question_id, position)
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS question_stats (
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
      CREATE TABLE IF NOT EXISTS attempts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        question_id INTEGER NOT NULL REFERENCES questions(id) ON DELETE CASCADE,
        selected_index INTEGER NOT NULL,
        is_correct INTEGER NOT NULL,
        attempted_at INTEGER NOT NULL
      )
    ''');

    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_questions_bank ON questions(bank_id)');
    await db.execute(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_questions_dedupe ON questions(bank_id, dedupe_key) '
      "WHERE dedupe_key <> ''",
    );
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_questions_lecture ON questions(lecture_id)');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_options_question ON options(question_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_attempts_question ON attempts(question_id)',
    );
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_attempts_time ON attempts(attempted_at)');
  }

  /// Multiple study sources (text and PDF) that belong to one subject
  /// (material). Existing single-source material columns are copied here when
  /// the v9 migration runs, and remain for backward-compatible readers.
  static Future<void> _createSubjectSourceTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS sources (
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
      'CREATE INDEX IF NOT EXISTS idx_sources_material ON sources(material_id)',
    );
  }

  /// Study groups are organizational collections of a bank's questions. A
  /// question may belong to several groups, so membership is a many-to-many
  /// join table; progress is never duplicated — it stays on the question.
  static Future<void> _createStudyGroupTables(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS study_groups (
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
      CREATE TABLE IF NOT EXISTS group_questions (
        group_id INTEGER NOT NULL REFERENCES study_groups(id) ON DELETE CASCADE,
        question_id INTEGER NOT NULL REFERENCES questions(id) ON DELETE CASCADE,
        position INTEGER NOT NULL DEFAULT 0,
        PRIMARY KEY (group_id, question_id)
      )
    ''');

    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_study_groups_bank ON study_groups(bank_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_group_questions_question ON group_questions(question_id)',
    );
  }

  /// Subjects (banks) are organized as chapters, and each chapter holds
  /// lectures. A question may belong to one lecture; deleting a lecture keeps
  /// the question and its history (lecture_id becomes NULL).
  static Future<void> _createCurriculumTables(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS chapters (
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
      CREATE TABLE IF NOT EXISTS lectures (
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
      'CREATE INDEX IF NOT EXISTS idx_chapters_bank ON chapters(bank_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_lectures_chapter ON lectures(chapter_id)',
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
      CREATE TABLE IF NOT EXISTS notes (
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
      CREATE TABLE IF NOT EXISTS bookmarks (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        question_id INTEGER NOT NULL UNIQUE REFERENCES questions(id) ON DELETE CASCADE,
        created_at INTEGER NOT NULL
      )
    ''');

    await db
        .execute('CREATE INDEX IF NOT EXISTS idx_notes_bank ON notes(bank_id)');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_bookmarks_question ON bookmarks(question_id)',
    );
  }

  /// Terminology written in both Arabic and English, owned by a subject
  /// (optionally linked to a lecture). Deleting a lecture or subject never
  /// touches learning history.
  static Future<void> _createTermTables(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS terms (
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
    await db
        .execute('CREATE INDEX IF NOT EXISTS idx_terms_bank ON terms(bank_id)');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_terms_lecture ON terms(lecture_id)');
  }

  /// Custom flashcards, review history, and separate exam history (v6).
  static Future<void> _createV6Tables(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS flashcards (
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
      CREATE TABLE IF NOT EXISTS flashcard_reviews (
        flashcard_id INTEGER PRIMARY KEY REFERENCES flashcards(id) ON DELETE CASCADE,
        known_count INTEGER NOT NULL DEFAULT 0,
        unknown_count INTEGER NOT NULL DEFAULT 0,
        consecutive_known INTEGER NOT NULL DEFAULT 0,
        is_mastered INTEGER NOT NULL DEFAULT 0,
        last_reviewed_at INTEGER
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS exams (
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
      CREATE TABLE IF NOT EXISTS exam_questions (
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
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_flashcards_bank ON flashcards(bank_id)');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_flashcard_reviews_flashcard ON flashcard_reviews(flashcard_id)',
    );
    await db
        .execute('CREATE INDEX IF NOT EXISTS idx_exams_bank ON exams(bank_id)');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_exam_questions_exam ON exam_questions(exam_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_questions_type_deleted ON questions(question_type, is_deleted)',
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
      CREATE TABLE IF NOT EXISTS ai_generation_operations (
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
      'CREATE INDEX IF NOT EXISTS idx_ai_ops_material ON ai_generation_operations(material_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_ai_ops_status ON ai_generation_operations(status)',
    );
  }

  static Future<bool> _columnExists(
    DatabaseExecutor db,
    String table,
    String column,
  ) async {
    final List<Map<String, Object?>> rows = await db.rawQuery(
      'PRAGMA table_info($table)',
    );
    for (final Map<String, Object?> row in rows) {
      if (row['name'] == column) return true;
    }
    return false;
  }

  static Future<void> _ensureColumn(
    DatabaseExecutor db,
    String table,
    String column,
    String definition,
  ) async {
    if (await _columnExists(db, table, column)) return;
    await db.execute('ALTER TABLE $table ADD COLUMN $column $definition');
  }

  /// Forward-only migrations. Every schema change appends an
  /// `if (oldVersion < N)` block here and bumps [AppConstants.databaseVersion].
  /// Migrations must be additive or must copy data forward; they may never drop
  /// a student's learning history.
  ///
  /// They are also **idempotent**: v1.0.1 shipped schema v2 and may have lowered
  /// `PRAGMA user_version` to 2 on a database whose tables were already at v9.
  /// Re-running a block must therefore detect existing tables/columns, never
  /// duplicate materials or sources, never reassign a non-null material_id, and
  /// give every bank created under v1.0.1 (NULL material_id) its own material.
  static Future<void> _onUpgrade(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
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
      await _ensureColumn(
        db,
        'questions',
        'lecture_id',
        'INTEGER REFERENCES lectures(id) ON DELETE SET NULL',
      );
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_questions_lecture '
        'ON questions(lecture_id)',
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
      await _ensureColumn(
        db,
        'questions',
        'question_type',
        "TEXT NOT NULL DEFAULT 'mcq'",
      );
      await _ensureColumn(
        db,
        'questions',
        'is_deleted',
        'INTEGER NOT NULL DEFAULT 0',
      );
      await _ensureColumn(
        db,
        'notes',
        'chapter_id',
        'INTEGER REFERENCES chapters(id) ON DELETE SET NULL',
      );
      await _ensureColumn(
        db,
        'notes',
        'question_id',
        'INTEGER REFERENCES questions(id) ON DELETE SET NULL',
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
        CREATE TABLE IF NOT EXISTS materials (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          title TEXT NOT NULL,
          description TEXT NOT NULL DEFAULT '',
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL
        )
      ''');
      await _ensureColumn(
        db,
        'banks',
        'material_id',
        'INTEGER REFERENCES materials(id) ON DELETE CASCADE',
      );
      await _ensureColumn(
        db,
        'banks',
        'question_type',
        "TEXT NOT NULL DEFAULT 'multipleChoice'",
      );
      // Existing rows keep their material_id. Only banks created under v1.0.1
      // (which had no material_id column and wrote NULL) get a new material.
      final List<Map<String, Object?>> banksWithoutMaterial = await db.query(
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
      for (final Map<String, Object?> bank in banksWithoutMaterial) {
        final int materialId = await db.insert('materials', <String, Object?>{
          'title': (bank['title'] as String?) ?? '',
          'description': (bank['description'] as String?) ?? '',
          'created_at': (bank['created_at'] as int?) ?? 0,
          'updated_at': (bank['updated_at'] as int?) ?? 0,
        });
        await db.update(
          'banks',
          <String, Object?>{'material_id': materialId},
          where: 'id = ? AND material_id IS NULL',
          whereArgs: <Object?>[bank['id']],
        );
      }
      await _ensureColumn(
        db,
        'questions',
        'answer_text',
        "TEXT NOT NULL DEFAULT ''",
      );
      await _ensureColumn(
        db,
        'questions',
        'accepted_answers',
        "TEXT NOT NULL DEFAULT '[]'",
      );
      await _ensureColumn(
        db,
        'questions',
        'learning_objective',
        "TEXT NOT NULL DEFAULT ''",
      );
      await _ensureColumn(
        db,
        'questions',
        'source_language',
        "TEXT NOT NULL DEFAULT ''",
      );
      await _ensureColumn(
        db,
        'questions',
        'target_language',
        "TEXT NOT NULL DEFAULT ''",
      );
      await _ensureColumn(
        db,
        'questions',
        'dedupe_key',
        "TEXT NOT NULL DEFAULT ''",
      );
      await db.execute(
        'CREATE UNIQUE INDEX IF NOT EXISTS idx_questions_dedupe '
        "ON questions(bank_id, dedupe_key) WHERE dedupe_key <> ''",
      );
      await _createAiGenerationTables(db, includeV8Columns: false);
    }
    if (oldVersion < 8) {
      // v8 adds workspace source fields on materials, resource_kind on banks
      // and operations (questions vs flashcards), and remote file references
      // for large PDFs uploaded through the direct Gemini Files API. Purely
      // additive; existing rows and history are untouched.
      await _ensureColumn(
        db,
        'materials',
        'source_kind',
        "TEXT NOT NULL DEFAULT ''",
      );
      await _ensureColumn(
        db,
        'materials',
        'source_text',
        "TEXT NOT NULL DEFAULT ''",
      );
      await _ensureColumn(
        db,
        'materials',
        'source_file_name',
        "TEXT NOT NULL DEFAULT ''",
      );
      await _ensureColumn(
        db,
        'materials',
        'source_file_path',
        "TEXT NOT NULL DEFAULT ''",
      );
      await _ensureColumn(
        db,
        'banks',
        'resource_kind',
        "TEXT NOT NULL DEFAULT 'questions'",
      );
      await _ensureColumn(
        db,
        'ai_generation_operations',
        'source_remote_uri',
        "TEXT NOT NULL DEFAULT ''",
      );
      await _ensureColumn(
        db,
        'ai_generation_operations',
        'resource_kind',
        "TEXT NOT NULL DEFAULT 'questions'",
      );
    }
    if (oldVersion < 9) {
      // v9 adds subject icons, per-bank generation targets and a dedicated
      // multi-source table belonging to each subject. Existing legacy source
      // fields are copied forward into source rows; questions and history are
      // untouched. A material that already has source rows is never given a
      // duplicate copy when this block is replayed.
      await _ensureColumn(db, 'materials', 'icon', "TEXT NOT NULL DEFAULT ''");
      await _ensureColumn(
        db,
        'banks',
        'target_count',
        'INTEGER NOT NULL DEFAULT 0',
      );
      await _createSubjectSourceTable(db);
      final List<Map<String, Object?>> legacy = await db.query(
        'materials',
        orderBy: 'id ASC',
      );
      for (final Map<String, Object?> material in legacy) {
        final String kind = (material['source_kind'] as String?) ?? '';
        final String text = (material['source_text'] as String?) ?? '';
        final String fileName = (material['source_file_name'] as String?) ?? '';
        final String filePath = (material['source_file_path'] as String?) ?? '';
        final bool hasText = text.trim().isNotEmpty;
        final bool hasFile =
            fileName.trim().isNotEmpty || filePath.trim().isNotEmpty;
        if (!hasText && !hasFile) continue;
        final List<Map<String, Object?>> existing = await db.query(
          'sources',
          columns: <String>['id'],
          where: 'material_id = ?',
          whereArgs: <Object?>[material['id']],
          limit: 1,
        );
        if (existing.isNotEmpty) continue;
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
