import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/domain/entities/question.dart';
import 'package:khiarati/domain/entities/question_stats.dart';
import 'package:khiarati/domain/entities/study_mode.dart';
import 'package:khiarati/domain/services/question_selector.dart';

void main() {
  const QuestionSelector selector = QuestionSelector();

  Question question(int id) =>
      Question(id: id, bankId: 1, externalId: 'q$id', text: 'Question $id');

  QuestionStats stats(
    int id, {
    int total = 0,
    int correct = 0,
    int incorrect = 0,
    int streak = 0,
    bool mastered = false,
  }) {
    return QuestionStats(
      questionId: id,
      totalAttempts: total,
      correctAttempts: correct,
      incorrectAttempts: incorrect,
      consecutiveCorrect: streak,
      isMastered: mastered,
    );
  }

  final List<Question> questions = <Question>[
    question(1), // never attempted
    question(2), // wrong once, unmastered
    question(3), // mastered
    question(4), // correct once, unmastered
  ];

  final Map<int, QuestionStats> history = <int, QuestionStats>{
    2: stats(2, total: 1, incorrect: 1, mastered: false),
    3: stats(3, total: 2, correct: 2, streak: 2, mastered: true),
    4: stats(4, total: 1, correct: 1, streak: 1, mastered: false),
  };

  List<int> ids(List<Question> list) =>
      list.map((Question q) => q.id!).toList();

  group('Smart Retry', () {
    test('includes never-attempted and unmastered, excludes mastered', () {
      final List<Question> result = selector.select(
        questions: questions,
        statsByQuestionId: history,
        mode: StudyMode.smartRetry,
      );
      expect(ids(result), isNot(contains(3)));
      expect(ids(result), containsAll(<int>[1, 2, 4]));
    });

    test('prioritises questions answered incorrectly', () {
      final List<Question> result = selector.select(
        questions: questions,
        statsByQuestionId: history,
        mode: StudyMode.smartRetry,
      );
      expect(result.first.id, 2);
    });
  });

  group('Full Review', () {
    test('includes every question, mastered included', () {
      final List<Question> result = selector.select(
        questions: questions,
        statsByQuestionId: history,
        mode: StudyMode.fullReview,
      );
      expect(ids(result).length, questions.length);
      expect(ids(result), contains(3));
    });
  });

  group('Wrong Answers Only', () {
    test('includes only questions with a recorded incorrect attempt', () {
      final List<Question> result = selector.select(
        questions: questions,
        statsByQuestionId: history,
        mode: StudyMode.wrongOnly,
      );
      expect(ids(result), <int>[2]);
    });
  });

  group('All Questions', () {
    test('includes everything', () {
      final List<Question> result = selector.select(
        questions: questions,
        statsByQuestionId: history,
        mode: StudyMode.allQuestions,
      );
      expect(ids(result).length, questions.length);
    });

    test('random order returns the same set', () {
      final List<Question> result = selector.select(
        questions: questions,
        statsByQuestionId: history,
        mode: StudyMode.allQuestions,
        randomOrder: true,
        random: Random(7),
      );
      expect(ids(result).toSet(), ids(questions).toSet());
    });
  });

  group('Mastered Questions', () {
    test('includes only mastered questions', () {
      final List<Question> result = selector.select(
        questions: questions,
        statsByQuestionId: history,
        mode: StudyMode.masteredOnly,
      );
      expect(ids(result), <int>[3]);
    });
  });

  group('Needs Practice', () {
    test('keeps wrong and never-attempted, hides always-correct', () {
      final List<Question> result = selector.select(
        questions: questions,
        statsByQuestionId: history,
        mode: StudyMode.needsPractice,
      );
      // Wrong answers come first; then never-attempted. Question 3 (mastered)
      // and question 4 (correct once) have never been wrong, so they are out.
      expect(ids(result), <int>[2, 1]);
    });

    test('keeps a mastered question that has a recorded wrong answer', () {
      final Question extra = question(5);
      const QuestionStats masteredWithWrong = QuestionStats(
        questionId: 5,
        totalAttempts: 3,
        correctAttempts: 2,
        incorrectAttempts: 1,
        consecutiveCorrect: 2,
        isMastered: true,
      );

      final List<Question> result = selector.select(
        questions: <Question>[extra],
        statsByQuestionId: <int, QuestionStats>{5: masteredWithWrong},
        mode: StudyMode.needsPractice,
      );
      expect(ids(result), <int>[5]);
    });

    test('random order keeps the same set', () {
      final List<Question> result = selector.select(
        questions: questions,
        statsByQuestionId: history,
        mode: StudyMode.needsPractice,
        randomOrder: true,
        random: Random(3),
      );
      expect(ids(result).toSet(), <int>{1, 2});
    });
  });

  test('an empty bank yields an empty selection in every mode', () {
    for (final StudyMode mode in StudyMode.values) {
      expect(
        selector.select(
          questions: const <Question>[],
          statsByQuestionId: const <int, QuestionStats>{},
          mode: mode,
        ),
        isEmpty,
      );
    }
  });
}
