import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/data/database/app_database.dart';
import 'package:khiarati/data/repositories/bank_repository.dart';
import 'package:khiarati/data/repositories/learning_repository.dart';
import 'package:khiarati/data/repositories/question_repository.dart';
import 'package:khiarati/domain/entities/question.dart';
import 'package:khiarati/domain/entities/question_bank.dart';
import 'package:khiarati/domain/entities/question_stats.dart';
import 'package:khiarati/domain/services/option_shuffler.dart';
import 'package:khiarati/features/quiz/quiz_controller.dart';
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
    dir = await Directory.systemTemp.createTemp('khiarati_quiz');
    database = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: p.join(dir.path, 'quiz.db'),
    );
    banks = BankRepository(database);
    questions = QuestionRepository(database);
    learning = LearningRepository(database);
  });

  tearDown(() async {
    await database.close();
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  Future<QuizController> buildSession() async {
    final int bankId = await banks.create(const QuestionBank(title: 'Test'));
    await questions.insert(Question(
      bankId: bankId,
      externalId: 'q1',
      text: 'Q1',
      options: const <QuestionOption>[
        QuestionOption(position: 0, text: 'A'),
        QuestionOption(position: 1, text: 'B'),
      ],
      correctAnswerIndex: 0,
    ));
    await questions.insert(Question(
      bankId: bankId,
      externalId: 'q2',
      text: 'Q2',
      options: const <QuestionOption>[
        QuestionOption(position: 0, text: 'C'),
        QuestionOption(position: 1, text: 'D'),
      ],
      correctAnswerIndex: 1,
    ));
    final List<Question> list = await questions.getByBank(bankId);
    return QuizController(
      bankTitle: 'Test',
      questions: list,
      learningRepository: learning,
      masteryThreshold: 2,
      clock: () => DateTime(2026, 1, 1),
    );
  }

  test('a session records answers, advances, and reports missed questions',
      () async {
    final QuizController controller = await buildSession();
    expect(controller.length, 2);
    expect(controller.index, 0);
    expect(controller.revealed, isFalse);

    // Answer the first question correctly.
    controller.select(0);
    await controller.submit();
    expect(controller.revealed, isTrue);
    expect(controller.correctCount, 1);
    controller.next();
    expect(controller.index, 1);

    // Answer the second question incorrectly (correct index is 1).
    controller.select(0);
    await controller.submit();
    expect(controller.correctCount, 1);
    controller.next();
    expect(controller.finished, isTrue);

    expect(controller.records.length, 2);
    expect(controller.missedQuestions.length, 1);
    expect(controller.missedQuestions.first.text, 'Q2');
  });

  test('answers are persisted through the learning repository', () async {
    final QuizController controller = await buildSession();

    controller.select(0);
    await controller.submit();
    controller.next();
    controller.select(0); // Q2's correct index is 1, so this is wrong
    await controller.submit();

    final Question first = controller.questions[0];
    final Question second = controller.questions[1];

    final statsFirst = await learning.statsForQuestion(first.id!);
    expect(statsFirst, isNotNull);
    expect(statsFirst!.totalAttempts, 1);
    expect(statsFirst.correctAttempts, 1);
    expect(statsFirst.isMastered, isFalse); // needs two in a row

    final statsSecond = await learning.statsForQuestion(second.id!);
    expect(statsSecond!.totalAttempts, 1);
    expect(statsSecond.incorrectAttempts, 1);

    expect(await learning.attemptsForQuestion(first.id!), hasLength(1));
  });

  test('a shuffled session stores the answer against the canonical option',
      () async {
    final int bankId = await banks.create(const QuestionBank(title: 'Shuffle'));
    await questions.insert(Question(
      bankId: bankId,
      externalId: 'q1',
      text: 'Q1',
      options: const <QuestionOption>[
        QuestionOption(position: 0, text: 'A'),
        QuestionOption(position: 1, text: 'B'),
        QuestionOption(position: 2, text: 'C'),
        QuestionOption(position: 3, text: 'D'),
      ],
      correctAnswerIndex: 0,
    ));
    final Question stored = (await questions.getByBank(bankId)).single;

    const OptionShuffler shuffler = OptionShuffler();
    ShuffledQuestion shuffled = shuffler.shuffle(stored, random: Random(0));
    for (int seed = 1;
        seed < 64 && shuffled.question.correctAnswerIndex == 0;
        seed++) {
      shuffled = shuffler.shuffle(stored, random: Random(seed));
    }
    expect(shuffled.question.correctAnswerIndex, isNot(0));

    final QuizController controller = QuizController(
      bankTitle: 'Shuffle',
      questions: <Question>[shuffled.question],
      canonicalOptionIndexes: <int, List<int>>{
        stored.id!: shuffled.canonicalIndexes,
      },
      learningRepository: learning,
      masteryThreshold: 2,
      clock: () => DateTime(2026, 1, 1),
    );

    controller.select(shuffled.question.correctAnswerIndex);
    await controller.submit();

    expect(controller.correctCount, 1);
    // The results screen keeps the display index for its own review...
    expect(
      controller.records.single.selectedIndex,
      shuffled.question.correctAnswerIndex,
    );
    // ...but history stores the canonical index (A is stored first).
    final stats = await learning.statsForQuestion(stored.id!);
    expect(stats!.lastSelectedIndex, 0);
    expect(stats.correctAttempts, 1);
    final attempts = await learning.attemptsForQuestion(stored.id!);
    expect(attempts.single.selectedIndex, 0);
  });

  test('disposing while an answer is pending persists safely without notify',
      () async {
    final int bankId =
        await banks.create(const QuestionBank(title: 'Dispose safely'));
    await questions.insert(Question(
      bankId: bankId,
      externalId: 'dispose-q',
      text: 'Dispose question',
      options: const <QuestionOption>[
        QuestionOption(position: 0, text: 'A'),
        QuestionOption(position: 1, text: 'B'),
      ],
      correctAnswerIndex: 0,
    ));
    final Question stored = (await questions.getByBank(bankId)).single;
    final _ControlledLearningRepository controlled =
        _ControlledLearningRepository(database);
    final QuizController controller = QuizController(
      bankTitle: 'Dispose safely',
      questions: <Question>[stored],
      learningRepository: controlled,
      masteryThreshold: 2,
      clock: () => DateTime(2026, 1, 1),
    );
    int notifications = 0;
    controller.addListener(() => notifications++);

    controller.select(0);
    final int notificationsAfterSelect = notifications;
    final Future<void> pending = controller.submit();
    expect(controller.submitting, isTrue);
    expect(notifications, notificationsAfterSelect + 1);

    controller.dispose();
    controlled.gate.complete();
    await pending;

    expect(notifications, notificationsAfterSelect + 1);
    expect(controller.revealed, isFalse);
    final QuestionStats? stats = await learning.statsForQuestion(stored.id!);
    expect(stats, isNotNull);
    expect(stats!.totalAttempts, 1);
    expect(stats.correctAttempts, 1);
  });
}

class _ControlledLearningRepository extends LearningRepository {
  _ControlledLearningRepository(super.database);

  final Completer<void> gate = Completer<void>();

  @override
  Future<QuestionStats> recordAnswer({
    required int questionId,
    required int selectedIndex,
    required bool correct,
    required DateTime now,
    required int masteryThreshold,
  }) async {
    await gate.future;
    return super.recordAnswer(
      questionId: questionId,
      selectedIndex: selectedIndex,
      correct: correct,
      now: now,
      masteryThreshold: masteryThreshold,
    );
  }
}
