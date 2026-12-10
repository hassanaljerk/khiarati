import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../core/constants/app_constants.dart';

/// Owns the SQLite connection and its schema.
///
/// The database is the local store of record: question banks, questions,
/// options, learning history and attempts all live here and survive app
/// restarts and upgrades. Learning history is protected by foreign keys that
/// cascade only from a bank or question the user explicitly deleted.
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
    final String databasePath =
        path ??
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
    final Batch batch = db.batch();

    batch.execute('''
      CREATE TABLE banks (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        language TEXT NOT NULL DEFAULT 'en',
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');

    batch.execute('''
      CREATE TABLE questions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        bank_id INTEGER NOT NULL REFERENCES banks(id) ON DELETE CASCADE,
        external_id TEXT NOT NULL,
        text TEXT NOT NULL,
        correct_index INTEGER NOT NULL DEFAULT 0,
        explanation TEXT NOT NULL DEFAULT '',
        topic TEXT NOT NULL DEFAULT '',
        difficulty TEXT NOT NULL DEFAULT 'unspecified',
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        UNIQUE(bank_id, external_id)
      )
    ''');

    batch.execute('''
      CREATE TABLE options (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        question_id INTEGER NOT NULL REFERENCES questions(id) ON DELETE CASCADE,
        position INTEGER NOT NULL,
        text TEXT NOT NULL,
        UNIQUE(question_id, position)
      )
    ''');

    batch.execute('''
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

    batch.execute('''
      CREATE TABLE attempts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        question_id INTEGER NOT NULL REFERENCES questions(id) ON DELETE CASCADE,
        selected_index INTEGER NOT NULL,
        is_correct INTEGER NOT NULL,
        attempted_at INTEGER NOT NULL
      )
    ''');

    batch.execute('CREATE INDEX idx_questions_bank ON questions(bank_id)');
    batch.execute('CREATE INDEX idx_options_question ON options(question_id)');
    batch.execute(
      'CREATE INDEX idx_attempts_question ON attempts(question_id)',
    );
    batch.execute('CREATE INDEX idx_attempts_time ON attempts(attempted_at)');

    await batch.commit(noResult: true);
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
    // Version 1 is the initial schema; there is nothing to upgrade yet.
    // Example for a future release:
    // if (oldVersion < 2) {
    //   await db.execute('ALTER TABLE banks ADD COLUMN color INTEGER');
    // }
  }
}
