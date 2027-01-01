import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../core/constants/app_constants.dart';
import '../data/database/app_database.dart';
import '../data/repositories/ai_generation_operation_repository.dart';
import '../data/repositories/ai_settings_repository.dart';
import '../data/repositories/bank_repository.dart';
import '../data/repositories/curriculum_repository.dart';
import '../data/repositories/exam_repository.dart';
import '../data/repositories/flashcard_repository.dart';
import '../data/repositories/learning_repository.dart';
import '../data/repositories/question_repository.dart';
import '../data/repositories/settings_repository.dart';
import '../data/repositories/statistics_repository.dart';
import '../data/repositories/study_group_repository.dart';
import '../data/repositories/study_tools_repository.dart';
import '../data/repositories/term_repository.dart';
import '../data/services/ai_generation_service.dart';
import '../data/services/ai_service.dart';
import '../data/services/backup_service.dart';
import '../data/services/bank_transfer_service.dart';
import '../data/services/import_service.dart';
import '../data/services/material_import_service.dart';
import '../data/services/question_deletion_service.dart';
import '../data/services/source_text_extraction_service.dart';
import '../data/services/source_text_store.dart';
import '../domain/entities/ai_config.dart';
import '../domain/entities/ai_generation_operation.dart';
import '../domain/entities/ai_question_type.dart';
import '../domain/entities/material.dart';
import '../domain/entities/app_preferences.dart';
import '../domain/entities/app_settings.dart';
import '../domain/entities/bank_overview.dart';
import '../domain/entities/curriculum.dart';
import '../domain/entities/daily_review.dart';
import '../domain/entities/exam_record.dart';
import '../domain/entities/flashcard.dart';
import '../domain/entities/group_summary.dart';
import '../domain/entities/note.dart';
import '../domain/services/spaced_repetition.dart';
import '../domain/entities/question.dart';
import '../domain/entities/question_bank.dart';
import '../domain/entities/question_stats.dart';
import '../domain/entities/statistics.dart';
import '../domain/entities/study_mode.dart';
import '../domain/entities/study_plan.dart';
import '../domain/entities/term.dart';
import '../domain/services/ai_generated_questions_parser.dart';
import '../domain/services/ai_prompt_engine.dart';
import '../domain/services/generated_questions_parser.dart';
import '../domain/services/question_deduplicator.dart';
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

/// Overridden in `main()` after checking secure storage and the one-time setup
/// preference. Defaults to false so widget tests keep rendering the shell.
final Provider<bool> bootstrapNeedsKeySetupProvider = Provider<bool>(
  (Ref ref) => false,
);

final NotifierProvider<KeySetupController, bool> keySetupRequiredProvider =
    NotifierProvider<KeySetupController, bool>(KeySetupController.new);

/// Tracks whether the one-time first-launch Gemini key screen is still due.
class KeySetupController extends Notifier<bool> {
  @override
  bool build() => ref.watch(bootstrapNeedsKeySetupProvider);

  Future<void> complete() async {
    await ref.read(aiSettingsRepositoryProvider).markKeySetupDone();
    state = false;
  }

  void requireSetup() {
    state = true;
  }
}

final Provider<AiSettingsRepository> aiSettingsRepositoryProvider =
    Provider<AiSettingsRepository>((Ref ref) => AiSettingsRepository());

/// Non-secret AI provider/model settings.
final aiConfigProvider = FutureProvider<AiConfig>(
  (Ref ref) => ref.watch(aiSettingsRepositoryProvider).loadConfig(),
);

/// The API key for one provider, stored in flutter_secure_storage per device
/// user. Never written to shared preferences, the database or source code.
final aiApiKeyProvider = FutureProvider.family<String?, AiProviderKind>(
  (Ref ref, AiProviderKind provider) =>
      ref.watch(aiSettingsRepositoryProvider).readApiKey(provider),
);

final Provider<AiService> aiServiceProvider =
    Provider<AiService>((Ref ref) => AiService());

final Provider<AiGenerationOperationRepository>
    aiGenerationOperationRepositoryProvider =
    Provider<AiGenerationOperationRepository>(
  (Ref ref) => AiGenerationOperationRepository(ref.watch(appDatabaseProvider)),
);

