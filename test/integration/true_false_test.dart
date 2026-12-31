import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/data/database/app_database.dart';
import 'package:khiarati/data/repositories/bank_repository.dart';
import 'package:khiarati/data/repositories/learning_repository.dart';
import 'package:khiarati/data/repositories/question_repository.dart';
import 'package:khiarati/domain/entities/question.dart';
import 'package:khiarati/domain/entities/question_bank.dart';
import 'package:khiarati/domain/entities/question_type.dart';
import 'package:khiarati/domain/entities/study_mode.dart';
import 'package:khiarati/domain/services/question_selector.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late Directory dir;
  late AppDatabase database;
  late BankRepository banks;
  late QuestionRepository questions;
  late LearningRepository learning;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('khiarati_tf');
    database = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: p.join(dir.path, 'tf.db'),
    );
    banks = BankRepository(database);
    questions = QuestionRepository(database);
    learning = LearningRepository(database);
  });

  tearDown(() async {
    await database.close();
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  test('True/False is a stored distinct type selected with all question types',
      () async {
    final int bankId = await banks.create(const QuestionBank(title: 'Chem'));
    final int tfId = await questions.insert(
      Question(
        bankId: bankId,
        externalId: 'tf1',
        text: 'Electrons are heavier than protons.',
        options: const <QuestionOption>[
          QuestionOption(position: 0, text: 'True'),
          QuestionOption(position: 1, text: 'False'),
        ],
        correctAnswerIndex: 1,
        explanation: 'Protons are much heavier.',
        type: QuestionType.trueFalse,
      ),
    );
    final int mcqId = await questions.insert(
      Question(
        bankId: bankId,
        externalId: 'mcq1',
        text: 'Charge of a proton?',
        options: const <QuestionOption>[
          QuestionOption(position: 0, text: 'Positive'),
          QuestionOption(position: 1, text: 'Negative'),
        ],
        correctAnswerIndex: 0,
        explanation: 'Protons are positive.',
      ),
    );

    final List<Question> all = await questions.getByBank(bankId);
    expect(all.length, 2);
    final List<Question> tfOnly = await questions.getByBank(
      bankId,
      type: QuestionType.trueFalse,
    );
    expect(tfOnly.single.id, tfId);
    expect(tfOnly.single.type, QuestionType.trueFalse);

    final List<Question> selected = const QuestionSelector().select(
      questions: all,
      statsByQuestionId: const {},
      mode: StudyMode.allQuestions,
    );
    expect(selected.map((Question q) => q.id), <int>[tfId, mcqId]);

    // Answer history uses the shared stats table.
    await learning.recordAnswer(
      questionId: tfId,
      selectedIndex: 1,
      correct: false,
      now: DateTime(2026, 1, 1),
      masteryThreshold: 2,
    );

    // Soft delete hides it from active lists but keeps history.
    await questions.softDeleteInBank(bankId, <int>[tfId]);
    expect((await questions.getByBank(bankId)).length, 1);
    expect(
      (await questions.getByBank(bankId, includeDeleted: true)).length,
      2,
    );
    expect((await learning.statsForQuestion(tfId))!.totalAttempts, 1);
  });
}
