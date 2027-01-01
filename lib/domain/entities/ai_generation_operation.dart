import 'ai_generation_progress.dart';
import 'ai_question_type.dart';
import 'question_difficulty.dart';

enum AiGenerationStatus {
  running,
  paused,
  completed,
  failed,
  cancelled;

  static AiGenerationStatus fromName(String? value) {
    for (final AiGenerationStatus status in AiGenerationStatus.values) {
      if (status.name == value) return status;
    }
    return AiGenerationStatus.failed;
  }
}

/// A persisted AI generation operation. It is the durable record used by the
/// full-screen progress experience and by restoration after a restart.
class AiGenerationOperation {
  const AiGenerationOperation({
    required this.id,
    required this.materialId,
    required this.materialTitle,
    this.bankId,
    this.bankTitle = '',
    required this.questionType,
    required this.difficulty,
    required this.outputLanguage,
    required this.requestedCount,
    required this.generatedCount,
    required this.completedBatches,
    required this.rejectedDuplicates,
    required this.status,
    required this.stage,
    required this.model,
    required this.sourceKind,
    required this.sourceTitle,
    required this.sourceText,
    required this.sourceFilePath,
    required this.sourceLanguage,
    required this.targetLanguage,
    required this.errorCode,
    required this.errorDetail,
    required this.createdAt,
    required this.updatedAt,
    this.resourceKind = 'questions',
    this.sourceRemoteUri = '',
    this.totalPages = 0,
    this.currentPage = 0,
    this.completedPages = 0,
    this.skippedPages = 0,
    this.failedPages = 0,
    this.timeToFirstQuestionMs = 0,
    this.totalTimeMs = 0,
    this.requestCount = 0,
    this.inputTokens = 0,
    this.outputTokens = 0,
    this.thinkingTokens = 0,
    this.cachedTokens = 0,
    this.rejectedReasons = const <String, int>{},
    this.pipelineMode = 'batch',
    this.draftCount = 0,
    this.startedAt,
    this.finishedAt,
  });

  final String id;
  final int materialId;
  final String materialTitle;
  final int? bankId;
  final String bankTitle;
  final AiQuestionType questionType;
  final QuestionDifficulty difficulty;
  final String outputLanguage;
  final int requestedCount;
  final int generatedCount;
  final int completedBatches;
  final int rejectedDuplicates;
  final AiGenerationStatus status;

  /// The stage most recently reached. When [status] is failed, the stage that
  /// was active at the failure is preserved.
  final AiGenerationStage stage;
  final String model;

  final String sourceKind;
  final String sourceTitle;
  final String sourceText;
  final String sourceFilePath;

  final String sourceLanguage;
  final String targetLanguage;

  final String errorCode;
  final String errorDetail;

  final DateTime createdAt;
  final DateTime updatedAt;
  final String resourceKind;
  final String sourceRemoteUri;

  /// Truthful page progress for page-by-page generation (derived from the
  /// persisted page store; zero for non-paginated single-page text runs).
  final int totalPages;
  final int currentPage;
  final int completedPages;
  final int skippedPages;
  final int failedPages;

  /// Per-operation reliability/performance metrics recorded from real events.
  final int timeToFirstQuestionMs;
  final int totalTimeMs;
  final int requestCount;
  final int inputTokens;
  final int outputTokens;
  final int thinkingTokens;
  final int cachedTokens;
  final Map<String, int> rejectedReasons;

  /// Pipeline used for this operation: `batch`, `accurate` or `fast`.
  final String pipelineMode;

  /// Locally valid questions waiting in the file draft store as "checking".
  final int draftCount;

  bool get isFlashcards => resourceKind == 'flashcards';
  bool get isLegacyBatchPipeline => pipelineMode == 'batch';
  bool get isStreamingPipeline => pipelineMode != 'batch';
  bool get isAccuratePipeline => pipelineMode == 'accurate';
  bool get isFastPipeline => pipelineMode == 'fast';
  final DateTime? startedAt;
  final DateTime? finishedAt;

  bool get isRunning => status == AiGenerationStatus.running;

  bool get isPaused => status == AiGenerationStatus.paused;

  bool get isFinished => status != AiGenerationStatus.running;

  int get remainingCount =>
      (requestedCount - generatedCount).clamp(0, requestedCount);

  AiGenerationOperation copyWith({
    int? materialId,
    String? materialTitle,
    int? bankId,
    String? bankTitle,
    int? generatedCount,
    int? completedBatches,
    int? rejectedDuplicates,
    AiGenerationStatus? status,
    AiGenerationStage? stage,
    String? model,
    String? errorCode,
    String? errorDetail,
    DateTime? updatedAt,
    DateTime? startedAt,
    DateTime? finishedAt,
    String? resourceKind,
    String? sourceRemoteUri,
    int? totalPages,
    int? currentPage,
    int? completedPages,
    int? skippedPages,
    int? failedPages,
    int? timeToFirstQuestionMs,
    int? totalTimeMs,
    int? requestCount,
    int? inputTokens,
    int? outputTokens,
    int? thinkingTokens,
    int? cachedTokens,
    Map<String, int>? rejectedReasons,
    String? pipelineMode,
    int? draftCount,
  }) {
    return AiGenerationOperation(
      id: id,
      materialId: materialId ?? this.materialId,
      materialTitle: materialTitle ?? this.materialTitle,
      bankId: bankId ?? this.bankId,
      bankTitle: bankTitle ?? this.bankTitle,
      questionType: questionType,
      difficulty: difficulty,
      outputLanguage: outputLanguage,
      requestedCount: requestedCount,
      generatedCount: generatedCount ?? this.generatedCount,
      completedBatches: completedBatches ?? this.completedBatches,
      rejectedDuplicates: rejectedDuplicates ?? this.rejectedDuplicates,
      status: status ?? this.status,
      stage: stage ?? this.stage,
      model: model ?? this.model,
      sourceKind: sourceKind,
      sourceTitle: sourceTitle,
      sourceText: sourceText,
      sourceFilePath: sourceFilePath,
      sourceLanguage: sourceLanguage,
      targetLanguage: targetLanguage,
      errorCode: errorCode ?? this.errorCode,
      errorDetail: errorDetail ?? this.errorDetail,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      startedAt: startedAt ?? this.startedAt,
      finishedAt: finishedAt ?? this.finishedAt,
      resourceKind: resourceKind ?? this.resourceKind,
      sourceRemoteUri: sourceRemoteUri ?? this.sourceRemoteUri,
      totalPages: totalPages ?? this.totalPages,
      currentPage: currentPage ?? this.currentPage,
      completedPages: completedPages ?? this.completedPages,
      skippedPages: skippedPages ?? this.skippedPages,
      failedPages: failedPages ?? this.failedPages,
      timeToFirstQuestionMs:
          timeToFirstQuestionMs ?? this.timeToFirstQuestionMs,
      totalTimeMs: totalTimeMs ?? this.totalTimeMs,
      requestCount: requestCount ?? this.requestCount,
      inputTokens: inputTokens ?? this.inputTokens,
      outputTokens: outputTokens ?? this.outputTokens,
      thinkingTokens: thinkingTokens ?? this.thinkingTokens,
      cachedTokens: cachedTokens ?? this.cachedTokens,
      rejectedReasons: rejectedReasons ?? this.rejectedReasons,
      pipelineMode: pipelineMode ?? this.pipelineMode,
      draftCount: draftCount ?? this.draftCount,
    );
  }
}
