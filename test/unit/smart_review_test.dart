import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/domain/entities/question.dart';
import 'package:khiarati/domain/entities/question_stats.dart';
import 'package:khiarati/domain/services/smart_review.dart';

void main() {
  const SmartReview review = SmartReview();

  Question question(int id) =>
      Question(id: id, bankId: 1, externalId: 'q$id', text: 'Question $id');

  QuestionStats stats(
    int id, {
    int total = 0,
    int correct = 0,
    int incorrect = 0,
    int correctStreak = 0,
    int incorrectStreak = 0,
    bool mastered = false,
    DateTime? lastAttemptedAt,
  }) {
    return QuestionStats(
      questionId: id,
      totalAttempts: total,
      correctAttempts: correct,
      incorrectAttempts: incorrect,
      consecutiveCorrect: correctStreak,
      consecutiveIncorrect: incorrectStreak,
      isMastered: mastered,
      lastAttemptedAt: lastAttemptedAt,
    );
  }

  List<int> ids(List<Question> list) =>
      list.map((Question q) => q.id!).toList();

  test('classifies the four learning states', () {
    expect(review.categoryOf(null), ReviewCategory.newQuestion);
    expect(
      review.categoryOf(stats(1, total: 0)),
      ReviewCategory.newQuestion,
    );
    expect(
      review.categoryOf(stats(1, total: 2, incorrect: 2)),
      ReviewCategory.incorrect,
    );
    expect(
      review.categoryOf(stats(1, total: 1, correct: 1, correctStreak: 1)),
      ReviewCategory.learning,
    );
    expect(
      review.categoryOf(
        stats(1, total: 2, correct: 2, correctStreak: 2, mastered: true),
      ),
      ReviewCategory.mastered,
    );
  });

  test('ranks incorrect first, then new, then learning, then mastered', () {
    expect(
      review.rankOf(stats(1, total: 1, incorrect: 1)),
      lessThan(review.rankOf(null)),
    );
    expect(
      review.rankOf(null),
      lessThan(review.rankOf(stats(1, total: 1, correct: 1))),
    );
    expect(
      review.rankOf(stats(1, total: 1, correct: 1)),
      lessThan(
        review.rankOf(
          stats(1, total: 2, correct: 2, correctStreak: 2, mastered: true),
        ),
      ),
    );
  });

  test('repeated mistakes receive additional priority', () {
    final List<Question> ordered = review.order(
      questions: <Question>[question(1), question(2), question(3)],
      statsByQuestionId: <int, QuestionStats>{
        1: stats(1, total: 2, incorrect: 1, correct: 1),
        2: stats(2, total: 3, incorrect: 3, incorrectStreak: 2),
        3: stats(3, total: 4, incorrect: 2, correct: 2),
      },
    );
    expect(ids(ordered), <int>[2, 3, 1]);
  });

  test('new questions come before correctly answered learning questions', () {
    final List<Question> ordered = review.order(
      questions: <Question>[question(1), question(2), question(3)],
      statsByQuestionId: <int, QuestionStats>{
        1: stats(1, total: 1, correct: 1, correctStreak: 1),
      },
    );
    // Questions 2 and 3 are never attempted (missing stats).
    expect(ids(ordered), <int>[2, 3, 1]);
  });

  test('learning questions put the least recently answered first', () {
    final DateTime old = DateTime(2026, 1, 1);
    final DateTime recent = DateTime(2026, 6, 1);
    final List<Question> ordered = review.order(
      questions: <Question>[question(1), question(2), question(3)],
      statsByQuestionId: <int, QuestionStats>{
        1: stats(1,
            total: 1, correct: 1, correctStreak: 1, lastAttemptedAt: recent),
        2: stats(2,
            total: 1, correct: 1, correctStreak: 1, lastAttemptedAt: old),
        3: stats(3,
            total: 1, correct: 1, correctStreak: 1, lastAttemptedAt: recent),
      },
    );
    // Question 2 is oldest; 1 and 3 tie on date and id keeps stability.
    expect(ids(ordered), <int>[2, 1, 3]);
  });

  test('a lower correct streak comes first among equally recent questions', () {
    final DateTime when = DateTime(2026, 6, 1);
    final List<Question> ordered = review.order(
      questions: <Question>[question(1), question(2)],
      statsByQuestionId: <int, QuestionStats>{
        1: stats(1,
            total: 2, correct: 2, correctStreak: 2, lastAttemptedAt: when),
        2: stats(2,
            total: 1, correct: 1, correctStreak: 1, lastAttemptedAt: when),
      },
    );
    expect(ids(ordered), <int>[2, 1]);
  });

  test('mastered questions are ordered last', () {
    final List<Question> ordered = review.order(
      questions: <Question>[question(1), question(2), question(3)],
      statsByQuestionId: <int, QuestionStats>{
        1: stats(1, total: 2, correct: 2, correctStreak: 2, mastered: true),
        2: stats(2, total: 1, correct: 1, correctStreak: 1),
      },
    );
    expect(ids(ordered), <int>[3, 2, 1]);
  });

  test('order never mutates the input list', () {
    final List<Question> input = <Question>[question(1), question(2)];
    final List<Question> original = List<Question>.of(input);
    review.order(
      questions: input,
      statsByQuestionId: <int, QuestionStats>{
        1: stats(1, total: 1, correct: 1),
      },
    );
    expect(ids(input), ids(original));
  });
}
