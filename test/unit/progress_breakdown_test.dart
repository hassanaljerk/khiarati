import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/domain/entities/progress_breakdown.dart';

void main() {
  test('45 mastered, 25 initial of 100 gives 35% overall arithmetic average',
      () {
    final ProgressBreakdown breakdown = ProgressBreakdown.fromCounts(
      total: 100,
      mastered: 45,
      initialMastery: 25,
    );

    expect(breakdown.completedMasteryPercent, 45);
    expect(breakdown.initialMasteryPercent, 25);
    expect(breakdown.overallPercent, 35);
    expect(breakdown.overallFraction, closeTo(0.35, 0.0001));
    expect(breakdown.remaining, 30);
    expect(breakdown.completedMasteryFraction, closeTo(0.45, 0.0001));
    expect(breakdown.initialMasteryFraction, closeTo(0.25, 0.0001));
    expect(breakdown.remainingFraction, closeTo(0.30, 0.0001));
    // The visual segments sum to the real distribution, not the average.
    expect(
      breakdown.completedMasteryFraction +
          breakdown.initialMasteryFraction +
          breakdown.remainingFraction,
      closeTo(1, 0.0001),
    );
  });

  test('overall is the arithmetic average, never the sum', () {
    final ProgressBreakdown breakdown = ProgressBreakdown.fromCounts(
      total: 100,
      mastered: 45,
      initialMastery: 25,
    );
    expect(breakdown.overallPercent, isNot(70));
    expect(breakdown.overallPercent, (45 + 25) / 2);
  });

  test('an empty bank is safe and reports zero', () {
    const ProgressBreakdown empty = ProgressBreakdown.empty;
    expect(empty.isEmpty, isTrue);
    expect(empty.completedMasteryPercent, 0);
    expect(empty.initialMasteryPercent, 0);
    expect(empty.overallPercent, 0);
    expect(empty.remaining, 0);
    expect(empty.overallFraction, 0);

    final ProgressBreakdown fromZero = ProgressBreakdown.fromCounts(
      total: 0,
      mastered: 0,
      initialMastery: 0,
    );
    expect(fromZero, empty);
  });

  test('boundary cases: 100% mastered and all initial mastery', () {
    final ProgressBreakdown mastered = ProgressBreakdown.fromCounts(
      total: 10,
      mastered: 10,
      initialMastery: 0,
    );
    expect(mastered.completedMasteryPercent, 100);
    expect(mastered.initialMasteryPercent, 0);
    expect(mastered.overallPercent, 50);
    expect(mastered.remaining, 0);

    final ProgressBreakdown initial = ProgressBreakdown.fromCounts(
      total: 4,
      mastered: 0,
      initialMastery: 4,
    );
    expect(initial.completedMasteryPercent, 0);
    expect(initial.initialMasteryPercent, 100);
    expect(initial.overallPercent, 50);
    expect(initial.remaining, 0);

    final ProgressBreakdown untouched = ProgressBreakdown.fromCounts(
      total: 4,
      mastered: 0,
      initialMastery: 0,
    );
    expect(untouched.overallPercent, 0);
    expect(untouched.remaining, 4);
  });

  test('counts are clamped and mastered is never counted as initial', () {
    final ProgressBreakdown breakdown = ProgressBreakdown.fromCounts(
      total: 5,
      mastered: 4,
      initialMastery: 4,
    );
    expect(breakdown.mastered, 4);
    expect(breakdown.initialMastery, 1);
    expect(breakdown.remaining, 0);
    expect(breakdown.completedMasteryPercent, 80);
    expect(breakdown.initialMasteryPercent, 20);
    expect(breakdown.overallPercent, 50);

    final ProgressBreakdown negative = ProgressBreakdown.fromCounts(
      total: -3,
      mastered: -1,
      initialMastery: -2,
    );
    expect(negative, ProgressBreakdown.empty);
  });

  test('one third mastered and one third initial', () {
    final ProgressBreakdown breakdown = ProgressBreakdown.fromCounts(
      total: 3,
      mastered: 1,
      initialMastery: 1,
    );
    expect(breakdown.completedMasteryPercent, closeTo(100 / 3, 0.0001));
    expect(breakdown.initialMasteryPercent, closeTo(100 / 3, 0.0001));
    expect(breakdown.overallPercent, closeTo(100 / 3, 0.0001));
    expect(breakdown.remaining, 1);
  });
}
