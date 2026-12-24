import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/features/subjects/subject_style.dart';

void main() {
  test('subject icon choices are expanded and unique', () {
    expect(kSubjectIcons.length, greaterThanOrEqualTo(36));
    final Set<String> keys =
        kSubjectIcons.map((SubjectIconChoice choice) => choice.key).toSet();
    expect(keys.length, kSubjectIcons.length);
  });

  test('mastery colour differs across levels and untested state', () {
    expect(masteryColor(0.0), isNot(masteryColor(1.0)));
    expect(masteryColor(0.25), isNot(masteryColor(0.75)));
    expect(masteryColor(null), isNot(masteryColor(0.5)));
  });
}
