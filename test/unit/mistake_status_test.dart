import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/domain/entities/question_stats.dart';
import 'package:khiarati/domain/services/learning_engine.dart';
import 'package:khiarati/domain/services/mistake_status.dart';

void main() {
  test('active unreviewed mistake follows the current wrong streak', () {
    const LearningEngine engine = LearningEngine();
    final DateTime now = DateTime(2026, 12, 30, 10);
    QuestionStats stats = engine.applyAnswer(
      stats: null,
      questionId: 1,
      correct: false,
      selectedIndex: 1,
      now: now,
      masteryThreshold: 2,
    );
    expect(MistakeStatus.isUnreviewed(stats), isTrue);
    expect(stats.consecutiveIncorrect, 1);

    stats = engine.applyAnswer(
      stats: stats,
      questionId: 1,
      correct: false,
      selectedIndex: 1,
      now: now.add(const Duration(minutes: 1)),
      masteryThreshold: 2,
    );
    expect(MistakeStatus.isUnreviewed(stats), isTrue);
    expect(stats.consecutiveIncorrect, 2);

    stats = engine.applyAnswer(
      stats: stats,
      questionId: 1,
      correct: true,
      selectedIndex: 0,
      now: now.add(const Duration(minutes: 2)),
      masteryThreshold: 2,
    );
    expect(MistakeStatus.isUnreviewed(stats), isFalse);
    expect(stats.consecutiveIncorrect, 0);
    // Historical data is preserved after resolving the active mistake.
    expect(stats.incorrectAttempts, 2);
    expect(stats.totalAttempts, 3);
  });

  test('never-attempted and null stats are not active mistakes', () {
    expect(MistakeStatus.isUnreviewed(null), isFalse);
    expect(
      MistakeStatus.isUnreviewed(const QuestionStats.empty(2)),
      isFalse,
    );
  });

  test('mistake percentage and completed share use active bank totals', () {
    expect(MistakeStatus.mistakePercent(unreviewed: 1, total: 2), 50);
    expect(MistakeStatus.mistakePercent(unreviewed: 1, total: 3), 33);
    expect(MistakeStatus.mistakePercent(unreviewed: 0, total: 10), 0);
    expect(MistakeStatus.mistakePercent(unreviewed: 0, total: 0), 0);
    expect(MistakeStatus.mistakePercent(unreviewed: 4, total: 4), 100);
    expect(MistakeStatus.mistakePercent(unreviewed: 5, total: 4), 100);

    expect(
      MistakeStatus.completedFraction(unreviewed: 1, total: 4),
      closeTo(0.75, 0.0001),
    );
    expect(
      MistakeStatus.completedFraction(unreviewed: 0, total: 0),
      0,
    );
    expect(
      MistakeStatus.completedFraction(unreviewed: 4, total: 4),
      0,
    );
    expect(
      MistakeStatus.completedFraction(unreviewed: 0, total: 4),
      1,
    );
  });
}
