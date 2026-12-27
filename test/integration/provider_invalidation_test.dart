import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/app/providers.dart';
import 'package:khiarati/core/constants/app_constants.dart';
import 'package:khiarati/data/database/app_database.dart';
import 'package:khiarati/data/repositories/bank_repository.dart';
import 'package:khiarati/data/repositories/learning_repository.dart';
import 'package:khiarati/data/repositories/question_repository.dart';
import 'package:khiarati/data/repositories/settings_repository.dart';
import 'package:khiarati/data/repositories/study_group_repository.dart';
import 'package:khiarati/domain/entities/app_preferences.dart';
import 'package:khiarati/domain/entities/app_settings.dart';
import 'package:khiarati/domain/entities/bank_overview.dart';
import 'package:khiarati/domain/entities/question.dart';
import 'package:khiarati/domain/entities/question_bank.dart';
import 'package:khiarati/domain/entities/statistics.dart';
import 'package:khiarati/domain/entities/study_group.dart';
import 'package:khiarati/domain/services/import_models.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late Directory dir;
  late AppDatabase database;
  late BankRepository banks;
  late QuestionRepository questions;
  late LearningRepository learning;
  late StudyGroupRepository groups;
  late ProviderContainer container;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('khiarati_invalidation');
    database = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: p.join(dir.path, 'invalidation.db'),
    );
    banks = BankRepository(database);
    questions = QuestionRepository(database);
    learning = LearningRepository(database);
    groups = StudyGroupRepository(database, learning);
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(database),
        bootstrapSettingsProvider.overrideWithValue(const AppSettings()),
      ],
    );
  });

  tearDown(() async {
    container.dispose();
    await database.close();
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  Future<int> addQuestion(int bankId, String externalId, String text) {
    return questions.insert(
      Question(
        bankId: bankId,
        externalId: externalId,
        text: text,
        options: const <QuestionOption>[
          QuestionOption(position: 0, text: 'A'),
          QuestionOption(position: 1, text: 'B'),
        ],
        correctAnswerIndex: 0,
      ),
    );
  }

  test('deleting a bank refreshes every dependent provider', () async {
    final int bankA = await banks.create(const QuestionBank(title: 'Bank A'));
    final int bankB = await banks.create(const QuestionBank(title: 'Bank B'));
    final int questionA = await addQuestion(bankA, 'a1', 'Question A');
    final int questionB = await addQuestion(bankB, 'b1', 'Question B');
    final int groupA =
        await groups.create(StudyGroup(bankId: bankA, name: 'Group A'));
    final int groupB =
        await groups.create(StudyGroup(bankId: bankB, name: 'Group B'));
    await groups.addQuestions(groupA, <int>[questionA]);
    await groups.addQuestions(groupB, <int>[questionB]);
    await learning.recordAnswer(
      questionId: questionA,
      selectedIndex: 0,
      correct: true,
      now: DateTime(2026, 7, 1),
      masteryThreshold: 2,
    );

    // Populate every database-dependent provider before deleting.
    expect(await container.read(banksControllerProvider.future), hasLength(2));
    expect(
        (await container.read(statisticsProvider.future)).global.totalBanks, 2);
    expect((await container.read(bankByIdProvider(bankA).future))!.title,
        'Bank A');
    expect(
      await container.read(bankQuestionsProvider(bankA).future),
      hasLength(1),
    );
    expect((await container.read(studyPlanProvider(bankA).future)).total, 1);
    expect(
      await container.read(groupSummariesProvider(bankA).future),
      hasLength(1),
    );
    expect(
      await container.read(groupQuestionIdsProvider(groupA).future),
      <int>[questionA],
    );
    expect(
      await container.read(importGroupTargetsProvider(null).future),
      hasLength(2),
    );

    await container.read(banksControllerProvider.notifier).deleteBank(bankA);

    final List<BankOverview> remainingBanks =
        await container.read(banksControllerProvider.future);
    expect(remainingBanks, hasLength(1));
    expect(remainingBanks.single.title, 'Bank B');
    expect(await container.read(bankByIdProvider(bankA).future), isNull);
    expect(
      await container.read(bankQuestionsProvider(bankA).future),
      isEmpty,
    );
    expect((await container.read(studyPlanProvider(bankA).future)).total, 0);
    expect(
      await container.read(groupSummariesProvider(bankA).future),
      isEmpty,
    );
    expect(
      await container.read(groupQuestionIdsProvider(groupA).future),
      isEmpty,
    );
    final StatisticsSnapshot statistics =
        await container.read(statisticsProvider.future);
    expect(statistics.global.totalBanks, 1);
    expect(statistics.global.totalQuestions, 1);
    expect(statistics.global.totalAttempts, 0);
    final List<ImportGroupTarget> targets =
        await container.read(importGroupTargetsProvider(null).future);
    expect(targets, hasLength(1));
    expect(targets.single.groupName, 'Group B');
  });

  test('renaming a bank refreshes details, list, statistics and import targets',
      () async {
    final int bankId =
        await banks.create(const QuestionBank(title: 'Old Name'));
    final int questionId = await addQuestion(bankId, 'q1', 'Question');
    final int groupId =
        await groups.create(StudyGroup(bankId: bankId, name: 'Group'));

    expect((await container.read(bankByIdProvider(bankId).future))!.title,
        'Old Name');
    expect((await container.read(banksControllerProvider.future)).single.title,
        'Old Name');
    expect(
      (await container.read(statisticsProvider.future)).banks.single.title,
      'Old Name',
    );
    expect(
      (await container.read(importGroupTargetsProvider(null).future))
          .single
          .bankTitle,
      'Old Name',
    );
    expect(
      await container.read(groupQuestionIdsProvider(groupId).future),
      isEmpty,
    );
    expect(questionId, greaterThan(0));

    await container
        .read(banksControllerProvider.notifier)
        .renameBank(bankId, 'New Name');

    expect((await container.read(bankByIdProvider(bankId).future))!.title,
        'New Name');
    expect((await container.read(banksControllerProvider.future)).single.title,
        'New Name');
    expect(
      (await container.read(statisticsProvider.future)).banks.single.title,
      'New Name',
    );
    expect(
      (await container.read(importGroupTargetsProvider(null).future))
          .single
          .bankTitle,
      'New Name',
    );
  });

  test('settings commits coalesce synchronous updates and persist the latest',
      () async {
    final _ControlledSettingsRepository repository =
        _ControlledSettingsRepository();
    final ProviderContainer settingsContainer = ProviderContainer(
      overrides: [
        bootstrapSettingsProvider.overrideWithValue(const AppSettings()),
        settingsRepositoryProvider.overrideWithValue(repository),
      ],
    );
    addTearDown(settingsContainer.dispose);
    final SettingsController controller =
        settingsContainer.read(settingsControllerProvider.notifier);

    final Future<void> first = controller.setLanguage(AppLanguage.arabic);
    final Future<void> second = controller.setTheme(ThemePreference.dark);
    expect(settingsContainer.read(settingsControllerProvider).language,
        AppLanguage.arabic);
    expect(settingsContainer.read(settingsControllerProvider).theme,
        ThemePreference.dark);

    await Future<void>.delayed(Duration.zero);
    expect(repository.saved, hasLength(1));
    expect(repository.saved.single.language, AppLanguage.arabic);
    expect(repository.saved.single.theme, ThemePreference.dark);

    repository.gates.single.complete();
    await Future.wait<void>(<Future<void>>[first, second]);
    expect(repository.saved, hasLength(1));
  });

  test('an in-flight older settings save cannot overwrite a newer state',
      () async {
    final _ControlledSettingsRepository repository =
        _ControlledSettingsRepository();
    final ProviderContainer settingsContainer = ProviderContainer(
      overrides: [
        bootstrapSettingsProvider.overrideWithValue(const AppSettings()),
        settingsRepositoryProvider.overrideWithValue(repository),
      ],
    );
    addTearDown(settingsContainer.dispose);
    final SettingsController controller =
        settingsContainer.read(settingsControllerProvider.notifier);

    final Future<void> first = controller.setLanguage(AppLanguage.arabic);
    await Future<void>.delayed(Duration.zero);
    expect(repository.saved, hasLength(1));
    expect(repository.saved.single.theme, ThemePreference.system);

    final Future<void> second = controller.setTheme(ThemePreference.dark);
    await Future<void>.delayed(Duration.zero);
    expect(repository.saved, hasLength(1));

    repository.gates[0].complete();
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(repository.saved, hasLength(2));
    expect(repository.saved[1].language, AppLanguage.arabic);
    expect(repository.saved[1].theme, ThemePreference.dark);

    repository.gates[1].complete();
    await Future.wait<void>(<Future<void>>[first, second]);
    expect(settingsContainer.read(settingsControllerProvider).language,
        AppLanguage.arabic);
    expect(settingsContainer.read(settingsControllerProvider).theme,
        ThemePreference.dark);
  });

  test('threshold changes reevaluate mastery and refresh providers', () async {
    final int bankId = await banks.create(
      const QuestionBank(title: 'Mastery Bank'),
    );
    final int q1 = await addQuestion(bankId, 'q1', 'Question 1');
    final DateTime firstAt = DateTime(2026, 1, 1, 10);
    await learning.recordAnswer(
      questionId: q1,
      selectedIndex: 0,
      correct: true,
      now: firstAt,
      masteryThreshold: 2,
    );
    final _RecordingSettingsRepository settingsRepository =
        _RecordingSettingsRepository();
    final ProviderContainer settingsContainer = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(database),
        bootstrapSettingsProvider.overrideWithValue(const AppSettings()),
        settingsRepositoryProvider.overrideWithValue(settingsRepository),
      ],
    );
    addTearDown(settingsContainer.dispose);

    var overview =
        (await settingsContainer.read(banksControllerProvider.future)).single;
    expect(overview.masteredQuestions, 0);
    expect(overview.initialMasteryQuestions, 1);

    final SettingsController controller =
        settingsContainer.read(settingsControllerProvider.notifier);
    await controller.setMasteryThreshold(1);
    expect(
      settingsContainer.read(settingsControllerProvider).masteryThreshold,
      1,
    );
    expect(settingsRepository.saved.last.masteryThreshold, 1);
    var q1Stats = await learning.statsForQuestion(q1);
    expect(q1Stats!.isMastered, isTrue);
    expect(q1Stats.correctAttempts, 1);
    expect(q1Stats.totalAttempts, 1);
    expect(q1Stats.firstAttemptedAt, firstAt);
    expect(q1Stats.lastAttemptedAt, firstAt);
    expect(await learning.attemptsForQuestion(q1), hasLength(1));
    overview =
        (await settingsContainer.read(banksControllerProvider.future)).single;
    expect(overview.masteredQuestions, 1);
    expect(overview.initialMasteryQuestions, 1);
    expect(
      (await settingsContainer.read(statisticsProvider.future))
          .global
          .masteredQuestions,
      1,
    );

    await controller.setMasteryThreshold(5);
    expect(
      settingsContainer.read(settingsControllerProvider).masteryThreshold,
      5,
    );
    expect(settingsRepository.saved.last.masteryThreshold, 5);
    q1Stats = await learning.statsForQuestion(q1);
    expect(q1Stats!.isMastered, isFalse);
    expect(q1Stats.correctAttempts, 1);
    expect(q1Stats.totalAttempts, 1);
    expect(q1Stats.firstAttemptedAt, firstAt);
    expect(q1Stats.lastAttemptedAt, firstAt);
    overview =
        (await settingsContainer.read(banksControllerProvider.future)).single;
    expect(overview.masteredQuestions, 0);
    expect(overview.initialMasteryQuestions, 1);

    final int q2 = await addQuestion(bankId, 'q2', 'Question 2');
    for (int day = 2; day <= 3; day++) {
      await learning.recordAnswer(
        questionId: q2,
        selectedIndex: 0,
        correct: true,
        now: DateTime(2026, 1, day),
        masteryThreshold: 5,
      );
    }
    expect((await learning.statsForQuestion(q2))!.isMastered, isFalse);

    await controller.setMasteryThreshold(6);
    expect(
      settingsContainer.read(settingsControllerProvider).masteryThreshold,
      AppConstants.defaultMasteryThreshold,
    );
    expect(
      settingsRepository.saved.last.masteryThreshold,
      AppConstants.defaultMasteryThreshold,
    );
    expect((await learning.statsForQuestion(q2))!.isMastered, isTrue);
    expect((await learning.statsForQuestion(q1))!.isMastered, isFalse);
    overview =
        (await settingsContainer.read(banksControllerProvider.future)).single;
    expect(overview.masteredQuestions, 1);
    expect(overview.initialMasteryQuestions, 2);

    await controller.setMasteryThreshold(0);
    expect(
      settingsContainer.read(settingsControllerProvider).masteryThreshold,
      AppConstants.defaultMasteryThreshold,
    );
    expect(
      settingsRepository.saved.last.masteryThreshold,
      AppConstants.defaultMasteryThreshold,
    );

    await controller.adoptSettings(const AppSettings(masteryThreshold: 99));
    expect(
      settingsContainer.read(settingsControllerProvider).masteryThreshold,
      AppConstants.defaultMasteryThreshold,
    );
    expect(
      settingsRepository.saved.last.masteryThreshold,
      AppConstants.defaultMasteryThreshold,
    );
    expect(
      settingsRepository.saved.every(
        (AppSettings settings) =>
            AppConstants.isValidMasteryThreshold(settings.masteryThreshold),
      ),
      isTrue,
    );
  });

  test('failed latest settings save restores the last persisted state',
      () async {
    final _ControlledSettingsRepository repository =
        _ControlledSettingsRepository();
    final ProviderContainer settingsContainer = ProviderContainer(
      overrides: [
        bootstrapSettingsProvider.overrideWithValue(const AppSettings()),
        settingsRepositoryProvider.overrideWithValue(repository),
      ],
    );
    addTearDown(settingsContainer.dispose);
    final SettingsController controller =
        settingsContainer.read(settingsControllerProvider.notifier);

    repository.failNextSave = true;
    final Future<void> pending = controller.setTheme(ThemePreference.dark);
    expect(settingsContainer.read(settingsControllerProvider).theme,
        ThemePreference.dark);
    await Future<void>.delayed(Duration.zero);
    expect(repository.saved, hasLength(1));
    repository.gates.single.complete();
    await expectLater(pending, throwsA(isA<StateError>()));
    expect(settingsContainer.read(settingsControllerProvider).theme,
        ThemePreference.system);
  });

  test('disposing settings provider while a save is pending is safe', () async {
    final _ControlledSettingsRepository repository =
        _ControlledSettingsRepository();
    final ProviderContainer settingsContainer = ProviderContainer(
      overrides: [
        bootstrapSettingsProvider.overrideWithValue(const AppSettings()),
        settingsRepositoryProvider.overrideWithValue(repository),
      ],
    );
    bool disposed = false;
    addTearDown(() {
      if (!disposed) settingsContainer.dispose();
    });
    final SettingsController controller =
        settingsContainer.read(settingsControllerProvider.notifier);

    final Future<void> pending = controller.setTheme(ThemePreference.dark);
    await Future<void>.delayed(Duration.zero);
    expect(repository.gates, hasLength(1));
    settingsContainer.dispose();
    disposed = true;
    repository.gates.single.complete();
    await pending;
    expect(repository.saved, hasLength(1));
  });
}

class _RecordingSettingsRepository extends SettingsRepository {
  final List<AppSettings> saved = <AppSettings>[];

  @override
  Future<void> save(AppSettings settings) async {
    saved.add(settings);
  }
}

class _ControlledSettingsRepository extends SettingsRepository {
  final List<AppSettings> saved = <AppSettings>[];
  final List<Completer<void>> gates = <Completer<void>>[];
  bool failNextSave = false;

  @override
  Future<void> save(AppSettings settings) async {
    saved.add(settings);
    final Completer<void> gate = Completer<void>();
    gates.add(gate);
    await gate.future;
    if (failNextSave) {
      failNextSave = false;
      throw StateError('settings save failed');
    }
  }
}
