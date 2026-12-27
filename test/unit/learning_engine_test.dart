import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/domain/entities/question_stats.dart';
import 'package:khiarati/domain/services/learning_engine.dart';

void main() {
  const LearningEngine engine = LearningEngine();
  final DateTime now = DateTime(2026, 1, 1, 12);

  QuestionStats answer(
    QuestionStats? stats, {
    required bool correct,
    int threshold = 2,
  }) {
    return engine.applyAnswer(
      stats: stats,
      questionId: 1,
      correct: correct,
      selectedIndex: 0,
      now: now,
      masteryThreshold: threshold,
    );
  }

  group('mastery rule', () {
    test('a first correct answer does not master at threshold 2', () {
      final QuestionStats stats = answer(null, correct: true);
      expect(stats.totalAttempts, 1);
      expect(stats.correctAttempts, 1);
      expect(stats.consecutiveCorrect, 1);
      expect(stats.isMastered, isFalse);
    });

    test('two consecutive correct answers master at threshold 2', () {
      QuestionStats stats = answer(null, correct: true);
      stats = answer(stats, correct: true);
      expect(stats.isMastered, isTrue);
      expect(stats.consecutiveCorrect, 2);
      expect(stats.totalAttempts, 2);
    });

    test('threshold 1 masters on the first correct answer', () {
      final QuestionStats stats = answer(null, correct: true, threshold: 1);
      expect(stats.isMastered, isTrue);
    });

    test('threshold 3 is honoured', () {
      QuestionStats stats = answer(null, correct: true, threshold: 3);
      stats = answer(stats, correct: true, threshold: 3);
      expect(stats.isMastered, isFalse);
      stats = answer(stats, correct: true, threshold: 3);
      expect(stats.isMastered, isTrue);
    });

    test('mastery is sticky after a further correct answer', () {
      QuestionStats stats = answer(null, correct: true);
      stats = answer(stats, correct: true);
      stats = answer(stats, correct: true);
      expect(stats.isMastered, isTrue);
      expect(stats.consecutiveCorrect, 3);
    });

    test('thresholds 1 and 5 are accepted and honored', () {
      final QuestionStats thresholdOne =
          answer(null, correct: true, threshold: 1);
      expect(thresholdOne.isMastered, isTrue);

      QuestionStats thresholdFive = answer(null, correct: true, threshold: 5);
      for (int i = 0; i < 3; i++) {
        thresholdFive = answer(thresholdFive, correct: true, threshold: 5);
      }
      expect(thresholdFive.consecutiveCorrect, 4);
      expect(thresholdFive.isMastered, isFalse);
      thresholdFive = answer(thresholdFive, correct: true, threshold: 5);
      expect(thresholdFive.isMastered, isTrue);
    });

    test('invalid thresholds normalize to the default threshold', () {
      final QuestionStats oneCorrect =
          answer(null, correct: true, threshold: 2);
      expect(oneCorrect.isMastered, isFalse);
      expect(engine.reevaluateMastery(oneCorrect, 0).isMastered, isFalse);

      QuestionStats twoCorrect = answer(null, correct: true, threshold: 5);
      twoCorrect = answer(twoCorrect, correct: true, threshold: 5);
      expect(twoCorrect.isMastered, isFalse);
      expect(engine.reevaluateMastery(twoCorrect, 6).isMastered, isTrue);
    });
  });

  group('incorrect answers', () {
    test('a wrong answer resets the streak and revokes mastery', () {
      QuestionStats stats = answer(null, correct: true);
      stats = answer(stats, correct: true);
      expect(stats.isMastered, isTrue);

      stats = answer(stats, correct: false);
      expect(stats.isMastered, isFalse);
      expect(stats.consecutiveCorrect, 0);
      expect(stats.consecutiveIncorrect, 1);
    });

    test('history is cumulative and never erased by a wrong answer', () {
      QuestionStats stats = answer(null, correct: true);
      stats = answer(stats, correct: true);
      stats = answer(stats, correct: false);

      expect(stats.totalAttempts, 3);
      expect(stats.correctAttempts, 2);
      expect(stats.incorrectAttempts, 1);
      expect(stats.firstAttemptedAt, now);
      expect(stats.lastAttemptedAt, now);
    });

    test(
      'consecutive incorrect counter grows and resets on a correct answer',
      () {
        QuestionStats stats = answer(null, correct: false);
        stats = answer(stats, correct: false);
        expect(stats.consecutiveIncorrect, 2);
        stats = answer(stats, correct: true);
        expect(stats.consecutiveIncorrect, 0);
        expect(stats.consecutiveCorrect, 1);
      },
    );
  });

  group('reevaluateMastery', () {
    test('promotes a qualifying streak after the threshold is lowered', () {
      QuestionStats stats = answer(null, correct: true, threshold: 2);
      expect(stats.isMastered, isFalse);
      final QuestionStats promoted = engine.reevaluateMastery(stats, 1);
      expect(promoted.isMastered, isTrue);
      expect(promoted.totalAttempts, 1);
    });

    test('revokes mastery when the threshold is raised above the streak', () {
      QuestionStats stats = answer(null, correct: true, threshold: 2);
      stats = answer(stats, correct: true, threshold: 2);
      expect(stats.isMastered, isTrue);
      final QuestionStats revoked = engine.reevaluateMastery(stats, 3);
      expect(revoked.isMastered, isFalse);
      expect(revoked.totalAttempts, 2);
      expect(revoked.correctAttempts, 2);
      expect(revoked.consecutiveCorrect, 2);
    });

    test('keeps mastery when the streak still meets the new threshold', () {
      QuestionStats stats = answer(null, correct: true, threshold: 2);
      stats = answer(stats, correct: true, threshold: 2);
      stats = answer(stats, correct: true, threshold: 2);
      final QuestionStats kept = engine.reevaluateMastery(stats, 3);
      expect(kept.isMastered, isTrue);
      expect(kept.totalAttempts, 3);
    });

    test('promotes when lowering and revokes when raising in both directions',
        () {
      QuestionStats stats = answer(null, correct: true, threshold: 3);
      stats = answer(stats, correct: true, threshold: 3);
      expect(stats.isMastered, isFalse);
      final QuestionStats promoted = engine.reevaluateMastery(stats, 2);
      expect(promoted.isMastered, isTrue);
      final QuestionStats revoked = engine.reevaluateMastery(promoted, 4);
      expect(revoked.isMastered, isFalse);
      expect(revoked.totalAttempts, 2);
      expect(revoked.correctAttempts, 2);
    });

    test('does not change counts or attempts metadata', () {
      QuestionStats stats = answer(null, correct: false);
      final QuestionStats same = engine.reevaluateMastery(stats, 3);
      expect(same.isMastered, isFalse);
      expect(same.totalAttempts, 1);
      expect(same.incorrectAttempts, 1);
      expect(same.consecutiveIncorrect, 1);
      expect(same.firstAttemptedAt, now);
      expect(same.lastAttemptedAt, now);
    });
  });
}
