import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/data/database/app_database.dart';
import 'package:khiarati/data/repositories/bank_repository.dart';
import 'package:khiarati/data/repositories/curriculum_repository.dart';
import 'package:khiarati/data/repositories/learning_repository.dart';
import 'package:khiarati/data/repositories/question_repository.dart';
import 'package:khiarati/data/repositories/term_repository.dart';
import 'package:khiarati/domain/entities/question_bank.dart';
import 'package:khiarati/domain/entities/term.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late Directory dir;
  late AppDatabase database;
  late BankRepository banks;
  late TermRepository terms;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('khiarati_terms');
    database = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: p.join(dir.path, 'terms.db'),
    );
    banks = BankRepository(database);
    terms = TermRepository(database);
  });

  tearDown(() async {
    await database.close();
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  test('terms CRUD, counts and cascade with the subject', () async {
    final int bankId = await banks.create(const QuestionBank(title: 'Chem'));
    final int other = await banks.create(const QuestionBank(title: 'Bio'));
    final int id = await terms.createTerm(
      Term(bankId: bankId, termAr: 'مركب', termEn: 'compound', note: 'rule'),
    );
    await terms.createTerm(
      Term(bankId: bankId, termAr: 'نظير', termEn: 'isotope'),
    );
    await terms.createTerm(
      Term(bankId: other, termAr: 'خلية', termEn: 'cell'),
    );

    expect((await terms.termsForBank(bankId)).length, 2);
    final ({int total, Map<int, int> byLecture}) counts =
        await terms.termCountsForBank(bankId);
    expect(counts.total, 2);
    expect(counts.byLecture, isEmpty);

    await terms.updateTerm(id,
        termAr: 'مُرَكَّب', termEn: 'compound', note: '');
    final Term updated =
        (await terms.termsForBank(bankId)).firstWhere((Term t) => t.id == id);
    expect(updated.termAr, 'مُرَكَّب');
    expect(updated.note, isEmpty);

    await terms.deleteTerm(id);
    expect((await terms.termsForBank(bankId)).length, 1);
    expect((await terms.termsForBank(other)).length, 1);

    await banks.delete(bankId);
    expect(await terms.termsForBank(bankId), isEmpty);
  });

  test('curriculum reports terminology counts', () async {
    final int bankId = await banks.create(const QuestionBank(title: 'Chem'));
    final QuestionRepository questions = QuestionRepository(database);
    final LearningRepository learning = LearningRepository(database);
    final CurriculumRepository curriculum =
        CurriculumRepository(database, questions, learning);
    final int chapterId = await curriculum.createChapter(bankId, 'Chapter');
    final int lectureId = await curriculum.createLecture(chapterId, 'Lecture');
    await terms.createTerm(
      Term(
        bankId: bankId,
        lectureId: lectureId,
        termAr: 'مركب',
        termEn: 'compound',
      ),
    );
    final ({int total, Map<int, int> byLecture}) counts =
        await terms.termCountsForBank(bankId);
    final tree = await curriculum.curriculumForBank(
      bankId,
      termCountsByLecture: counts.byLecture,
      termCount: counts.total,
    );
    expect(tree.termCount, 1);
    expect(tree.chapters.single.lectures.single.termCount, 1);
  });
}
