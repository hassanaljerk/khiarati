import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/core/constants/app_constants.dart';
import 'package:khiarati/data/database/app_database.dart';
import 'package:khiarati/data/repositories/bank_repository.dart';
import 'package:khiarati/data/repositories/curriculum_repository.dart';
import 'package:khiarati/data/repositories/exam_repository.dart';
import 'package:khiarati/data/repositories/flashcard_repository.dart';
import 'package:khiarati/data/repositories/learning_repository.dart';
import 'package:khiarati/data/repositories/question_repository.dart';
import 'package:khiarati/data/repositories/settings_repository.dart';
import 'package:khiarati/data/repositories/study_group_repository.dart';
import 'package:khiarati/data/repositories/study_tools_repository.dart';
import 'package:khiarati/data/repositories/term_repository.dart';
import 'package:khiarati/data/services/backup_service.dart';
import 'package:khiarati/domain/entities/exam_record.dart';
import 'package:khiarati/domain/entities/flashcard.dart';
import 'package:khiarati/domain/entities/material.dart';
import 'package:khiarati/domain/entities/note.dart';
import 'package:khiarati/domain/entities/question.dart';
import 'package:khiarati/domain/entities/question_bank.dart';
import 'package:khiarati/domain/entities/question_stats.dart';
import 'package:khiarati/domain/entities/study_group.dart';
import 'package:khiarati/domain/entities/term.dart';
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

  test('malformed backup metadata and preferences are rejected safely',
      () async {
    await seed();
    final String raw = await backup.export();
    final Map<String, Object?> root =
        (jsonDecode(raw) as Map).cast<String, Object?>();
    Map<String, Object?> clone() =>
        (jsonDecode(jsonEncode(root)) as Map).cast<String, Object?>();

    Future<void> expectInvalid(
      Map<String, Object?> document,
      String code,
    ) async {
      await expectLater(
        backup.restore(jsonEncode(document)),
        throwsA(
          isA<BackupException>().having(
            (BackupException error) => error.code,
            'code',
            code,
          ),
        ),
      );
    }

    await expectInvalid(
      clone()..['schemaVersion'] = '2',
      'version',
    );
    await expectInvalid(
      clone()..['schemaVersion'] = 99,
      'version',
    );
    await expectInvalid(
      clone()..['appVersion'] = 42,
      'format',
    );
    await expectInvalid(
      clone()..['preferences'] = 'not-an-object',
      'preferences',
    );

    for (final MapEntry<String, Object> entry in <String, Object>{
      'language': 42,
      'theme': false,
      'masteryThreshold': '3',
      'defaultStudyMode': 7,
      'randomOrder': 'yes',
    }.entries) {
      final Map<String, Object?> document = clone();
      final Map<String, Object?> prefs =
          (document['preferences']! as Map).cast<String, Object?>();
      prefs[entry.key] = entry.value;
      await expectInvalid(document, 'preferences');
    }
    expect((await banks.getAll()).single.title, 'Biology');
  });

  test('merge recomputes mastery with restored/current threshold', () async {
    await seed();
    final int bankId = (await banks.getAll()).single.id!;
    final int q1 = (await questions.getByBank(bankId)).single.id!;
    await learning.recordAnswer(
      questionId: q1,
      selectedIndex: 0,
      correct: true,
      now: DateTime(2026, 1, 2),
      masteryThreshold: 2,
    );
    final int q2 = await questions.insert(
      Question(
        bankId: bankId,
        externalId: 'q2',
        text: 'Second question?',
        options: const <QuestionOption>[
          QuestionOption(position: 0, text: 'Yes'),
          QuestionOption(position: 1, text: 'No'),
        ],
        correctAnswerIndex: 0,
        explanation: 'Because yes.',
      ),
    );
    for (int day = 3; day <= 4; day++) {
      await learning.recordAnswer(
        questionId: q2,
        selectedIndex: 0,
        correct: true,
        now: DateTime(2026, 1, day),
        masteryThreshold: 2,
      );
    }
    final String raw = await backup.export();
    final Map<String, Object?> document =
        (jsonDecode(raw) as Map).cast<String, Object?>();
    document.remove('preferences');
    final Map<String, Object?> tables =
        (document['tables']! as Map).cast<String, Object?>();
    tables['question_stats'] = <Object?>[];

    await backup.wipe();
    final int localBankId = await banks.create(
      const QuestionBank(title: 'Biology'),
    );
    final int localQ1 = await questions.insert(
      Question(
        bankId: localBankId,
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
      questionId: localQ1,
      selectedIndex: 0,
      correct: true,
      now: DateTime(2025, 12, 31),
      masteryThreshold: 2,
    );

    SharedPreferences.setMockInitialValues(<String, Object>{
      AppConstants.prefMasteryThreshold: 4,
    });
    await backup.restore(jsonEncode(document));

    final QuestionStats? q1Stats = await learning.statsForQuestion(localQ1);
    expect(q1Stats!.totalAttempts, 3);
    expect(q1Stats.consecutiveCorrect, 3);
    expect(q1Stats.isMastered, isFalse);

    final Question q2Stored = (await questions.getByBank(localBankId))
        .firstWhere((Question question) => question.externalId == 'q2');
    final QuestionStats? q2Stats =
        await learning.statsForQuestion(q2Stored.id!);
    expect(q2Stats!.totalAttempts, 2);
    expect(q2Stats.consecutiveCorrect, 2);
    expect(q2Stats.isMastered, isFalse);
  });

  test('restores all modern tables with ID remapping and repeat safety',
      () async {
    final CurriculumRepository curriculum =
        CurriculumRepository(database, questions, learning);
    final TermRepository terms = TermRepository(database);
    final StudyGroupRepository groups =
        StudyGroupRepository(database, learning);

    Future<void> seedGraph(String prefix) async {
      final int materialId = await banks.createMaterial(
        StudyMaterial(title: '$prefix Material'),
      );
      await banks.addSource(
        SubjectSource(
          materialId: materialId,
          title: '$prefix Source',
          text: '$prefix source text',
        ),
      );
      final int bankId = await banks.create(
        QuestionBank(title: '$prefix Bank', materialId: materialId),
      );
      final int chapterId =
          await curriculum.createChapter(bankId, '$prefix Chapter');
      final int lectureId =
          await curriculum.createLecture(chapterId, '$prefix Lecture');
      final int questionId = await questions.insert(
        Question(
          bankId: bankId,
          externalId: '$prefix-q',
          text: '$prefix Question?',
          options: const <QuestionOption>[
            QuestionOption(position: 0, text: 'A'),
            QuestionOption(position: 1, text: 'B'),
          ],
          correctAnswerIndex: 0,
          explanation: '$prefix Because.',
          lectureId: lectureId,
        ),
      );
      await learning.recordAnswer(
        questionId: questionId,
        selectedIndex: 0,
        correct: true,
        now: DateTime(2026, 1, 1),
        masteryThreshold: 2,
      );
      await terms.createTerm(
        Term(
          bankId: bankId,
          lectureId: lectureId,
          termAr: '$prefix AR',
          termEn: '$prefix EN',
        ),
      );
      await tools.createNote(
        Note(
          bankId: bankId,
          chapterId: chapterId,
          lectureId: lectureId,
          questionId: questionId,
          title: '$prefix Note',
          body: '$prefix Body',
        ),
      );
      await tools.toggleBookmark(questionId);
      final int cardId = await flashcards.createCard(
        Flashcard(
          bankId: bankId,
          lectureId: lectureId,
          front: '$prefix Front',
          back: '$prefix Back',
          explanation: '$prefix Why',
        ),
      );
      await flashcards.recordReview(
        cardId,
        known: true,
        now: DateTime(2026, 1, 2),
      );
      final int groupId = await groups.create(
        StudyGroup(bankId: bankId, name: '$prefix Group'),
      );
      await groups.addQuestions(groupId, <int>[questionId]);
      await exams.saveExam(
        exam: ExamRecord(
          bankId: bankId,
          bankTitle: '$prefix Bank',
          subjectScope: 'subject',
          totalQuestions: 1,
          correctCount: 1,
          answeredCount: 1,
          durationSeconds: 60,
          startedAt: DateTime(2026, 1, 1),
          finishedAt: DateTime(2026, 1, 1, 0, 1),
        ),
        questions: <ExamQuestionRecord>[
          ExamQuestionRecord(
            questionId: questionId,
            questionText: '$prefix Question?',
            topic: '',
            selectedIndex: 0,
            correctIndex: 0,
            isCorrect: true,
            position: 0,
          ),
        ],
      );
    }

    await seedGraph('Full');
    final String raw = await backup.export();
    await backup.wipe();
    await database.db.delete('sqlite_sequence');
    await seedGraph('Local');
    await backup.restore(raw);

    final List<Map<String, Object?>> materialRows =
        await database.db.query('materials');
    final List<Map<String, Object?>> bankRows =
        await database.db.query('banks');
    final List<Map<String, Object?>> chapterRows =
        await database.db.query('chapters');
    final List<Map<String, Object?>> lectureRows =
        await database.db.query('lectures');
    final List<Map<String, Object?>> questionRows =
        await database.db.query('questions');
    final List<Map<String, Object?>> termRows =
        await database.db.query('terms');
    final List<Map<String, Object?>> noteRows =
        await database.db.query('notes');
    final List<Map<String, Object?>> bookmarkRows =
        await database.db.query('bookmarks');
    final List<Map<String, Object?>> cardRows =
        await database.db.query('flashcards');
    final List<Map<String, Object?>> reviewRows =
        await database.db.query('flashcard_reviews');
    final List<Map<String, Object?>> groupRows =
        await database.db.query('study_groups');
    final List<Map<String, Object?>> membershipRows =
        await database.db.query('group_questions');
    final List<Map<String, Object?>> examRows =
        await database.db.query('exams');
    final List<Map<String, Object?>> examQuestionRows =
        await database.db.query('exam_questions');

    final Map<String, Object?> fullMaterial = materialRows.firstWhere(
        (Map<String, Object?> row) => row['title'] == 'Full Material');
    final Map<String, Object?> localMaterial = materialRows.firstWhere(
        (Map<String, Object?> row) => row['title'] == 'Local Material');
    expect(localMaterial['id'], 1);
    expect(fullMaterial['id'], isNot(1));
    final Map<String, Object?> fullBank = bankRows
        .firstWhere((Map<String, Object?> row) => row['title'] == 'Full Bank');
    final Map<String, Object?> localBank = bankRows
        .firstWhere((Map<String, Object?> row) => row['title'] == 'Local Bank');
    expect(localBank['id'], 1);
    expect(fullBank['id'], isNot(1));
    expect(localBank['material_id'], 1);
    expect(fullBank['material_id'], fullMaterial['id']);
    final Map<String, Object?> fullChapter = chapterRows.firstWhere(
        (Map<String, Object?> row) => row['title'] == 'Full Chapter');
    final Map<String, Object?> fullLecture = lectureRows.firstWhere(
        (Map<String, Object?> row) => row['title'] == 'Full Lecture');
    final Map<String, Object?> fullQuestion = questionRows.firstWhere(
        (Map<String, Object?> row) => row['external_id'] == 'Full-q');
    expect(fullChapter['id'], isNot(1));
    expect(fullChapter['bank_id'], fullBank['id']);
    expect(fullLecture['id'], isNot(1));
    expect(fullLecture['chapter_id'], fullChapter['id']);
    expect(fullQuestion['id'], isNot(1));
    expect(fullQuestion['bank_id'], fullBank['id']);
    expect(fullQuestion['lecture_id'], fullLecture['id']);
    final Map<String, Object?> fullTerm = termRows
        .firstWhere((Map<String, Object?> row) => row['term_en'] == 'Full EN');
    expect(fullTerm['bank_id'], fullBank['id']);
    expect(fullTerm['lecture_id'], fullLecture['id']);
    final Map<String, Object?> fullNote = noteRows
        .firstWhere((Map<String, Object?> row) => row['title'] == 'Full Note');
    expect(fullNote['bank_id'], fullBank['id']);
    expect(fullNote['chapter_id'], fullChapter['id']);
    expect(fullNote['lecture_id'], fullLecture['id']);
    expect(fullNote['question_id'], fullQuestion['id']);
    expect(bookmarkRows, hasLength(2));
    expect(
      bookmarkRows
          .map((Map<String, Object?> row) => row['question_id'])
          .toSet(),
      <Object?>{1, fullQuestion['id']},
    );
    final Map<String, Object?> fullCard = cardRows
        .firstWhere((Map<String, Object?> row) => row['front'] == 'Full Front');
    expect(fullCard['bank_id'], fullBank['id']);
    expect(fullCard['lecture_id'], fullLecture['id']);
    expect(reviewRows, hasLength(2));
    expect(
      reviewRows.map((Map<String, Object?> row) => row['flashcard_id']).toSet(),
      <Object?>{1, fullCard['id']},
    );
    final Map<String, Object?> fullGroup = groupRows
        .firstWhere((Map<String, Object?> row) => row['name'] == 'Full Group');
    expect(fullGroup['bank_id'], fullBank['id']);
    expect(membershipRows, hasLength(2));
    expect(
      membershipRows
          .map((Map<String, Object?> row) => row['question_id'])
          .toSet(),
      <Object?>{1, fullQuestion['id']},
    );
    final Map<String, Object?> fullExam = examRows.firstWhere(
        (Map<String, Object?> row) => row['bank_title'] == 'Full Bank');
    expect(fullExam['bank_id'], fullBank['id']);
    expect(examQuestionRows, hasLength(2));
    expect(
      examQuestionRows
          .map((Map<String, Object?> row) => row['question_id'])
          .toSet(),
      <Object?>{1, fullQuestion['id']},
    );

    const List<String> tables = <String>[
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
    Future<Map<String, int>> counts() async {
      final Map<String, int> result = <String, int>{};
      for (final String table in tables) {
        final List<Map<String, Object?>> rows =
            await database.db.rawQuery('SELECT COUNT(*) AS c FROM $table');
        result[table] = rows.first['c'] as int;
      }
      return result;
    }

    final Map<String, int> beforeRepeat = await counts();
    await backup.restore(raw);
    expect(await counts(), equals(beforeRepeat));
  });
}
