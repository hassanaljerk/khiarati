import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants/app_constants.dart';
import '../data/database/app_database.dart';
import '../data/repositories/bank_repository.dart';
import '../data/repositories/learning_repository.dart';
import '../data/repositories/question_repository.dart';
import '../data/repositories/settings_repository.dart';
import '../data/repositories/statistics_repository.dart';
import '../data/repositories/study_group_repository.dart';
import '../data/services/backup_service.dart';
import '../data/services/import_service.dart';
import '../domain/entities/app_preferences.dart';
import '../domain/entities/app_settings.dart';
import '../domain/entities/bank_overview.dart';
import '../domain/entities/group_summary.dart';
import '../domain/entities/question.dart';
import '../domain/entities/question_bank.dart';
import '../domain/entities/statistics.dart';
import '../domain/entities/study_group.dart';
import '../domain/entities/study_mode.dart';
import '../domain/entities/study_plan.dart';
import '../domain/services/import_models.dart';
import '../domain/services/import_parser.dart';
import '../domain/services/option_shuffler.dart';
import '../domain/services/question_selector.dart';

/// Overridden in `main()` with the opened database. Throwing keeps a missing
/// override loud instead of silently creating a second connection.
final Provider<AppDatabase> appDatabaseProvider = Provider<AppDatabase>(
  (Ref ref) =>
      throw UnimplementedError('appDatabaseProvider must be overridden'),
);

/// Overridden in `main()` with the settings loaded before the first frame, so
/// the app does not flash the wrong theme or language.
final Provider<AppSettings> bootstrapSettingsProvider = Provider<AppSettings>(
  (Ref ref) => const AppSettings(),
);

final Provider<SettingsRepository> settingsRepositoryProvider =
    Provider<SettingsRepository>((Ref ref) => const SettingsRepository());

final Provider<BankRepository> bankRepositoryProvider =
    Provider<BankRepository>(
  (Ref ref) => BankRepository(ref.watch(appDatabaseProvider)),
);

final Provider<QuestionRepository> questionRepositoryProvider =
    Provider<QuestionRepository>(
  (Ref ref) => QuestionRepository(ref.watch(appDatabaseProvider)),
);

final Provider<LearningRepository> learningRepositoryProvider =
    Provider<LearningRepository>(
  (Ref ref) => LearningRepository(ref.watch(appDatabaseProvider)),
);

final Provider<StatisticsRepository> statisticsRepositoryProvider =
    Provider<StatisticsRepository>(
  (Ref ref) => StatisticsRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(bankRepositoryProvider),
  ),
);

final Provider<StudyGroupRepository> studyGroupRepositoryProvider =
    Provider<StudyGroupRepository>(
  (Ref ref) => StudyGroupRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(learningRepositoryProvider),
  ),
);

final Provider<ImportService> importServiceProvider = Provider<ImportService>(
  (Ref ref) => ImportService(
    ref.watch(appDatabaseProvider),
    ref.watch(bankRepositoryProvider),
    ref.watch(questionRepositoryProvider),
    ref.watch(studyGroupRepositoryProvider),
  ),
);

/// Existing study groups offered as import destinations. Pass a bank id to
/// restrict the list to that bank, or null to list groups across all banks.
final importGroupTargetsProvider =
    FutureProvider.family<List<ImportGroupTarget>, int?>(
  (Ref ref, int? bankId) =>
      ref.watch(studyGroupRepositoryProvider).importTargets(bankId: bankId),
);

final Provider<BackupService> backupServiceProvider = Provider<BackupService>(
  (Ref ref) => BackupService(ref.watch(appDatabaseProvider)),
);

final Provider<ImportParser> importParserProvider = Provider<ImportParser>(
  (Ref ref) => const ImportParser(),
);

final Provider<QuestionSelector> questionSelectorProvider =
    Provider<QuestionSelector>((Ref ref) => const QuestionSelector());

final Provider<OptionShuffler> optionShufflerProvider =
    Provider<OptionShuffler>((Ref ref) => const OptionShuffler());

// ---------------------------------------------------------------------------
// Settings
// ---------------------------------------------------------------------------
final NotifierProvider<SettingsController, AppSettings>
    settingsControllerProvider =
    NotifierProvider<SettingsController, AppSettings>(
  SettingsController.new,
);

class SettingsController extends Notifier<AppSettings> {
  @override
  AppSettings build() => ref.watch(bootstrapSettingsProvider);

