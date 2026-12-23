import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/domain/services/readiness_calculator.dart';

void main() {
  const ReadinessCalculator calculator = ReadinessCalculator();

  test('empty library reports zero readiness safely', () {
    final ReadinessMetrics metrics = calculator.compute(
      totalQuestions: 0,
      masteredQuestions: 0,
      attemptedQuestions: 0,
      totalAttempts: 0,
      correctAttempts: 0,
    );
    expect(metrics.masteryRate, 0);
    expect(metrics.coverage, 0);
    expect(metrics.accuracy, 0);
    expect(metrics.readiness, 0);
  });

  test('computes weighted readiness from mastery, coverage and accuracy', () {
    final ReadinessMetrics metrics = calculator.compute(
      totalQuestions: 100,
      masteredQuestions: 40,
      attemptedQuestions: 80,
      totalAttempts: 160,
      correctAttempts: 120,
    );
    expect(metrics.masteryRate, closeTo(0.4, 0.0001));
    expect(metrics.coverage, closeTo(0.8, 0.0001));
    expect(metrics.accuracy, closeTo(0.75, 0.0001));
    // 0.5*0.4 + 0.25*0.8 + 0.25*0.75 = 0.2 + 0.2 + 0.1875 = 0.5875
    expect(metrics.readiness, closeTo(0.5875, 0.0001));
  });

  test('clamps inconsistent counts and stays within 0..1', () {
    final ReadinessMetrics metrics = calculator.compute(
      totalQuestions: 10,
      masteredQuestions: 50,
      attemptedQuestions: 50,
      totalAttempts: 5,
      correctAttempts: 50,
    );
    expect(metrics.readiness, lessThanOrEqualTo(1));
    expect(metrics.readiness, greaterThanOrEqualTo(0));
    expect(metrics.masteryRate, 1);
  });

  test('never mastered yields coverage/accuracy based readiness', () {
    final ReadinessMetrics metrics = calculator.compute(
      totalQuestions: 20,
      masteredQuestions: 0,
      attemptedQuestions: 20,
      totalAttempts: 20,
      correctAttempts: 20,
    );
    expect(metrics.masteryRate, 0);
    expect(metrics.coverage, 1);
    expect(metrics.accuracy, 1);
    expect(metrics.readiness, closeTo(0.5, 0.0001));
  });
}