final Provider<SourceTextExtractionService>
    sourceTextExtractionServiceProvider =
    Provider<SourceTextExtractionService>((Ref ref) {
  final String dbPath = ref.watch(appDatabaseProvider).db.path;
  return SourceTextExtractionService(
    ai: ref.watch(aiServiceProvider),
    store: SourceTextStore(
      directory: p.join(p.dirname(dbPath), 'ai_source_text'),
    ),
    banks: ref.watch(bankRepositoryProvider),
  );
});

final Provider<AiGenerationService> aiGenerationServiceProvider =
    Provider<AiGenerationService>(
  (Ref ref) => AiGenerationService(
    database: ref.watch(appDatabaseProvider),
    banks: ref.watch(bankRepositoryProvider),
    questions: ref.watch(questionRepositoryProvider),
    operations: ref.watch(aiGenerationOperationRepositoryProvider),
    ai: ref.watch(aiServiceProvider),
    promptEngine: const AiPromptEngine(),
    parser: const AiGeneratedQuestionsParser(),
    deduplicator: const QuestionDeduplicator(),
  ),
);

final Provider<AiGeneratedQuestionsParser> aiGeneratedQuestionsParserProvider =
    Provider<AiGeneratedQuestionsParser>(
  (Ref ref) => const AiGeneratedQuestionsParser(),
);

final Provider<AiPromptEngine> aiPromptEngineProvider =
    Provider<AiPromptEngine>((Ref ref) => const AiPromptEngine());

final FutureProvider<List<MaterialOverview>> materialsProvider =
    FutureProvider<List<MaterialOverview>>(
  (Ref ref) => ref.watch(bankRepositoryProvider).materials(),
);

/// All study sources that belong to one subject (material).
final sourcesProvider = FutureProvider.family<List<SubjectSource>, int>(
  (Ref ref, int materialId) =>
      ref.watch(bankRepositoryProvider).sourcesForMaterial(materialId),
);

/// Aggregate answer totals for one subject (material).
final materialTotalsProvider =
    FutureProvider.family<GlobalStatistics, int>((Ref ref, int materialId) {
  return ref.watch(statisticsRepositoryProvider).materialTotals(materialId);
});

final materialBanksProvider = FutureProvider.family<List<BankOverview>, int>(
  (Ref ref, int materialId) =>
      ref.watch(bankRepositoryProvider).overviews(materialId: materialId),
);

final FutureProvider<List<AiGenerationOperation>>
    incompleteAiOperationsProvider =
    FutureProvider<List<AiGenerationOperation>>((Ref ref) {
  final AiGenerationOperationRepository repository =
      ref.watch(aiGenerationOperationRepositoryProvider);
  return repository.markStaleRunningAsFailed(now: DateTime.now()).then(
        (_) => repository.incomplete(),
      );
});