  Future<void> _commit(
    AppSettings next, {
    bool reevaluateMastery = false,
  }) async {
    state = next;
    await ref.read(settingsRepositoryProvider).save(next);
    if (reevaluateMastery) {
      await ref
          .read(learningRepositoryProvider)
          .reevaluateMastery(next.masteryThreshold);
      ref.invalidate(banksControllerProvider);
      ref.invalidate(statisticsProvider);
      ref.invalidate(studyPlanProvider);
      ref.invalidate(groupSummariesProvider);
    }
  }

  Future<void> setLanguage(AppLanguage language) =>
      _commit(state.copyWith(language: language));

  Future<void> setTheme(ThemePreference theme) =>
      _commit(state.copyWith(theme: theme));

  Future<void> setMasteryThreshold(int threshold) => _commit(
        state.copyWith(
          masteryThreshold:
              AppConstants.masteryThresholdOptions.contains(threshold)
                  ? threshold
                  : AppConstants.defaultMasteryThreshold,
        ),
        reevaluateMastery: true,
      );

  Future<void> setDefaultStudyMode(StudyMode mode) =>
      _commit(state.copyWith(defaultStudyMode: mode));

  Future<void> setRandomOrder(bool value) =>
      _commit(state.copyWith(randomOrder: value));

  /// Marks the welcome tour as seen so it does not reopen on the next launch.
  Future<void> completeOnboarding() =>
      _commit(state.copyWith(showOnboarding: false));

  /// Resets learning preferences to their defaults while keeping the chosen
  /// interface language and theme. Used by "reset all data".
  Future<void> resetLearningPreferences() =>
      _commit(AppSettings(language: state.language, theme: state.theme));
}

// ---------------------------------------------------------------------------
// Banks
// ---------------------------------------------------------------------------
final AsyncNotifierProvider<BanksController, List<BankOverview>>
    banksControllerProvider =
    AsyncNotifierProvider<BanksController, List<BankOverview>>(
  BanksController.new,
);

class BanksController extends AsyncNotifier<List<BankOverview>> {
  @override
  Future<List<BankOverview>> build() {
    return ref.watch(bankRepositoryProvider).overviews();
  }

  /// Creates an empty bank and refreshes the list.
  Future<int> createBank(
    String title, {
    String description = '',
    String language = 'en',
  }) async {
    final int id = await ref.read(bankRepositoryProvider).create(
          QuestionBank(
            title: title,
            description: description,
            language: language,
          ),
        );
    ref.invalidateSelf();
    ref.invalidate(statisticsProvider);
    return id;
  }

  Future<void> renameBank(int id, String title) async {
    await ref.read(bankRepositoryProvider).rename(id, title);
    ref.invalidateSelf();
    ref.invalidate(statisticsProvider);
    ref.invalidate(bankByIdProvider(id));
    ref.invalidate(importGroupTargetsProvider);
  }

  Future<void> deleteBank(int id) async {
    final List<StudyGroup> deletedGroups =
        await ref.read(studyGroupRepositoryProvider).forBank(id);
    await ref.read(bankRepositoryProvider).delete(id);
    ref.invalidateSelf();
    ref.invalidate(statisticsProvider);
    ref.invalidate(bankByIdProvider(id));
    ref.invalidate(bankQuestionsProvider(id));
    ref.invalidate(studyPlanProvider(id));
    ref.invalidate(groupSummariesProvider(id));
    for (final StudyGroup group in deletedGroups) {
      if (group.id != null) {
        ref.invalidate(groupQuestionIdsProvider(group.id!));
      }
    }
    ref.invalidate(importGroupTargetsProvider);
  }

  /// Called after a study session so mastery counts on the home and bank lists
  /// reflect the new history.
  void refresh() {
    ref.invalidateSelf();
    ref.invalidate(statisticsProvider);
  }
}

// ---------------------------------------------------------------------------
// Statistics / home summary
// ---------------------------------------------------------------------------
final FutureProvider<StatisticsSnapshot> statisticsProvider =
    FutureProvider<StatisticsSnapshot>((Ref ref) {
  return ref.watch(statisticsRepositoryProvider).snapshot();
});

/// A single bank's questions, including options (used by the quiz loader).
final bankQuestionsProvider = FutureProvider.family<List<Question>, int>(
  (Ref ref, int bankId) =>
      ref.watch(questionRepositoryProvider).getByBank(bankId),
);

