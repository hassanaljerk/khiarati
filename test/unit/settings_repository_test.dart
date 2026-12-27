import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/core/constants/app_constants.dart';
import 'package:khiarati/data/repositories/settings_repository.dart';
import 'package:khiarati/domain/entities/app_preferences.dart';
import 'package:khiarati/domain/entities/app_settings.dart';
import 'package:khiarati/domain/entities/study_mode.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const SettingsRepository repository = SettingsRepository();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('a fresh install shows the welcome tour', () async {
    final AppSettings settings = await repository.load();

    expect(settings.showOnboarding, isTrue);
    expect(settings.masteryThreshold, AppConstants.defaultMasteryThreshold);
    expect(settings.defaultStudyMode, StudyMode.smartRetry);
  });

  for (final StudyMode mode in StudyMode.values) {
    test('persists the ${mode.name} default study mode', () async {
      await repository.save(AppSettings(defaultStudyMode: mode));

      expect((await repository.load()).defaultStudyMode, mode);
    });
  }

  test('invalid saved default mode and threshold fall back safely', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      AppConstants.prefDefaultMode: 'not-a-real-mode',
      AppConstants.prefMasteryThreshold: 99,
    });

    final AppSettings settings = await repository.load();

    expect(settings.defaultStudyMode, StudyMode.smartRetry);
    expect(settings.masteryThreshold, AppConstants.defaultMasteryThreshold);
  });

  test('wrongly typed saved preferences fall back without crashing', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      AppConstants.prefDefaultMode: 42,
      AppConstants.prefMasteryThreshold: 'high',
      AppConstants.prefRandomOrder: 'yes',
    });

    final AppSettings settings = await repository.load();

    expect(settings.defaultStudyMode, StudyMode.smartRetry);
    expect(settings.masteryThreshold, AppConstants.defaultMasteryThreshold);
    expect(settings.randomOrder, isFalse);
  });

  test('accepts only supported mastery thresholds 1 through 5', () async {
    for (final int threshold in <int>[1, 2, 3, 4, 5]) {
      await repository.save(AppSettings(masteryThreshold: threshold));
      expect((await repository.load()).masteryThreshold, threshold);
    }
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    for (final int invalid in <int>[-1, 0, 6, 99]) {
      await repository.save(AppSettings(masteryThreshold: invalid));
      expect(
        prefs.getInt(AppConstants.prefMasteryThreshold),
        AppConstants.defaultMasteryThreshold,
        reason: '$invalid',
      );
      expect(
        (await repository.load()).masteryThreshold,
        AppConstants.defaultMasteryThreshold,
        reason: '$invalid',
      );
    }
  });

  test('missing or unknown study mode values fall back to smartRetry',
      () async {
    expect(StudyMode.fromName(null), StudyMode.smartRetry);
    expect(StudyMode.fromName(''), StudyMode.smartRetry);
    expect(StudyMode.fromName('not-a-real-mode'), StudyMode.smartRetry);
    SharedPreferences.setMockInitialValues(<String, Object>{
      AppConstants.prefDefaultMode: 'not-a-real-mode',
    });
    expect((await repository.load()).defaultStudyMode, StudyMode.smartRetry);
  });

  test('completing the tour is persisted', () async {
    await repository.save(const AppSettings(showOnboarding: false));

    expect((await repository.load()).showOnboarding, isFalse);
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(AppConstants.prefOnboardingDone), isTrue);
  });

  test('other preferences survive while the tour is pending', () async {
    await repository.save(
      const AppSettings(
        language: AppLanguage.english,
        showOnboarding: true,
      ),
    );

    final AppSettings loaded = await repository.load();
    expect(loaded.showOnboarding, isTrue);
    expect(loaded.language, AppLanguage.english);
  });

  test('the developer credit follows the interface language', () {
    expect(AppConstants.developerName('ar'), AppConstants.developerNameAr);
    expect(AppConstants.developerName('en'), AppConstants.developerNameEn);
    expect(AppConstants.developerName('fr'), AppConstants.developerNameEn);
  });
}
