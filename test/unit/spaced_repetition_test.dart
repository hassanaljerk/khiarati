import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/domain/services/spaced_repetition.dart';

void main() {
  const SpacedRepetition schedule = SpacedRepetition();

  test('interval ladder is documented and clamped', () {
    expect(schedule.intervalDaysFor(0), 0);
    expect(schedule.intervalDaysFor(1), 1);
    expect(schedule.intervalDaysFor(2), 3);
    expect(schedule.intervalDaysFor(3), 7);
    expect(schedule.intervalDaysFor(99), 30);
  });

  test('new and incorrect questions are always due', () {
    expect(
      schedule.isDue(
        isMastered: false,
        consecutiveCorrect: 0,
        incorrectAttempts: 0,
        lastAttemptedAt: null,
        now: DateTime(2026, 1, 10),
      ),
      isTrue,
    );
    expect(
      schedule.isDue(
        isMastered: false,
        consecutiveCorrect: 4,
        incorrectAttempts: 1,
        lastAttemptedAt: DateTime(2026, 1, 9),
        now: DateTime(2026, 1, 10),
      ),
      isTrue,
    );
  });

  test('mastered questions are never due', () {
    expect(
      schedule.isDue(
        isMastered: true,
        consecutiveCorrect: 5,
        incorrectAttempts: 0,
        lastAttemptedAt: DateTime(2020, 1, 1),
        now: DateTime(2026, 1, 10),
      ),
      isFalse,
    );
  });

  test('learning questions become due after their interval', () {
    final DateTime last = DateTime(2026, 1, 10);
    expect(
      schedule.isDue(
        isMastered: false,
        consecutiveCorrect: 2,
        incorrectAttempts: 0,
        lastAttemptedAt: last,
        now: DateTime(2026, 1, 12),
      ),
      isFalse,
    );
    expect(
      schedule.isDue(
        isMastered: false,
        consecutiveCorrect: 2,
        incorrectAttempts: 0,
        lastAttemptedAt: last,
        now: DateTime(2026, 1, 13),
      ),
      isTrue,
    );
  });
}