/// Latest persisted generation operation for one bank, used for the optional
/// resume card inside the bank itself (the bank always opens directly).
final latestBankGenerationOperationProvider =
    FutureProvider.family<AiGenerationOperation?, int>(
  (Ref ref, int bankId) =>
      ref.watch(aiGenerationOperationRepositoryProvider).latestForBank(bankId),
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

final Provider<CurriculumRepository> curriculumRepositoryProvider =
    Provider<CurriculumRepository>(
  (Ref ref) => CurriculumRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(questionRepositoryProvider),
    ref.watch(learningRepositoryProvider),
  ),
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

final Provider<FlashcardRepository> flashcardRepositoryProvider =
    Provider<FlashcardRepository>(
  (Ref ref) => FlashcardRepository(ref.watch(appDatabaseProvider)),
);

final Provider<ExamRepository> examRepositoryProvider =
    Provider<ExamRepository>(
  (Ref ref) => ExamRepository(ref.watch(appDatabaseProvider)),
);

final Provider<StudyToolsRepository> studyToolsRepositoryProvider =
    Provider<StudyToolsRepository>(
  (Ref ref) => StudyToolsRepository(ref.watch(appDatabaseProvider)),
);

final Provider<TermRepository> termRepositoryProvider =
    Provider<TermRepository>(
  (Ref ref) => TermRepository(ref.watch(appDatabaseProvider)),
);

final Provider<ImportService> importServiceProvider = Provider<ImportService>(
  (Ref ref) => ImportService(
    ref.watch(appDatabaseProvider),
    ref.watch(bankRepositoryProvider),
    ref.watch(questionRepositoryProvider),
    ref.watch(studyGroupRepositoryProvider),
    curriculum: ref.watch(curriculumRepositoryProvider),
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
  (Ref ref) => BackupService(
    ref.watch(appDatabaseProvider),
    settings: ref.watch(settingsRepositoryProvider),
  ),
);

final Provider<QuestionDeletionService> questionDeletionServiceProvider =
    Provider<QuestionDeletionService>(
  (Ref ref) => QuestionDeletionService(
    ref.watch(bankRepositoryProvider),
    ref.watch(questionRepositoryProvider),
  ),
);

final Provider<BankTransferService> bankTransferServiceProvider =
    Provider<BankTransferService>(
  (Ref ref) => BankTransferService(
    banks: ref.watch(bankRepositoryProvider),
    questions: ref.watch(questionRepositoryProvider),
    curriculum: ref.watch(curriculumRepositoryProvider),
    terms: ref.watch(termRepositoryProvider),
  ),
);

final Provider<MaterialImportService> materialImportServiceProvider =
    Provider<MaterialImportService>(
  (Ref ref) => MaterialImportService(
    ai: ref.watch(aiServiceProvider),
    transfer: ref.watch(bankTransferServiceProvider),
  ),
);

final Provider<ImportParser> importParserProvider = Provider<ImportParser>(
  (Ref ref) => const ImportParser(),
);

final Provider<GeneratedQuestionsParser> generatedQuestionsParserProvider =
    Provider<GeneratedQuestionsParser>(
  (Ref ref) => const GeneratedQuestionsParser(),
);

final Provider<QuestionSelector> questionSelectorProvider =
    Provider<QuestionSelector>((Ref ref) => const QuestionSelector());

final Provider<SpacedRepetition> spacedRepetitionProvider =
    Provider<SpacedRepetition>((Ref ref) => const SpacedRepetition());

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
  bool _disposed = false;
  bool _draining = false;
  bool _masteryReevaluationPending = false;
  AppSettings _lastPersisted = const AppSettings();
  AppSettings _latestSettings = const AppSettings();
  SettingsRepository? _settingsRepository;
  LearningRepository? _learningRepository;
  final List<Completer<void>> _pendingWaiters = <Completer<void>>[];

  @override
  AppSettings build() {
    final AppSettings raw = ref.watch(bootstrapSettingsProvider);
    final AppSettings initial = raw.copyWith(
      masteryThreshold:
          AppConstants.normalizeMasteryThreshold(raw.masteryThreshold),
    );
    _disposed = false;
    _draining = false;
    _masteryReevaluationPending = false;
    _lastPersisted = initial;
    _latestSettings = initial;
    _settingsRepository = null;
    _learningRepository = null;
    _pendingWaiters.clear();
    ref.onDispose(() {
      _disposed = true;
    });
    return initial;
  }

  Future<void> _commit(
    AppSettings next, {
    bool reevaluateMastery = false,
  }) {
    if (_disposed) {
      return Future<void>.error(StateError('SettingsController disposed'));
    }
    _settingsRepository ??= ref.read(settingsRepositoryProvider);
    if (reevaluateMastery && _learningRepository == null) {
      _learningRepository = ref.read(learningRepositoryProvider);
    }
    final AppSettings normalized = next.copyWith(
      masteryThreshold:
          AppConstants.normalizeMasteryThreshold(next.masteryThreshold),
    );
    state = normalized;
    _latestSettings = normalized;
    if (reevaluateMastery) _masteryReevaluationPending = true;
    final Completer<void> waiter = Completer<void>();
    _pendingWaiters.add(waiter);
    if (!_draining) {
      _draining = true;
      Future<void>.microtask(_drain);
    }
    return waiter.future;
  }

  /// Coalesces synchronous updates and serializes persistence so an older
  /// asynchronous save can never overwrite a newer settings snapshot.
  Future<void> _drain() async {
    try {
      while (_pendingWaiters.isNotEmpty) {
        final List<Completer<void>> waiters =
            List<Completer<void>>.of(_pendingWaiters);
        _pendingWaiters.clear();
        final AppSettings snapshot = _latestSettings;
        final bool reevaluate = _masteryReevaluationPending;
        _masteryReevaluationPending = false;
        final SettingsRepository repository = _settingsRepository!;
        final LearningRepository? learning =
            reevaluate ? _learningRepository : null;
        try {
          await repository.save(snapshot);
          _lastPersisted = snapshot;
          if (reevaluate && learning != null) {
            await learning.reevaluateMastery(snapshot.masteryThreshold);
          }
          if (!_disposed && reevaluate) {
            ref.invalidateLibraryCaches();
          }
          for (final Completer<void> waiter in waiters) {
            if (!waiter.isCompleted) waiter.complete();
          }
        } catch (error, stackTrace) {
          // Keep a newer optimistic state if another update arrived while this
          // save was running; otherwise roll back to the last persisted state.
          if (!_disposed && _pendingWaiters.isEmpty) {
            state = _lastPersisted;
          }
          if (reevaluate) _masteryReevaluationPending = true;
          for (final Completer<void> waiter in waiters) {
            if (!waiter.isCompleted) {
              waiter.completeError(error, stackTrace);
            }
          }
        }
      }
    } finally {
      _draining = false;
    }
  }

  Future<void> setLanguage(AppLanguage language) =>
      _commit(state.copyWith(language: language));

  Future<void> setTheme(ThemePreference theme) =>
      _commit(state.copyWith(theme: theme));

  Future<void> setMasteryThreshold(int threshold) => _commit(
        state.copyWith(
          masteryThreshold: AppConstants.normalizeMasteryThreshold(threshold),
        ),
        reevaluateMastery: true,
      );

  Future<void> setDefaultStudyMode(StudyMode mode) =>
      _commit(state.copyWith(defaultStudyMode: mode));

  Future<void> setRandomOrder(bool value) =>
      _commit(state.copyWith(randomOrder: value));

  /// Applies non-secret preferences restored from a backup while keeping the
  /// current onboarding flag.
  Future<void> adoptSettings(AppSettings restored) => _commit(
        restored.copyWith(showOnboarding: state.showOnboarding),
        reevaluateMastery: true,
      );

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
    int? materialId,
    AiQuestionType questionType = AiQuestionType.multipleChoice,
    String resourceKind = 'questions',
  }) async {
    final int id = await ref.read(bankRepositoryProvider).create(
          QuestionBank(
            title: title,
            description: description,
            language: language,
            materialId: materialId,
            questionType: questionType,
            resourceKind: resourceKind,
          ),
        );
    ref.invalidateSelf();
    ref.invalidateLibraryCaches(includeBanksController: false);
    return id;
  }

  Future<void> renameBank(int id, String title) async {
    await ref.read(bankRepositoryProvider).rename(id, title);
    ref.invalidateSelf();
    ref.invalidateLibraryCaches(includeBanksController: false);
  }

  Future<void> deleteBank(int id) async {
    await ref.read(bankRepositoryProvider).delete(id);
    ref.invalidateSelf();
    ref.invalidateLibraryCaches(includeBanksController: false);
  }

  /// Called after a study session so mastery counts on the home and bank lists
  /// reflect the new history.
  void refresh() {
    ref.invalidateSelf();
    ref.invalidateLibraryCaches(includeBanksController: false);
  }
}

