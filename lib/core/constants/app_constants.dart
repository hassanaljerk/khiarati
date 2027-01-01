/// Single source of truth for values that must never drift between code,
/// storage, documentation and CI.
class AppConstants {
  const AppConstants._();

  /// English application name.
  static const String appNameEn = 'Khiarati';

  /// Arabic application name.
  static const String appNameAr = 'خياراتي';

  /// Human-readable version shown in Settings → About.
  /// Keep in sync with `version:` in pubspec.yaml.
  static const String appVersion = '1.0.3';

  /// Developer credit, shown in Settings → About and on the intro screen.
  static const String developerNameAr = 'حسن الجرك';
  static const String developerNameEn = 'Hassan Aljerk';

  /// The developer credit in the app's current interface language.
  static String developerName(String languageCode) =>
      languageCode == 'ar' ? developerNameAr : developerNameEn;

  /// Technical project / package name.
  static const String projectName = 'khiarati';

  /// The compact default question format: KQ2. Every new prompt, example and
  /// import uses this identifier in the `f` field.
  static const String importProtocolIdKq2 = 'KQ2';

  /// Legacy full question protocol, still accepted for backward compatibility
  /// with previously generated payloads and existing banks.
  static const String importProtocolId = 'KHIARATI_MCQ_V1';

  /// Default number of consecutive correct answers required for mastery.
  static const int defaultMasteryThreshold = 2;

  /// Allowed mastery thresholds selectable in Settings.
  static const List<int> masteryThresholdOptions = <int>[1, 2, 3, 4, 5];

  /// Whether [value] is one of the supported mastery thresholds (1..5).
  static bool isValidMasteryThreshold(int value) =>
      masteryThresholdOptions.contains(value);

  /// Normalizes any threshold to a supported value, falling back to the
  /// documented default when the input is missing, malformed or out of range.
  static int normalizeMasteryThreshold(int value) =>
      isValidMasteryThreshold(value) ? value : defaultMasteryThreshold;

  /// SQLite database file name.
  static const String databaseName = 'khiarati.db';

  /// Current schema version. Bump only together with an onUpgrade migration.
  static const int databaseVersion = 9;

  /// Preferences keys (shared_preferences).
  static const String prefLanguage = 'khiarati.language';
  static const String prefTheme = 'khiarati.theme';
  static const String prefMasteryThreshold = 'khiarati.mastery_threshold';
  static const String prefDefaultMode = 'khiarati.default_mode';
  static const String prefRandomOrder = 'khiarati.random_order';
  static const String prefOnboardingDone = 'khiarati.onboarding_done';
  static const String prefAiProvider = 'khiarati.ai.provider';
  static const String prefAiModel = 'khiarati.ai.model';
  static const String prefAiBaseUrl = 'khiarati.ai.base_url';
  static const String prefAiFallbackModel = 'khiarati.ai.fallback_model';
  static const String prefAiThinkingLevel = 'khiarati.ai.thinking_level';
  static const String prefGeminiKeySetupDone = 'khiarati.ai.key_setup_done';

  /// Optional free-text limits for AI generation.
  static const int aiMinQuestionCount = 1;
  static const int aiMaxQuestionCount = 500;
  static const int aiBatchSize = 10;

  /// Phase 4 streaming pipeline: items per request and parallel request limit.
  static const int aiPipelineBatchSize = 10;
  static const int aiPipelineMaxParallel = 3;

  /// Phase 5 model verification batch size bounds.
  static const int aiVerificationMinBatch = 10;
  static const int aiVerificationMaxBatch = 20;

  /// Maximum raw PDF bytes sent inline to Gemini.
  static const int aiMaxPdfBytes = 100 * 1024 * 1024;

  /// PDFs up to this raw size use inlineData; larger PDFs are uploaded through
  /// the direct Gemini Files API and referenced by fileUri.
  static const int aiInlinePdfLimit = 8 * 1024 * 1024;

  /// Text sources above this size are split into overlapping chunks.
  static const int aiTextChunkChars = 12000;
  static const int aiTextChunkOverlap = 500;

  /// Backup format identifier for the data backup / restore feature.
  static const String backupFormatId = 'KHIARATI_BACKUP_V1';

  /// Version of the backup document layout. Backups without this field are
  /// treated as version 1 and remain restorable.
  static const int backupSchemaVersion = 2;
}