/// The full bank row for headers and app bars.
final bankByIdProvider = FutureProvider.family<QuestionBank?, int>(
  (Ref ref, int bankId) => ref.watch(bankRepositoryProvider).getById(bankId),
);

/// A bank's questions, histories and per-mode counts, loaded together.
final studyPlanProvider = FutureProvider.family<StudyPlan, int>((
  Ref ref,
  int bankId,
) async {
  final List<Question> questions =
      await ref.watch(questionRepositoryProvider).getByBank(bankId);
  final stats =
      await ref.watch(learningRepositoryProvider).statsForBank(bankId);
  final QuestionSelector selector = ref.watch(questionSelectorProvider);
  final Map<StudyMode, int> counts = <StudyMode, int>{
    for (final StudyMode mode in StudyMode.values)
      mode: selector
          .select(questions: questions, statsByQuestionId: stats, mode: mode)
          .length,
  };
  return StudyPlan(
    questions: questions,
    statsByQuestionId: stats,
    counts: counts,
  );
});

/// Study groups for a bank, with live per-group counts derived from the shared
/// question history.
final groupSummariesProvider = FutureProvider.family<List<GroupSummary>, int>(
  (Ref ref, int bankId) =>
      ref.watch(studyGroupRepositoryProvider).summariesForBank(bankId),
);

/// The question ids currently in one group, in group order.
final groupQuestionIdsProvider = FutureProvider.family<List<int>, int>(
  (Ref ref, int groupId) =>
      ref.watch(studyGroupRepositoryProvider).questionIds(groupId),
);

// ---------------------------------------------------------------------------
// Database-dependent provider invalidation
// ---------------------------------------------------------------------------
//
// Dependency map:
//  * banksControllerProvider -> banks + questions + question_stats
//  * statisticsProvider      -> banks + questions + question_stats + attempts
//  * bankByIdProvider        -> banks
//  * bankQuestionsProvider   -> questions + options
//  * studyPlanProvider       -> questions + options + question_stats
//  * groupSummariesProvider  -> study_groups + group_questions + question_stats
//  * groupQuestionIdsProvider -> group_questions
//  * importGroupTargetsProvider -> study_groups + banks
//
// Call these only after the database mutation has completed successfully.

extension DatabaseInvalidationOnWidgetRef on WidgetRef {
  void invalidateAllDatabaseProviders() {
    invalidate(banksControllerProvider);
    invalidate(statisticsProvider);
    invalidate(bankQuestionsProvider);
    invalidate(bankByIdProvider);
    invalidate(studyPlanProvider);
    invalidate(groupSummariesProvider);
    invalidate(groupQuestionIdsProvider);
    invalidate(importGroupTargetsProvider);
  }

  void invalidateBankContentProviders(int bankId) {
    invalidate(banksControllerProvider);
    invalidate(statisticsProvider);
    invalidate(bankQuestionsProvider(bankId));
    invalidate(bankByIdProvider(bankId));
    invalidate(studyPlanProvider(bankId));
    invalidate(groupSummariesProvider(bankId));
  }

  void invalidateLearningProgressProviders(int bankId) {
    invalidate(banksControllerProvider);
    invalidate(statisticsProvider);
    invalidate(studyPlanProvider(bankId));
    invalidate(groupSummariesProvider(bankId));
  }
}

extension DatabaseInvalidationOnRef on Ref {
  void invalidateAllDatabaseProviders() {
    invalidate(banksControllerProvider);
    invalidate(statisticsProvider);
    invalidate(bankQuestionsProvider);
    invalidate(bankByIdProvider);
    invalidate(studyPlanProvider);
    invalidate(groupSummariesProvider);
    invalidate(groupQuestionIdsProvider);
    invalidate(importGroupTargetsProvider);
  }

  void invalidateBankContentProviders(int bankId) {
    invalidate(banksControllerProvider);
    invalidate(statisticsProvider);
    invalidate(bankQuestionsProvider(bankId));
    invalidate(bankByIdProvider(bankId));
    invalidate(studyPlanProvider(bankId));
    invalidate(groupSummariesProvider(bankId));
  }

  void invalidateLearningProgressProviders(int bankId) {
    invalidate(banksControllerProvider);
    invalidate(statisticsProvider);
    invalidate(studyPlanProvider(bankId));
    invalidate(groupSummariesProvider(bankId));
  }
}