// ---------------------------------------------------------------------------
// Statistics / home summary
// ---------------------------------------------------------------------------
final statisticsForBankProvider =
    FutureProvider.family<StatisticsSnapshot, int?>((Ref ref, int? bankId) {
  return ref.watch(statisticsRepositoryProvider).snapshot(bankId: bankId);
});

final FutureProvider<StatisticsSnapshot> statisticsProvider =
    FutureProvider<StatisticsSnapshot>((Ref ref) {
  return ref.watch(statisticsForBankProvider(null).future);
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

/// Today's cross-subject Smart Review: every non-mastered question in the
/// library, ordered by SmartReview (mistakes first, then new, then learning).
final dailyReviewProvider = FutureProvider<DailyReview>((Ref ref) async {
  final List<QuestionBank> banks =
      await ref.watch(bankRepositoryProvider).getAll();
  final List<Question> questions = <Question>[];
  final Map<int, QuestionStats> stats = <int, QuestionStats>{};
  for (final QuestionBank bank in banks) {
    final int? id = bank.id;
    if (id == null) continue;
    questions.addAll(await ref.watch(questionRepositoryProvider).getByBank(id));
    stats.addAll(await ref.watch(learningRepositoryProvider).statsForBank(id));
  }
  final List<Question> candidates = ref.watch(questionSelectorProvider).select(
        questions: questions,
        statsByQuestionId: stats,
        mode: StudyMode.smartRetry,
      );
  final SpacedRepetition schedule = ref.watch(spacedRepetitionProvider);
  final DateTime now = DateTime.now();
  final List<Question> due = <Question>[];
  int wrong = 0;
  for (final Question question in candidates) {
    final QuestionStats? s = question.id == null ? null : stats[question.id];
    final bool isDue = s == null ||
        s.totalAttempts == 0 ||
        schedule.isDue(
          isMastered: s.isMastered,
          consecutiveCorrect: s.consecutiveCorrect,
          incorrectAttempts: s.incorrectAttempts,
          lastAttemptedAt: s.lastAttemptedAt,
          now: now,
        );
    if (!isDue) continue;
    due.add(question);
    if (s != null && s.incorrectAttempts > 0) wrong++;
  }
  return DailyReview(questions: due, wrongCount: wrong);
});

/// Notes written inside one subject, newest first.
final notesProvider = FutureProvider.family<List<Note>, int>(
  (Ref ref, int bankId) =>
      ref.watch(studyToolsRepositoryProvider).notesForBank(bankId),
);

/// The set of bookmarked question ids inside one subject.
final bookmarkedIdsProvider = FutureProvider.family<Set<int>, int>(
  (Ref ref, int bankId) =>
      ref.watch(studyToolsRepositoryProvider).bookmarkedIdsForBank(bankId),
);

/// The chapter > lecture tree of a subject with live progress.
final curriculumProvider =
    FutureProvider.family<SubjectCurriculum, int>((Ref ref, int bankId) async {
  final counts =
      await ref.watch(termRepositoryProvider).termCountsForBank(bankId);
  return ref.watch(curriculumRepositoryProvider).curriculumForBank(
        bankId,
        termCountsByLecture: counts.byLecture,
        termCount: counts.total,
      );
});

/// All notes across subjects with their source subject title.
final allNotesProvider = FutureProvider<List<NoteView>>(
  (Ref ref) => ref.watch(studyToolsRepositoryProvider).allNotes(),
);

/// Custom flashcards for one subject, or all subjects when bankId is null.
final customFlashcardsProvider =
    FutureProvider.family<List<FlashcardView>, int?>(
  (Ref ref, int? bankId) {
    final FlashcardRepository repo = ref.watch(flashcardRepositoryProvider);
    return bankId == null ? repo.allCards() : repo.allForBank(bankId);
  },
);

/// Recent saved exams, optionally scoped to one subject.
final recentExamsProvider = FutureProvider.family<List<ExamRecord>, int?>(
  (Ref ref, int? bankId) =>
      ref.watch(examRepositoryProvider).recentExams(bankId: bankId),
);

/// Bilingual terminology entries of one subject.
final termsProvider = FutureProvider.family<List<Term>, int>(
  (Ref ref, int bankId) =>
      ref.watch(termRepositoryProvider).termsForBank(bankId),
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

/// Combined active questions + stats for every subject (All Subjects views).
final allStudyPlanProvider = FutureProvider<StudyPlan>((Ref ref) async {
  final List<QuestionBank> banks =
      await ref.watch(bankRepositoryProvider).getAll();
  final List<Question> questions = <Question>[];
  final Map<int, QuestionStats> stats = <int, QuestionStats>{};
  for (final QuestionBank bank in banks) {
    final int? id = bank.id;
    if (id == null) continue;
    questions.addAll(await ref.watch(questionRepositoryProvider).getByBank(id));
    stats.addAll(await ref.watch(learningRepositoryProvider).statsForBank(id));
  }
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

/// Bank id -> title for showing source subjects in All Subjects lists.
final bankTitlesProvider = FutureProvider<Map<int, String>>((Ref ref) async {
  final List<QuestionBank> banks =
      await ref.watch(bankRepositoryProvider).getAll();
  return <int, String>{
    for (final QuestionBank bank in banks)
      if (bank.id != null) bank.id!: bank.title,
  };
});

/// Bookmarked active question ids for one subject or all subjects (null).
final activeBookmarkedIdsProvider =
    FutureProvider.family<Set<int>, int?>((Ref ref, int? bankId) {
  final StudyToolsRepository repo = ref.watch(studyToolsRepositoryProvider);
  return bankId == null
      ? repo.allBookmarkedIds()
      : repo.bookmarkedIdsForBank(bankId);
});

/// All terminology across subjects with source subject titles.
final allTermsProvider = FutureProvider<List<TermView>>(
  (Ref ref) => ref.watch(termRepositoryProvider).allTerms(),
);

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

/// Invalidates every cached query that depends on database contents (bank,
/// group, material, import, restore/wipe, or learning-progress changes).
///
/// Keeping the list in one place prevents a mutation from refreshing only half
/// of the UI: bank lists, details, study plans, statistics, group summaries,
/// import targets and study tools all read the same SQLite tables.
extension WidgetLibraryCacheInvalidation on WidgetRef {
  void invalidateLibraryCaches() {
    invalidate(materialsProvider);
    invalidate(sourcesProvider);
    invalidate(materialTotalsProvider);
    invalidate(materialBanksProvider);
    invalidate(incompleteAiOperationsProvider);
    invalidate(banksControllerProvider);
    invalidate(statisticsProvider);
    invalidate(statisticsForBankProvider);
    invalidate(bankQuestionsProvider);
    invalidate(bankByIdProvider);
    invalidate(dailyReviewProvider);
    invalidate(notesProvider);
    invalidate(bookmarkedIdsProvider);
    invalidate(curriculumProvider);
    invalidate(allNotesProvider);
    invalidate(customFlashcardsProvider);
    invalidate(recentExamsProvider);
    invalidate(termsProvider);
    invalidate(studyPlanProvider);
    invalidate(allStudyPlanProvider);
    invalidate(bankTitlesProvider);
    invalidate(activeBookmarkedIdsProvider);
    invalidate(allTermsProvider);
    invalidate(groupSummariesProvider);
    invalidate(groupQuestionIdsProvider);
    invalidate(importGroupTargetsProvider);
  }
}

extension RefLibraryCacheInvalidation on Ref {
  void invalidateLibraryCaches({bool includeBanksController = true}) {
    invalidate(materialsProvider);
    invalidate(sourcesProvider);
    invalidate(materialTotalsProvider);
    invalidate(materialBanksProvider);
    invalidate(incompleteAiOperationsProvider);
    if (includeBanksController) {
      invalidate(banksControllerProvider);
    }
    invalidate(statisticsProvider);
    invalidate(statisticsForBankProvider);
    invalidate(bankQuestionsProvider);
    invalidate(bankByIdProvider);
    invalidate(dailyReviewProvider);
    invalidate(notesProvider);
    invalidate(bookmarkedIdsProvider);
    invalidate(curriculumProvider);
    invalidate(allNotesProvider);
    invalidate(customFlashcardsProvider);
    invalidate(recentExamsProvider);
    invalidate(termsProvider);
    invalidate(studyPlanProvider);
    invalidate(allStudyPlanProvider);
    invalidate(bankTitlesProvider);
    invalidate(activeBookmarkedIdsProvider);
    invalidate(allTermsProvider);
    invalidate(groupSummariesProvider);
    invalidate(groupQuestionIdsProvider);
    invalidate(importGroupTargetsProvider);
  }
}
