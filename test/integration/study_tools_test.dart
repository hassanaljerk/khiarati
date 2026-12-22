import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/core/constants/app_constants.dart';
import 'package:khiarati/data/database/app_database.dart';
import 'package:khiarati/data/repositories/bank_repository.dart';
import 'package:khiarati/data/repositories/question_repository.dart';
import 'package:khiarati/data/repositories/study_tools_repository.dart';
import 'package:khiarati/domain/entities/note.dart';
import 'package:khiarati/domain/entities/question.dart';
import 'package:khiarati/domain/entities/question_bank.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late Directory dir;
  late AppDatabase database;
  late BankRepository banks;
  late QuestionRepository questions;
  late StudyToolsRepository tools;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('khiarati_tools');
    database = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: p.join(dir.path, 'tools.db'),
    );
    banks = BankRepository(database);
    questions = QuestionRepository(database);
    tools = StudyToolsRepository(database);
  });

  tearDown(() async {
    await database.close();
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  test('notes can be created, edited and deleted per subject', () async {
    final int bankId = await banks.create(const QuestionBank(title: 'Chem'));
    final int otherBank = await banks.create(const QuestionBank(title: 'Bio'));

    final int id = await tools.createNote(
      Note(bankId: bankId, title: 'Isotopes', body: 'Same atomic number'),
    );
    await tools.createNote(
      Note(bankId: otherBank, title: 'Other', body: 'x'),
    );
    await tools.updateNote(id, title: 'Isotopes!', body: 'Updated body');

    final List<Note> notes = await tools.notesForBank(bankId);
    expect(notes.length, 1);
    expect(notes.single.title, 'Isotopes!');
    expect(notes.single.body, 'Updated body');

    await tools.deleteNote(id);
    expect(await tools.notesForBank(bankId), isEmpty);
    expect((await tools.notesForBank(otherBank)).length, 1);
  });

  test('bookmarks toggle and cascade only with their question', () async {
    final int bankId = await banks.create(const QuestionBank(title: 'Chem'));
    final int q1 = await questions.insert(
      Question(
        bankId: bankId,
        externalId: 'q1',
        text: 'One',
        options: const <QuestionOption>[
          QuestionOption(position: 0, text: 'A'),
          QuestionOption(position: 1, text: 'B'),
        ],
        correctAnswerIndex: 0,
      ),
    );
    final int q2 = await questions.insert(
      Question(
        bankId: bankId,
        externalId: 'q2',
        text: 'Two',
        options: const <QuestionOption>[
          QuestionOption(position: 0, text: 'A'),
          QuestionOption(position: 1, text: 'B'),
        ],
        correctAnswerIndex: 0,
      ),
    );

    expect(await tools.toggleBookmark(q1), isTrue);
    expect(await tools.toggleBookmark(q2), isTrue);
    expect(await tools.bookmarkedIdsForBank(bankId), <int>{q1, q2});
    expect(await tools.allBookmarkedIds(), <int>{q1, q2});

    expect(await tools.toggleBookmark(q1), isFalse);
    expect(await tools.bookmarkedIdsForBank(bankId), <int>{q2});

    // Deleting the subject cascades bookmarks without touching other data.
    await banks.delete(bankId);
    expect(await tools.allBookmarkedIds(), isEmpty);
  });

  test('database version is current and bookmarks survive restart', () async {
    expect(AppConstants.databaseVersion, 7);
    final int bankId = await banks.create(const QuestionBank(title: 'Chem'));
    final int q1 = await questions.insert(
      Question(
        bankId: bankId,
        externalId: 'q1',
        text: 'One',
        options: const <QuestionOption>[
          QuestionOption(position: 0, text: 'A'),
          QuestionOption(position: 1, text: 'B'),
        ],
        correctAnswerIndex: 0,
      ),
    );
    await tools.toggleBookmark(q1);
    await database.close();
    database = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: p.join(dir.path, 'tools.db'),
    );
    expect(
      await StudyToolsRepository(database).bookmarkedIdsForBank(bankId),
      <int>{q1},
    );
  });
}
