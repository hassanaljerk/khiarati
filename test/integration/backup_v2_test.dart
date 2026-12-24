import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/core/constants/app_constants.dart';
import 'package:khiarati/data/database/app_database.dart';
import 'package:khiarati/data/repositories/bank_repository.dart';
import 'package:khiarati/data/repositories/exam_repository.dart';
import 'package:khiarati/data/repositories/flashcard_repository.dart';
import 'package:khiarati/data/repositories/learning_repository.dart';
import 'package:khiarati/data/repositories/question_repository.dart';
import 'package:khiarati/data/repositories/settings_repository.dart';
import 'package:khiarati/data/repositories/study_tools_repository.dart';
import 'package:khiarati/data/services/backup_service.dart';
import 'package:khiarati/domain/entities/exam_record.dart';
import 'package:khiarati/domain/entities/flashcard.dart';
import 'package:khiarati/domain/entities/note.dart';
import 'package:khiarati/domain/entities/question.dart';
import 'package:khiarati/domain/entities/question_bank.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  late Directory dir;
  late AppDatabase database;
  late BankRepository banks;
  late QuestionRepository questions;
  late LearningRepository learning;
  late StudyToolsRepository tools;
  late FlashcardRepository flashcards;
  late ExamRepository exams;
  late BackupService backup;
  const SettingsRepository settingsRepo = SettingsRepository();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      AppConstants.prefLanguage: 'english',
      AppConstants.prefTheme: 'dark',
      AppConstants.prefMasteryThreshold: 3,
      AppConstants.prefDefaultMode: 'allQuestions',
      AppConstants.prefRandomOrder: true,
    });
    dir = await Directory.systemTemp.createTemp('khiarati_backup');
    database = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: p.join(dir.path, 'backup.db'),
    );
    banks = BankRepository(database);
    questions = QuestionRepository(database);
    learning = LearningRepository(database);
    tools = StudyToolsRepository(database);
    flashcards = FlashcardRepository(database);
    exams = ExamRepository(database);
    backup = BackupService(database, settings: settingsRepo);
  });

  tearDown(() async {
    await database.close();
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  Future<int> seed() async {
    final int bankId = await banks.create(const QuestionBank(title: 'Biology'));
    final int q1 = await questions.insert(
      Question(
        bankId: bankId,
        externalId: 'q1',
        text: 'Cell unit?',
        options: const <QuestionOption>[
          QuestionOption(position: 0, text: 'Cell'),
          QuestionOption(position: 1, text: 'Atom'),
        ],
        correctAnswerIndex: 0,
        explanation: 'Cells are the unit of life.',
      ),
    );
    await learning.recordAnswer(
      questionId: q1,
      selectedIndex: 0,
      correct: true,
      now: DateTime(2026, 1, 1),
      masteryThreshold: 2,
    );
    await tools.createNote(
      Note(bankId: bankId, title: 'Note', body: 'Body', questionId: q1),
    );
    await tools.toggleBookmark(q1);
    await flashcards.createCard(
      Flashcard(bankId: bankId, front: 'F', back: 'B'),
    );
    await exams.saveExam(
      exam: ExamRecord(
        bankId: bankId,
        bankTitle: 'Biology',
        subjectScope: 'subject',
        totalQuestions: 1,
        correctCount: 1,
        answeredCount: 1,
        durationSeconds: 60,
        startedAt: DateTime(2026, 1, 1),
        finishedAt: DateTime(2026, 1, 1, 0, 1),
      ),
      questions: const <ExamQuestionRecord>[
        ExamQuestionRecord(
          questionId: 1,
          questionText: 'Cell unit?',
          topic: '',
          selectedIndex: 0,
          correctIndex: 0,
          isCorrect: true,
          position: 0,
        ),
      ],
    );
    return bankId;
  }

  test('export is schema-versioned, complete and excludes credentials',
      () async {
    await seed();
    final String raw = await backup.export();
    final Map<String, Object?> root =
        (jsonDecode(raw) as Map).cast<String, Object?>();
    expect(root['format'], AppConstants.backupFormatId);
    expect(root['schemaVersion'], AppConstants.backupSchemaVersion);
    expect(root['version'], AppConstants.databaseVersion);
    expect(root['appVersion'], AppConstants.appVersion);
    final Map<String, Object?> prefs =
        (root['preferences'] as Map).cast<String, Object?>();
    expect(prefs['language'], 'english');
    expect(prefs['theme'], 'dark');
    expect(prefs['masteryThreshold'], 3);
    expect(prefs.containsKey('onboarding'), isFalse);
    expect(raw.toLowerCase(), isNot(contains('api_key')));
    expect(raw.toLowerCase(), isNot(contains('gemini')));
    final Map<String, Object?> tables =
        (root['tables'] as Map).cast<String, Object?>();
    for (final String name in <String>[
      'materials',
      'banks',
      'chapters',
      'lectures',
      'questions',
      'options',
      'question_stats',
      'attempts',
      'notes',
      'bookmarks',
      'terms',
      'flashcards',
      'flashcard_reviews',
      'exams',
      'exam_questions',
    ]) {
      expect(tables.containsKey(name), isTrue, reason: name);
    }

    final BackupPreview preview = await backup.preview(raw);
    expect(preview.schemaVersion, 2);
    expect(preview.totalNew, 0);
    expect(preview.totalExisting, greaterThan(0));
    expect(preview.totalConflicts, 0);
    expect(preview.preferencesChanged, isFalse);
  });

  test('restore is merge-oriented, preserves data and applies preferences',
      () async {
    final int bankId = await seed();
    final String raw = await backup.export();
    final Map<String, Object?> modified =
        jsonDecode(raw) as Map<String, Object?>;
    final Map<String, Object?> prefs =
        (modified['preferences'] as Map).cast<String, Object?>();
    prefs['language'] = 'arabic';
    prefs['masteryThreshold'] = 4;
    final String edited = jsonEncode(modified);

    await backup.wipe();
    final BackupPreview preview = await backup.preview(edited);
    expect(preview.totalNew, greaterThan(0));
    expect(preview.preferencesChanged, isTrue);
    final BackupRestoreReport report = await backup.restore(edited);
    expect(report.added, preview.totalNew);
    expect(report.existing, 0);
    expect(report.conflicts, 0);
    expect(report.settings, isNotNull);

    final List<Question> restored = await questions.getByBank(bankId);
    expect(restored.single.externalId, 'q1');
    final stats = await learning.statsForQuestion(restored.single.id!);
    expect(stats!.totalAttempts, 1);
    expect((await tools.allNotes()).single.note.questionId, restored.single.id);
    expect(await tools.allBookmarkedIds(), <int>{restored.single.id!});
    expect((await flashcards.allCards()).single.flashcard.front, 'F');
    expect((await exams.recentExams()).single.correctCount, 1);

    final loaded = await settingsRepo.load();
    expect(loaded.language.name, 'arabic');
    expect(loaded.masteryThreshold, 4);

    // A conflicting existing row is preserved and the incoming row is
    // inserted under a fresh id instead of overwriting local data.
    final Map<String, Object?> conflictDoc =
        jsonDecode(raw) as Map<String, Object?>;
    final List<Object?> bankRows =
        ((conflictDoc['tables'] as Map)['banks'] as List<Object?>);
    final Map<String, Object?> bankRow =
        (bankRows.first as Map).cast<String, Object?>();
    bankRow['title'] = 'Conflicting title';
    final BackupRestoreReport conflictReport =
        await backup.restore(jsonEncode(conflictDoc));
    expect(conflictReport.conflicts, 0);
    expect((await banks.getById(bankId))!.title, 'Biology');
    expect(
      (await banks.getAll()).map((QuestionBank b) => b.title).toSet(),
      <String>{'Biology', 'Conflicting title'},
    );
  });

  test('failed restore rolls back completely and keeps existing data',
      () async {
    await seed();
    final Map<String, Object?> doc = <String, Object?>{
      'format': AppConstants.backupFormatId,
      'schemaVersion': 2,
      'tables': <String, Object?>{
        'banks': <Object?>[
          <String, Object?>{
            'id': 500,
            'title': 'Should roll back',
            'description': '',
            'language': 'en',
            'created_at': 0,
            'updated_at': 0,
          },
        ],
        'questions': <Object?>[
          <String, Object?>{
            'id': 900,
            'bank_id': 999,
            'external_id': 'bad',
            'text': 'Orphan',
            'correct_index': 0,
            'explanation': '',
            'topic': '',
            'difficulty': 'unspecified',
            'created_at': 0,
            'updated_at': 0,
            'question_type': 'mcq',
            'is_deleted': 0,
          },
        ],
      },
    };
    await expectLater(
      backup.restore(jsonEncode(doc)),
      throwsA(isA<BackupException>()),
    );
    expect(await banks.getById(500), isNull);
    expect((await banks.getAll()).length, 1);
  });

  test('legacy backups without schemaVersion remain restorable', () async {
    await seed();
    final String raw = await backup.export();
    final Map<String, Object?> legacy = jsonDecode(raw) as Map<String, Object?>;
    legacy.remove('schemaVersion');
    legacy.remove('preferences');
    legacy.remove('appVersion');
    await backup.wipe();
    final BackupPreview preview = await backup.preview(jsonEncode(legacy));
    expect(preview.schemaVersion, 1);
    expect(preview.totalNew, greaterThan(0));
    final BackupRestoreReport report = await backup.restore(jsonEncode(legacy));
    expect(report.added, greaterThan(0));
    expect((await banks.getAll()).single.title, 'Biology');
  });
}
