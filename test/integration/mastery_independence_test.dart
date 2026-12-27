import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/data/database/app_database.dart';
import 'package:khiarati/data/repositories/bank_repository.dart';
import 'package:khiarati/data/repositories/curriculum_repository.dart';
import 'package:khiarati/data/repositories/learning_repository.dart';
import 'package:khiarati/data/repositories/question_repository.dart';
import 'package:khiarati/data/repositories/statistics_repository.dart';
import 'package:khiarati/data/repositories/study_group_repository.dart';
import 'package:khiarati/domain/entities/attempt.dart';
import 'package:khiarati/domain/entities/curriculum.dart';
import 'package:khiarati/domain/entities/group_summary.dart';
import 'package:khiarati/domain/entities/question.dart';
import 'package:khiarati/domain/entities/question_bank.dart';
import 'package:khiarati/domain/entities/question_stats.dart';
import 'package:khiarati/domain/entities/statistics.dart';
import 'package:khiarati/domain/entities/study_group.dart';
import 'package:khiarati/domain/entities/study_plan.dart';
import 'package:khiarati/domain/entities/study_mode.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late Directory dir;
  late AppDatabase database;
  late BankRepository banks;
  late QuestionRepository questions;
  late LearningRepository learning;
  late StatisticsRepository statistics;
  late StudyGroupRepository groups;
  late CurriculumRepository curriculum;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('khiarati_mastery');
    database = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: p.join(dir.path, 'mastery.db'),
    );
    banks = BankRepository(database);
    questions = QuestionRepository(database);
    learning = LearningRepository(database);
    statistics = StatisticsRepository(database, banks);
    groups = StudyGroupRepository(database, learning);
    curriculum = CurriculumRepository(database, questions, learning);
  });

  tearDown(() async {
    await database.close();
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  Future<int> addQuestion(int bankId, String ext) {
    return questions.insert(
      Question(
        bankId: bankId,
        externalId: ext,
        text: 'Question $ext',
        options: const <QuestionOption>[
          QuestionOption(position: 0, text: 'A'),
          QuestionOption(position: 1, text: 'B'),
        ],
        correctAnswerIndex: 0,
      ),
    );
  }

  Future<void> answer(int id, {required bool correct, required int day}) {
    return learning.recordAnswer(
      questionId: id,
      selectedIndex: correct ? 0 : 1,
      correct: correct,
      now: DateTime(2026, 1, day),
      masteryThreshold: 2,
    );
  }

  test('principle and full mastery increase independently in real data',
      () async {
    final int bankId = await banks.create(const QuestionBank(title: 'Bio'));
    final int q1 = await addQuestion(bankId, 'q1');
    final int q2 = await addQuestion(bankId, 'q2');
    final int q3 = await addQuestion(bankId, 'q3');
    final int q4 = await addQuestion(bankId, 'q4');

    // q1 correct once: principle mastery 1/4 (25%), full mastery 0/4 (0%).
    await answer(q1, correct: true, day: 1);
    var overview = (await banks.overviews()).single;
    expect(overview.initialMasteryQuestions, 1);
    expect(overview.masteredQuestions, 0);
    expect(overview.progressBreakdown.principleMasteryPercent, 25);
    expect(overview.progressBreakdown.fullMasteryPercent, 0);
    expect(overview.progressBreakdown.combinedMasteryPercent, 12.5);

    // q1 correct twice -> full mastery increases to 1/4; principle stays 1/4.
    await answer(q1, correct: true, day: 2);
    overview = (await banks.overviews()).single;
    expect(overview.initialMasteryQuestions, 1);
    expect(overview.masteredQuestions, 1);
    expect(overview.progressBreakdown.principleMasteryPercent, 25);
    expect(overview.progressBreakdown.fullMasteryPercent, 25);
    expect(overview.progressBreakdown.combinedMasteryPercent, 25);

    // q2 correct once -> principle mastery increases to 2/4 (50%) while full
    // mastery stays 1/4 (25%). No indicator reduces the other.
    await answer(q2, correct: true, day: 3);
    overview = (await banks.overviews()).single;
    expect(overview.initialMasteryQuestions, 2);
    expect(overview.masteredQuestions, 1);
    expect(overview.progressBreakdown.principleMasteryPercent, 50);
    expect(overview.progressBreakdown.fullMasteryPercent, 25);
    expect(overview.progressBreakdown.combinedMasteryPercent, 37.5);

    // A wrong answer on q3 changes neither indicator (no correct attempt yet).
    await answer(q3, correct: false, day: 4);
    overview = (await banks.overviews()).single;
    expect(overview.initialMasteryQuestions, 2);
    expect(overview.masteredQuestions, 1);
    expect(q4, isPositive);

    // Global statistics and group/curriculum summaries use the same rule.
    final GlobalStatistics global = (await statistics.snapshot()).global;
    expect(global.initialMasteryQuestions, 2);
    expect(global.masteredQuestions, 1);
    expect(global.progressBreakdown.combinedMasteryPercent, 37.5);

    final int groupId =
        await groups.create(StudyGroup(bankId: bankId, name: 'G'));
    await groups.addQuestions(groupId, <int>[q1, q2, q3, q4]);
    final GroupSummary groupSummary =
        (await groups.summariesForBank(bankId)).single;
    expect(groupSummary.mastered, 1);
    expect(groupSummary.initialMastery, 2);
    expect(groupSummary.progressBreakdown.principleMasteryPercent, 50);
    expect(groupSummary.progressBreakdown.fullMasteryPercent, 25);
    expect(groupSummary.progressBreakdown.combinedMasteryPercent, 37.5);

    final int chapterId = await curriculum.createChapter(bankId, 'Ch');
    final int lectureId = await curriculum.createLecture(chapterId, 'Lec');
    await curriculum.assignQuestionsToLecture(<int>[q1, q2], lectureId);
    final SubjectCurriculum tree = await curriculum.curriculumForBank(bankId);
    final LectureSummary lecture = tree.chapters.single.lectures.single;
    expect(lecture.questionCount, 2);
    expect(lecture.progressBreakdown.principleMasteryPercent, 100);
    expect(lecture.progressBreakdown.fullMasteryPercent, 50);
    expect(lecture.progressBreakdown.combinedMasteryPercent, 75);

    final StudyPlan plan = StudyPlan(
      questions: const <Question>[],
      statsByQuestionId: <int, QuestionStats>{
        q1: (await learning.statsForQuestion(q1))!,
        q2: (await learning.statsForQuestion(q2))!,
        q3: (await learning.statsForQuestion(q3))!,
      },
      counts: const <StudyMode, int>{},
    );
    expect(plan.initialMastery, 2);
    expect(plan.mastered, 1);
  });

  test('revoking full mastery keeps principle mastery history intact',
      () async {
    final int bankId = await banks.create(const QuestionBank(title: 'Bio'));
    final int q1 = await addQuestion(bankId, 'q1');
    final int q2 = await addQuestion(bankId, 'q2');
    // Master both questions: principle 100%, full 100%, combined 100%.
    for (final int id in <int>[q1, q2]) {
      await answer(id, correct: true, day: 1);
      await answer(id, correct: true, day: 2);
    }
    var overview = (await banks.overviews()).single;
    expect(overview.progressBreakdown.principleMasteryPercent, 100);
    expect(overview.progressBreakdown.fullMasteryPercent, 100);
    expect(overview.progressBreakdown.combinedMasteryPercent, 100);

    // One wrong answer revokes only full mastery for q1 (its own rule) while
    // the historical correct attempt keeps principle mastery at 100%.
    await answer(q1, correct: false, day: 3);
    overview = (await banks.overviews()).single;
    expect(overview.progressBreakdown.principleMasteryPercent, 100);
    expect(overview.progressBreakdown.fullMasteryPercent, 50);
    expect(overview.progressBreakdown.combinedMasteryPercent, 75);

    // Re-mastering q1 restores full mastery (100%) without changing principle.
    await answer(q1, correct: true, day: 4);
    await answer(q1, correct: true, day: 5);
    overview = (await banks.overviews()).single;
    expect(overview.progressBreakdown.principleMasteryPercent, 100);
    expect(overview.progressBreakdown.fullMasteryPercent, 100);
    expect(overview.progressBreakdown.combinedMasteryPercent, 100);
  });

  test('repository reevaluation promotes and revokes without changing history',
      () async {
    final int bankId = await banks.create(const QuestionBank(title: 'Bio'));
    final int q1 = await addQuestion(bankId, 'q1');
    final int q2 = await addQuestion(bankId, 'q2');
    final DateTime t1 = DateTime(2026, 2, 1, 9);
    final DateTime t2 = DateTime(2026, 2, 2, 9);
    final DateTime t3 = DateTime(2026, 2, 3, 9);
    await learning.recordAnswer(
      questionId: q1,
      selectedIndex: 0,
      correct: true,
      now: t1,
      masteryThreshold: 2,
    );
    await learning.recordAnswer(
      questionId: q1,
      selectedIndex: 0,
      correct: true,
      now: t2,
      masteryThreshold: 2,
    );
    await learning.recordAnswer(
      questionId: q2,
      selectedIndex: 0,
      correct: true,
      now: t3,
      masteryThreshold: 2,
    );

    var overview = (await banks.overviews()).single;
    expect(overview.masteredQuestions, 1);
    expect(overview.initialMasteryQuestions, 2);
    expect((await learning.attemptsForQuestion(q1)), hasLength(2));

    await learning.reevaluateMastery(3);
    var q1Stats = await learning.statsForQuestion(q1);
    expect(q1Stats!.isMastered, isFalse);
    expect(q1Stats.correctAttempts, 2);
    expect(q1Stats.totalAttempts, 2);
    expect(q1Stats.consecutiveCorrect, 2);
    expect(q1Stats.firstAttemptedAt, t1);
    expect(q1Stats.lastAttemptedAt, t2);
    final List<DateTime> q1AttemptTimes =
        (await learning.attemptsForQuestion(q1))
            .map((Attempt attempt) => attempt.attemptedAt)
            .toList();
    expect(q1AttemptTimes, <DateTime>[t1, t2]);
    final q2StatsAfterRevoke = await learning.statsForQuestion(q2);
    expect(q2StatsAfterRevoke!.isMastered, isFalse);
    expect(q2StatsAfterRevoke.correctAttempts, 1);
    expect(q2StatsAfterRevoke.firstAttemptedAt, t3);
    expect(q2StatsAfterRevoke.lastAttemptedAt, t3);
    overview = (await banks.overviews()).single;
    expect(overview.masteredQuestions, 0);
    expect(overview.initialMasteryQuestions, 2);

    await learning.reevaluateMastery(1);
    expect((await learning.statsForQuestion(q1))!.isMastered, isTrue);
    expect((await learning.statsForQuestion(q2))!.isMastered, isTrue);
    q1Stats = await learning.statsForQuestion(q1);
    expect(q1Stats!.correctAttempts, 2);
    expect(q1Stats.totalAttempts, 2);
    expect(await learning.attemptsForQuestion(q1), hasLength(2));
    overview = (await banks.overviews()).single;
    expect(overview.masteredQuestions, 2);
    expect(overview.initialMasteryQuestions, 2);
  });
}
