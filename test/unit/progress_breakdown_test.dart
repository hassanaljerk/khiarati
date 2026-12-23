import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/domain/entities/progress_breakdown.dart';

void main() {
  ProgressBreakdown breakdownOf({
    required int principlePercent,
    required int fullPercent,
  }) {
    return ProgressBreakdown.fromCounts(
      total: 100,
      mastered: fullPercent,
      initialMastery: principlePercent,
    );
  }

  test('combined mastery is the arithmetic average of the two indicators', () {
    const List<(int principle, int full, double combined)> cases =
        <(int, int, double)>[
      (40, 20, 30),
      (60, 80, 70),
      (75, 75, 75),
      (100, 80, 90),
      (100, 100, 100),
    ];
    for (final (int principle, int full, double combined) in cases) {
      final ProgressBreakdown b = breakdownOf(
        principlePercent: principle,
        fullPercent: full,
      );
      expect(b.principleMasteryPercent, principle);
      expect(b.fullMasteryPercent, full);
      expect(b.initialMasteryPercent, principle);
      expect(b.completedMasteryPercent, full);
      expect(b.combinedMasteryPercent, combined);
      expect(b.overallPercent, combined);
      expect(b.combinedMasteryFraction, closeTo(combined / 100, 0.0001));
    }
  });

  test('indicators are independent and never subtract from each other', () {
    // Increasing full mastery leaves principle mastery unchanged.
    final ProgressBreakdown base = breakdownOf(
      principlePercent: 60,
      fullPercent: 20,
    );
    final ProgressBreakdown fullIncreased = breakdownOf(
      principlePercent: 60,
      fullPercent: 80,
    );
    expect(fullIncreased.principleMasteryPercent, base.principleMasteryPercent);
    expect(
        fullIncreased.fullMasteryPercent, greaterThan(base.fullMasteryPercent));

    // Increasing principle mastery leaves full mastery unchanged.
    final ProgressBreakdown principleIncreased = breakdownOf(
      principlePercent: 90,
      fullPercent: 80,
    );
    expect(
      principleIncreased.fullMasteryPercent,
      fullIncreased.fullMasteryPercent,
    );
    expect(
      principleIncreased.principleMasteryPercent,
      greaterThan(fullIncreased.principleMasteryPercent),
    );
  });

  test('both indicators can reach 100% together', () {
    final ProgressBreakdown b = breakdownOf(
      principlePercent: 100,
      fullPercent: 100,
    );
    expect(b.principleMasteryPercent, 100);
    expect(b.fullMasteryPercent, 100);
    expect(b.combinedMasteryPercent, 100);
    expect(b.remaining, 0);
  });

  test('counts are clamped independently against total', () {
    final ProgressBreakdown overlap = ProgressBreakdown.fromCounts(
      total: 5,
      mastered: 4,
      initialMastery: 4,
    );
    expect(overlap.mastered, 4);
    expect(overlap.initialMastery, 4);
    expect(overlap.fullMasteryPercent, 80);
    expect(overlap.principleMasteryPercent, 80);
    expect(overlap.combinedMasteryPercent, 80);

    final ProgressBreakdown overdrawn = ProgressBreakdown.fromCounts(
      total: 5,
      mastered: 99,
      initialMastery: 99,
    );
    expect(overdrawn.mastered, 5);
    expect(overdrawn.initialMastery, 5);
    expect(overdrawn.combinedMasteryPercent, 100);

    final ProgressBreakdown negative = ProgressBreakdown.fromCounts(
      total: -3,
      mastered: -1,
      initialMastery: -2,
    );
    expect(negative, ProgressBreakdown.empty);
  });

  test('an empty bank is safe and reports zero', () {
    const ProgressBreakdown empty = ProgressBreakdown.empty;
    expect(empty.isEmpty, isTrue);
    expect(empty.fullMasteryPercent, 0);
    expect(empty.principleMasteryPercent, 0);
    expect(empty.combinedMasteryPercent, 0);
    expect(empty.remaining, 0);
    expect(empty.overallFraction, 0);

    final ProgressBreakdown fromZero = ProgressBreakdown.fromCounts(
      total: 0,
      mastered: 0,
      initialMastery: 0,
    );
    expect(fromZero, empty);
  });

  test('legacy 45/25 example keeps combined average 35%', () {
    final ProgressBreakdown breakdown = ProgressBreakdown.fromCounts(
      total: 100,
      mastered: 45,
      initialMastery: 25,
    );
    expect(breakdown.fullMasteryPercent, 45);
    expect(breakdown.principleMasteryPercent, 25);
    expect(breakdown.combinedMasteryPercent, 35);
    expect(breakdown.remaining, 55);
    expect(breakdown.fullMasteryFraction, closeTo(0.45, 0.0001));
    expect(breakdown.principleMasteryFraction, closeTo(0.25, 0.0001));
  });

  test('one third each gives one third combined and two remaining unmastered',
      () {
    final ProgressBreakdown breakdown = ProgressBreakdown.fromCounts(
      total: 3,
      mastered: 1,
      initialMastery: 1,
    );
    expect(breakdown.fullMasteryPercent, closeTo(100 / 3, 0.0001));
    expect(breakdown.principleMasteryPercent, closeTo(100 / 3, 0.0001));
    expect(breakdown.combinedMasteryPercent, closeTo(100 / 3, 0.0001));
    expect(breakdown.remaining, 2);
  });
}
