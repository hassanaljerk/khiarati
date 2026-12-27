import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/data/database/app_database.dart';
import 'package:khiarati/data/repositories/bank_repository.dart';
import 'package:khiarati/data/repositories/curriculum_repository.dart';
import 'package:khiarati/data/repositories/learning_repository.dart';
import 'package:khiarati/data/repositories/question_repository.dart';
import 'package:khiarati/data/repositories/study_group_repository.dart';
import 'package:khiarati/data/services/import_service.dart';
import 'package:khiarati/domain/entities/curriculum.dart';
import 'package:khiarati/domain/entities/question.dart';
import 'package:khiarati/domain/entities/question_bank.dart';
import 'package:khiarati/domain/services/import_models.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late Directory dir;
  late AppDatabase database;
  late BankRepository banks;
  late QuestionRepository questions;
  late LearningRepository learning;
  late CurriculumRepository curriculum;
  late ImportService importService;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('khiarati_generated');
    database = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: p.join(dir.path, 'generated.db'),
    );
    banks = BankRepository(database);
    questions = QuestionRepository(database);
    learning = LearningRepository(database);
    curriculum = CurriculumRepository(database, questions, learning);
    importService = ImportService(
      database,
      banks,
      questions,
      StudyGroupRepository(database, learning),
      curriculum: curriculum,
    );
  });

  tearDown(() async {
    await database.close();
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  test('saving a generated lecture is atomic and keeps existing history',
      () async {
    final int bankId = await banks.create(const QuestionBank(title: 'Biology'));
    final int existingId = await questions.insert(
      Question(
        bankId: bankId,
        externalId: 'existing',
        text: 'Existing question',
        options: const <QuestionOption>[
          QuestionOption(position: 0, text: 'A'),
          QuestionOption(position: 1, text: 'B'),
        ],
        correctAnswerIndex: 0,
      ),
    );
    for (int i = 0; i < 2; i++) {
      await learning.recordAnswer(
        questionId: existingId,
        selectedIndex: 0,
        correct: true,
        now: DateTime(2026, 1, 1, 10, i),
        masteryThreshold: 2,
      );
    }

    final List<ParsedQuestion> generated = <ParsedQuestion>[
      const ParsedQuestion(
        externalId: '1',
        text: 'Generated one?',
        options: <String>['A', 'B', 'C', 'D'],
        correctAnswerIndex: 2,
        explanation: 'Because C.',
        sourceIndex: 1,
      ),
      const ParsedQuestion(
        externalId: '2',
        text: 'Generated two?',
        options: <String>['Yes', 'No'],
        correctAnswerIndex: 0,
        explanation: 'Because yes.',
        sourceIndex: 2,
      ),
    ];

    final int lectureId = await importService.saveGeneratedLecture(
      bankId: bankId,
      chapterId: null,
      defaultChapterTitle: 'General',
      lectureTitle: 'Cell biology',
      questions: generated,
    );

    final Lecture? lecture = await curriculum.lectureById(lectureId);
    expect(lecture, isNotNull);
    expect(lecture!.title, 'Cell biology');
    final SubjectCurriculum tree = await curriculum.curriculumForBank(bankId);
    expect(tree.chapterCount, 1);
    expect(tree.chapters.single.chapter.title, 'General');
    expect(tree.lectureCount, 1);
    final LectureSummary summary = tree.chapters.single.lectures.single;
    expect(summary.questionCount, 2);
    expect(summary.questionIds.length, 2);

    final List<Question> all = await questions.getByBank(bankId);
    expect(all.length, 3);
    final Question existing =
        all.firstWhere((Question q) => q.id == existingId);
    expect(existing.lectureId, isNull);
    expect((await learning.statsForQuestion(existingId))!.isMastered, isTrue);
    final List<Question> generatedStored =
        all.where((Question q) => q.lectureId == lectureId).toList();
    expect(generatedStored.length, 2);
    expect(generatedStored.first.correctAnswerText, 'C');
    expect(generatedStored.first.explanation, 'Because C.');
    expect(
      generatedStored.map((Question q) => q.externalId).toSet().length,
      2,
    );
  });

  test('saving with an existing chapter attaches the new lecture to it',
      () async {
    final int bankId = await banks.create(const QuestionBank(title: 'Math'));
    final int chapterId = await curriculum.createChapter(bankId, 'Algebra');
    final int lectureId = await importService.saveGeneratedLecture(
      bankId: bankId,
      chapterId: chapterId,
      defaultChapterTitle: 'General',
      lectureTitle: 'Equations',
      questions: const <ParsedQuestion>[
        ParsedQuestion(
          externalId: '1',
          text: 'Solve x?',
          options: <String>['1', '2'],
          correctAnswerIndex: 1,
          explanation: 'x is two.',
          sourceIndex: 1,
        ),
      ],
    );
    final Lecture? lecture = await curriculum.lectureById(lectureId);
    expect(lecture!.chapterId, chapterId);
    final SubjectCurriculum tree = await curriculum.curriculumForBank(bankId);
    expect(tree.chapterCount, 1);
    expect(tree.chapters.single.lectures.single.lecture.title, 'Equations');
  });

  test('empty generated lecture is rejected', () async {
    final int bankId = await banks.create(const QuestionBank(title: 'Empty'));
    expect(
      () => importService.saveGeneratedLecture(
        bankId: bankId,
        chapterId: null,
        defaultChapterTitle: 'General',
        lectureTitle: 'Nothing',
        questions: const <ParsedQuestion>[],
      ),
      throwsArgumentError,
    );
  });

  test('malformed generated questions are rejected before any writes',
      () async {
    final int bankId = await banks.create(const QuestionBank(title: 'Safe'));
    await expectLater(
      importService.saveGeneratedLecture(
        bankId: bankId,
        chapterId: null,
        defaultChapterTitle: 'General',
        lectureTitle: 'Broken',
        questions: const <ParsedQuestion>[
          ParsedQuestion(
            externalId: '1',
            text: 'Question?',
            options: <String>['A', 'A'],
            correctAnswerIndex: 0,
            explanation: 'Because.',
            sourceIndex: 1,
          ),
        ],
      ),
      throwsArgumentError,
    );
    expect(await questions.getByBank(bankId), isEmpty);
    final SubjectCurriculum tree = await curriculum.curriculumForBank(bankId);
    expect(tree.chapterCount, 0);
    expect(tree.lectureCount, 0);

    await expectLater(
      importService.saveGeneratedLecture(
        bankId: 999999,
        chapterId: null,
        defaultChapterTitle: 'General',
        lectureTitle: 'Broken',
        questions: const <ParsedQuestion>[
          ParsedQuestion(
            externalId: '1',
            text: 'Question?',
            options: <String>['A', 'B'],
            correctAnswerIndex: 0,
            explanation: 'Because.',
            sourceIndex: 1,
          ),
        ],
      ),
      throwsArgumentError,
    );
  });
}
