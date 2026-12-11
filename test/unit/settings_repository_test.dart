import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/core/constants/app_constants.dart';
import 'package:khiarati/data/repositories/settings_repository.dart';
import 'package:khiarati/domain/entities/app_preferences.dart';
import 'package:khiarati/domain/entities/app_settings.dart';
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
