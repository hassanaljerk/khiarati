import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../core/constants/app_constants.dart';
import '../../domain/entities/ai_config.dart';
import '../../domain/entities/ai_generated_question.dart';
import '../../domain/entities/ai_generation_operation.dart';
import '../../domain/entities/ai_generation_progress.dart';
import '../../domain/entities/ai_generation_request.dart';
import '../../domain/entities/ai_question_type.dart';
import '../../domain/entities/flashcard.dart';
import '../../domain/entities/generation_draft.dart';
import '../../domain/entities/generation_plan.dart';
import '../../domain/entities/knowledge_map.dart';
import '../../domain/entities/material.dart';
import '../../domain/entities/question.dart';
import '../../domain/entities/question_bank.dart';
import '../../domain/services/ai_generated_questions_parser.dart';
import '../../domain/services/ai_prompt_engine.dart';
import '../../domain/services/fast_source_sections.dart';
import '../../domain/services/generation_allocator.dart';
import '../../domain/services/generation_slot_ledger.dart';
import '../../domain/services/incremental_json_parser.dart';
import '../../domain/services/option_shuffler.dart';
import '../../domain/services/output_language.dart';
import '../../domain/services/page_processing.dart';
import '../../domain/services/question_deduplicator.dart';
import '../../domain/services/question_verifier.dart';
import '../../domain/services/text_chunker.dart';
import '../database/app_database.dart';
import '../repositories/ai_generation_operation_repository.dart';
import '../repositories/bank_repository.dart';
import '../repositories/flashcard_repository.dart';
import '../repositories/question_repository.dart';
import 'ai_service.dart';
import 'generation_draft_store.dart';
import 'generation_plan_store.dart';
import 'knowledge_map_service.dart';
import 'knowledge_map_store.dart';
import 'persisted_page_store.dart';

/// A coded generation failure that can be shown without leaking the key or
/// pretending something happened.
class AiGenerationException implements Exception {
  const AiGenerationException(this.code, {this.detail = ''});

  final String code;
  final String detail;

  @override
  String toString() => 'AiGenerationException($code)';
}

/// Orchestrates a dedicated AI generation operation:
///
/// prepare (validate source, material, bank, durable operation)
/// → run (real stages, batched Gemini calls, validation, dedupe, incremental
///   transactionally-saved results, persisted counts)
/// → resume (continue an unfinished/failed operation without regenerating or
///   deleting questions already saved).
class AiGenerationService {
  AiGenerationService({
    required AppDatabase database,
    required BankRepository banks,
    required QuestionRepository questions,
    required AiGenerationOperationRepository operations,
    required AiService ai,
    FlashcardRepository? flashcards,
    AiPromptEngine promptEngine = const AiPromptEngine(),
    AiGeneratedQuestionsParser parser = const AiGeneratedQuestionsParser(),
    QuestionDeduplicator deduplicator = const QuestionDeduplicator(),
    String? sourceDirectory,
    PersistedPageStore? pageStore,
    KnowledgeMapService? knowledgeMapService,
    GenerationPlanStore? planStore,
    GenerationDraftStore? draftStore,
    Future<void> Function(Duration duration)? delayOverride,
    int pageConcurrency = 1,
    DateTime Function()? clock,
    Random? random,
  })  : _db = database.db,
        _banks = banks,
        _questions = questions,
        _operations = operations,
        _ai = ai,
        _flashcards = flashcards ?? FlashcardRepository(database),
        _promptEngine = promptEngine,
        _parser = parser,
        _deduplicator = deduplicator,
        _sourceDirectory = sourceDirectory,
        _pageStore = pageStore ??
            PersistedPageStore(
              directory: p.join(p.dirname(database.db.path), 'ai_pages'),
            ),
        _knowledgeMap = knowledgeMapService ??
            KnowledgeMapService(
              ai: ai,
              store: KnowledgeMapStore(
                directory: p.join(
                  p.dirname(database.db.path),
                  'ai_knowledge_maps',
                ),
              ),
            ),
        _planStore = planStore ??
            GenerationPlanStore(
              directory: p.join(p.dirname(database.db.path), 'ai_pipeline'),
            ),
        _draftStore = draftStore ??
            GenerationDraftStore(
              directory: p.join(p.dirname(database.db.path), 'ai_drafts'),
            ),
        _delayOverride = delayOverride,
        _pageConcurrency = pageConcurrency < 1
            ? 1
            : (pageConcurrency > 3 ? 3 : pageConcurrency),
        _clock = clock ?? DateTime.now,
        _random = random ?? Random.secure();

  final Database _db;
  final BankRepository _banks;
  final QuestionRepository _questions;
  final AiGenerationOperationRepository _operations;
  final AiService _ai;
  final FlashcardRepository _flashcards;
  final AiPromptEngine _promptEngine;
  final AiGeneratedQuestionsParser _parser;
  final QuestionDeduplicator _deduplicator;
  final String? _sourceDirectory;
  final PersistedPageStore _pageStore;
  final KnowledgeMapService _knowledgeMap;
  final GenerationPlanStore _planStore;
  final GenerationDraftStore _draftStore;
  final Future<void> Function(Duration duration)? _delayOverride;
  final int _pageConcurrency;

  static const Set<String> _fatalGenerationCodes = <String>{
    'missingKey',
    'invalidKey',
    'permissionDenied',
    'modelNotFound',
    'unsupportedModel',
    'quota',
    'request',
    'blocked',
    'sourceTooLarge',
    'missingSource',
    'sourceFileMissing',
    'invalidLanguage',
    'invalidCount',
  };
  final DateTime Function() _clock;
  final Random _random;

  /// Operation ids that the student asked to stop. The active run loop checks
  /// this at every boundary between real work, keeps already-saved batches and
  /// ends with status [AiGenerationStatus.paused] so it can be resumed later.
  final Set<String> _stopRequests = <String>{};
  final Set<String> _cancelRequests = <String>{};
  final Map<String, Object> _activeRunTokens = <String, Object>{};

  /// Requests a graceful stop after the current in-flight request finishes.
  /// Already saved batches are never rolled back or deleted.
  void requestStop(String operationId) {
    _stopRequests.add(operationId);
  }

  /// Requests cancellation of an active run. Saved questions are preserved;
  /// the operation ends with [AiGenerationStatus.cancelled] and is no longer
  /// offered in the unfinished-operations resume list.
  void requestCancel(String operationId) {
    _cancelRequests.add(operationId);
    _stopRequests.add(operationId);
  }

  /// Finalizes a stopped operation as cancelled without deleting any saved
  /// questions or learning history.
  Future<AiGenerationOperation> cancel(
    AiGenerationOperation operation,
  ) async {
    _stopRequests.remove(operation.id);
    _cancelRequests.remove(operation.id);
    final DateTime now = _clock();
    final AiGenerationOperation updated = operation.copyWith(
      status: AiGenerationStatus.cancelled,
      stage: operation.stage,
      errorCode: 'cancelled',
      errorDetail: '',
      updatedAt: now,
      finishedAt: now,
    );
    await _operations.update(updated);
    return updated;
  }

  bool _consumeStop(String operationId) => _stopRequests.remove(operationId);

  Future<AiGenerationOperation> prepare(
    AiGenerationRequest request, {
    required AiConfig config,
  }) async {
    _validate(request);
    final DateTime now = _clock();

    StudyMaterial? material;
    if (request.materialId != null) {
      material = await _banks.materialById(request.materialId!);
      if (material == null) {
        throw const AiGenerationException('materialMissing');
      }
    } else {
      final String title = request.materialTitle.trim();
      material = await _banks.materialByTitle(title) ??
          StudyMaterial(
            id: await _banks.createMaterial(
              StudyMaterial(title: title),
              now: now,
            ),
            title: title,
          );
    }
    final int materialId = material.id!;

    final AiGenerationOperation? active = await _operations.activeFor(
      materialId: materialId,
      questionType: request.questionType,
      resourceKind: request.resourceKind,
    );
    if (active != null) {
      throw AiGenerationException('alreadyRunning', detail: active.id);
    }

    QuestionBank? existingBank;
    String bankTitle;
    if (request.isFlashcards) {
      existingBank = await _banks.findFlashcardBank(materialId);
      bankTitle = '${material.title} — Flashcards';
    } else {
      existingBank = await _banks.findByMaterialAndType(
        materialId,
        request.questionType,
      );
      bankTitle = '${material.title} — ${request.questionType.englishLabel}';
    }
    final String bankLanguage = OutputLanguage.bankLanguageFor(
      outputLanguage: request.outputLanguage,
      sourceText: request.isPdf ? '' : request.sourceText,
    );
    final QuestionBank bank = existingBank ??
        QuestionBank(
          id: await _banks.create(
            QuestionBank(
              title: bankTitle,
              materialId: materialId,
              questionType: request.questionType,
              resourceKind: request.resourceKind,
              language: bankLanguage,
            ),
            now: now,
          ),
          title: bankTitle,
          materialId: materialId,
          questionType: request.questionType,
          resourceKind: request.resourceKind,
          language: bankLanguage,
        );

    String sourceFilePath = '';
    if (request.isPdf) {
      final Uint8List bytes = request.pdfBytes ?? Uint8List(0);
      if (bytes.isEmpty) {
        throw const AiGenerationException('missingSource');
      }
      final Directory directory = Directory(
        _sourceDirectory ?? p.join(p.dirname(_db.path), 'ai_sources'),
      );
      await directory.create(recursive: true);
      final String name =
          '${now.microsecondsSinceEpoch}-${_random.nextInt(1 << 32)}.pdf';
      final File file = File(p.join(directory.path, name));
      await file.writeAsBytes(bytes, flush: true);
      sourceFilePath = file.path;
    }

    final String id =
        'ai-${now.microsecondsSinceEpoch}-${_random.nextInt(1 << 32)}';
    final AiGenerationOperation operation = AiGenerationOperation(
      id: id,
      materialId: materialId,
      materialTitle: material.title,
      bankId: bank.id,
      bankTitle: bank.title,
      questionType: request.questionType,
      difficulty: request.difficulty,
      outputLanguage: request.outputLanguage,
      requestedCount: request.questionCount,
      generatedCount: 0,
      completedBatches: 0,
      rejectedDuplicates: 0,
      status: AiGenerationStatus.running,
      stage: AiGenerationStage.receivingContent,
      model: config.model,
      sourceKind: request.sourceKind,
      sourceTitle: request.lectureTitle,
      sourceText: request.isPdf ? '' : request.sourceText,
      sourceFilePath: sourceFilePath,
      resourceKind: request.resourceKind,
      sourceLanguage: request.sourceLanguage,
      targetLanguage: request.targetLanguage,
      errorCode: '',
      errorDetail: '',
      pipelineMode: request.pipelineMode,
      createdAt: now,
      updatedAt: now,
      startedAt: now,
    );
    await _operations.insert(operation);
    return operation;
  }

  /// Runs (or resumes) an operation. Progress is persisted after every real
  /// event; the callback receives the persisted object for the UI.
  Future<AiGenerationOperation> run({
    required AiGenerationOperation operation,
    required AiConfig config,
    required String apiKey,
    void Function(AiGenerationOperation operation)? onUpdate,
  }) async {
    AiGenerationOperation current = operation;
    final Stopwatch runWatch = Stopwatch()..start();
    final int baseTotalTimeMs = operation.totalTimeMs;
    final bool hadSavedQuestionsAtStart = operation.generatedCount > 0;
    int firstQuestionMs = operation.timeToFirstQuestionMs;
    int requestCount = operation.requestCount;
    int inputTokens = operation.inputTokens;
    int outputTokens = operation.outputTokens;
    int thinkingTokens = operation.thinkingTokens;
    int cachedTokens = operation.cachedTokens;
    final Map<String, int> rejectedReasons =
        Map<String, int>.of(operation.rejectedReasons);

    void markFirstQuestionIfNeeded(int generatedCount) {
      if (firstQuestionMs != 0 ||
          hadSavedQuestionsAtStart ||
          generatedCount <= 0) {
        return;
      }
      firstQuestionMs = baseTotalTimeMs + runWatch.elapsedMilliseconds;
    }

    void applyMetrics() {
      markFirstQuestionIfNeeded(current.generatedCount);
      current = current.copyWith(
        timeToFirstQuestionMs: firstQuestionMs,
        totalTimeMs: baseTotalTimeMs + runWatch.elapsedMilliseconds,
        requestCount: requestCount,
        inputTokens: inputTokens,
        outputTokens: outputTokens,
        thinkingTokens: thinkingTokens,
        cachedTokens: cachedTokens,
        rejectedReasons: Map<String, int>.unmodifiable(rejectedReasons),
      );
    }

    void addOutput(AiGenerationOutput output) {
      requestCount += output.requestCount;
      inputTokens += output.inputTokens;
      outputTokens += output.outputTokens;
      thinkingTokens += output.thinkingTokens;
      cachedTokens += output.cachedTokens;
    }

    void addRejection(String reason, int count) {
      if (count <= 0) return;
      rejectedReasons[reason] = (rejectedReasons[reason] ?? 0) + count;
    }

    void addStream(AiStreamOutput output) {
      requestCount += output.requestCount;
      inputTokens += output.inputTokens;
      outputTokens += output.outputTokens;
      thinkingTokens += output.thinkingTokens;
      cachedTokens += output.cachedTokens;
    }

    Future<void> stage(
      AiGenerationStage next, {
      int? generated,
      int? batches,
      int? rejected,
    }) async {
      applyMetrics();
      current = current.copyWith(
        status: AiGenerationStatus.running,
        stage: next,
        generatedCount: generated,
        completedBatches: batches,
        rejectedDuplicates: rejected,
        updatedAt: _clock(),
        errorCode: '',
        errorDetail: '',
      );
      await _operations.update(current);
      onUpdate?.call(current);
    }

    Future<void> fail(String code, String detail) async {
      applyMetrics();
      current = current.copyWith(
        status: AiGenerationStatus.failed,
        // Keep the stage that was actually active; the UI marks it failed.
        stage: current.stage,
        errorCode: code,
        errorDetail: detail,
        updatedAt: _clock(),
        finishedAt: _clock(),
      );
      await _operations.update(current);
      onUpdate?.call(current);
    }

    _stopRequests.remove(current.id);
    _cancelRequests.remove(current.id);
    Future<AiGenerationOperation> pause() async {
      applyMetrics();
      final bool cancelled = _cancelRequests.remove(current.id);
      _stopRequests.remove(current.id);
      current = current.copyWith(
        status: cancelled
            ? AiGenerationStatus.cancelled
            : AiGenerationStatus.paused,
        stage: current.stage,
        updatedAt: _clock(),
        finishedAt: _clock(),
        errorCode: cancelled ? 'cancelled' : '',
        errorDetail: '',
      );
      await _operations.update(current);
      onUpdate?.call(current);
      return current;
    }

    try {
      if (current.bankId == null) {
        throw const AiGenerationException('bankMissing');
      }
      final int bankId = current.bankId!;
      await stage(AiGenerationStage.receivingContent);

      if (current.sourceKind == 'pdf' && current.sourceFilePath.isEmpty) {
        throw const AiGenerationException('missingSource');
      }
      await stage(AiGenerationStage.preparingText);
      Uint8List? inlinePdf;
      Uint8List? sourceBytes;
      List<String> chunks = const <String>[];
      if (current.sourceKind == 'pdf') {
        final File file = File(current.sourceFilePath);
        if (!file.existsSync()) {
          throw const AiGenerationException('sourceFileMissing');
        }
        final Uint8List bytes = await file.readAsBytes();
        sourceBytes = bytes;
        if (bytes.isEmpty) {
          throw const AiGenerationException('missingSource');
        }
        if (bytes.length > AppConstants.aiInlinePdfLimit) {
          // Large PDFs go directly to the Gemini Files API; no proxy.
          if (current.sourceRemoteUri.isEmpty) {
            final String uri = await _ai.uploadPdfFile(
              config: config,
              apiKey: apiKey,
              bytes: bytes,
              displayName: current.sourceTitle.trim().isEmpty
                  ? 'study.pdf'
                  : current.sourceTitle.trim(),
            );
            current = current.copyWith(sourceRemoteUri: uri);
            await _operations.update(current);
            onUpdate?.call(current);
          }
          inlinePdf = null;
        } else {
          inlinePdf = bytes;
        }
      } else {
        chunks = const TextChunker().split(current.sourceText);
        if (chunks.isEmpty) {
          throw const AiGenerationException('missingSource');
        }
      }

      await stage(AiGenerationStage.analyzingContent);
      final List<DedupeRecord> existing = <DedupeRecord>[];
      final List<String> tested = <String>[];
      if (current.isFlashcards) {
        final List<FlashcardView> cards =
            await _materialFlashcards(current.materialId);
        for (final FlashcardView view in cards) {
          final Flashcard card = view.flashcard;
          existing.add(
            DedupeRecord(
              question: card.front,
              answer: card.back,
              learningObjective: card.explanation,
            ),
          );
          tested.add(
            _testedLabel(
              question: card.front,
              objective: card.explanation,
              answer: card.back,
            ),
          );
        }
      } else {
        final List<Question> materialQuestions =
            await _materialQuestions(current.materialId);
        for (final Question question in materialQuestions) {
          existing.add(DedupeRecord.fromQuestion(question));
          tested.add(
            _testedLabel(
              question: question.text,
              objective: question.learningObjective,
              answer: question.answerText.isNotEmpty
                  ? question.answerText
                  : (question.correctAnswerText ?? ''),
            ),
          );
        }
      }

      if (current.isFastPipeline) {
        final Object runToken = Object();
        _activeRunTokens[current.id] = runToken;
        try {
          final List<String> sectionTexts = current.sourceKind == 'pdf'
              ? <String>['']
              : const FastSourceSectionSplitter().split(current.sourceText);
          if (sectionTexts.isEmpty) {
            throw const AiGenerationException('missingSource');
          }
          final List<_FastSectionState> sections = <_FastSectionState>[
            for (int i = 0; i < sectionTexts.length; i++)
              _FastSectionState(index: i, text: sectionTexts[i]),
          ];
          final GenerationSlotLedger ledger = GenerationSlotLedger(
            requested: current.requestedCount,
            initialSaved: current.generatedCount,
          );
          final _AdaptiveGate gate = _AdaptiveGate(
            maxParallel: sections.length < AppConstants.aiPipelineMaxParallel
                ? sections.length
                : AppConstants.aiPipelineMaxParallel,
          );
          final _AsyncMutex stateMutex = _AsyncMutex();
          int streamGenerated = current.generatedCount;
          int streamBatches = current.completedBatches;
          int streamRejected = current.rejectedDuplicates;
          bool stopRequested = false;
          bool targetReached = streamGenerated >= current.requestedCount;
          String? fatalCode;
          String fatalDetail = '';
          AiConfig activeConfig = config;
          int nextSectionCursor = 0;

          bool isRunActive() =>
              identical(_activeRunTokens[current.id], runToken);
          bool shouldCancelStreams() =>
              stopRequested ||
              fatalCode != null ||
              !isRunActive() ||
              _stopRequests.contains(current.id);

          if (targetReached) {
            applyMetrics();
            current = current.copyWith(
              status: AiGenerationStatus.completed,
              stage: AiGenerationStage.completed,
              generatedCount: streamGenerated,
              completedBatches: streamBatches,
              rejectedDuplicates: streamRejected,
              updatedAt: _clock(),
              finishedAt: _clock(),
            );
            await _operations.update(current);
            onUpdate?.call(current);
            return current;
          }

          await stage(AiGenerationStage.generatingQuestions);

          Future<void> processFastRow(
            Map<String, Object?> row,
            _FastSectionState section,
            AiGenerationRequest sectionRequest,
            _FastRequestState requestState,
          ) async {
            await stateMutex.run(() async {
              if (!isRunActive() ||
                  stopRequested ||
                  fatalCode != null ||
                  targetReached ||
                  _stopRequests.contains(current.id)) {
                if (isRunActive() && _stopRequests.contains(current.id)) {
                  stopRequested = true;
                }
                return;
              }
              if (requestState.localReserved <= 0) return;
              await stage(AiGenerationStage.validatingQuestions);
              AiGeneratedQuestion? candidate;
              if (current.isFlashcards) {
                final AiFlashcardParseResult parsed = _parser.parseFlashcards(
                  jsonEncode(<String, Object?>{
                    'cards': <Object?>[row],
                  }),
                );
                if (parsed.cards.isNotEmpty && parsed.issues.isEmpty) {
                  final AiGeneratedFlashcard card = parsed.cards.single;
                  candidate = AiGeneratedQuestion(
                    question: card.front,
                    correctAnswer: card.back,
                    explanation: card.explanation,
                    learningObjective: card.learningObjective,
                    questionType: AiQuestionType.multipleChoice,
                    difficulty: current.difficulty,
                    sourceReference: 'fast-section-${section.index + 1}',
                    sourceItemId: 'fast-section-${section.index + 1}',
                  );
                }
              } else {
                final AiBatchParseResult parsed = _parser.parse(
                  raw: jsonEncode(<String, Object?>{
                    'questions': <Object?>[row],
                  }),
                  request: sectionRequest,
                );
                if (parsed.questions.isNotEmpty && parsed.issues.isEmpty) {
                  candidate = parsed.questions.single.copyWith(
                    sourceReference: 'fast-section-${section.index + 1}',
                    sourceItemId: 'fast-section-${section.index + 1}',
                  );
                }
              }
              if (candidate == null ||
                  (candidate.questionType == AiQuestionType.multipleChoice &&
                      !_isSingleSentenceExplanation(candidate.explanation))) {
                requestState.localReserved--;
                ledger.release(1);
                addRejection('invalid', 1);
                return;
              }
              if (candidate.questionType == AiQuestionType.multipleChoice &&
                  candidate.options.length == 4) {
                final Question temp = Question(
                  bankId: bankId,
                  externalId: '${current.id}-fast-validate',
                  text: candidate.question,
                  options: <QuestionOption>[
                    for (int i = 0; i < candidate.options.length; i++)
                      QuestionOption(position: i, text: candidate.options[i]),
                  ],
                  correctAnswerIndex: candidate.correctAnswerIndex,
                );
                final ShuffledQuestion shuffled =
                    const OptionShuffler().shuffle(temp);
                candidate = candidate.copyWith(
                  options: <String>[
                    for (final QuestionOption option
                        in shuffled.question.options)
                      option.text,
                  ],
                  correctAnswerIndex: shuffled.question.correctAnswerIndex,
                );
              }
              final List<AiGeneratedQuestion> deduped = _deduplicator.filter(
                <AiGeneratedQuestion>[candidate],
                existing: existing,
              );
              if (deduped.isEmpty) {
                requestState.localReserved--;
                ledger.release(1);
                streamRejected++;
                addRejection('duplicate', 1);
                return;
              }
              final AiGeneratedQuestion accepted = deduped.single;
              final int externalSequence = streamGenerated + 1;
              final AiGenerationOperation operationOnInserted =
                  current.copyWith(
                generatedCount: streamGenerated + 1,
                completedBatches: streamBatches,
                rejectedDuplicates: streamRejected,
                stage: AiGenerationStage.savingBank,
                updatedAt: _clock(),
              );
              bool inserted = true;
              try {
                if (current.isFlashcards) {
                  await _saveFlashcardBatch(
                    bankId: bankId,
                    materialId: current.materialId,
                    questions: <AiGeneratedQuestion>[accepted],
                    operationOnSaved: operationOnInserted,
                  );
                } else {
                  final QuestionInsertResult persisted =
                      await _saveSingleGeneratedQuestion(
                    operationId: current.id,
                    bankId: bankId,
                    materialId: current.materialId,
                    question: accepted,
                    externalId: '${current.id}-fast-$externalSequence',
                    operationOnInserted: operationOnInserted,
                  );
                  inserted = persisted.inserted;
                }
              } catch (error) {
                requestState.localReserved--;
                ledger.release(1);
                fatalCode = 'saveFailed';
                fatalDetail = '$error';
                return;
              }
              if (!inserted) {
                // The unique DB dedupe index ignored this row. Do not consume
                // a saved slot or increment generated progress; release it so
                // the scheduler can top up the remaining requested count.
                requestState.localReserved--;
                ledger.release(1);
                streamRejected++;
                addRejection('duplicate', 1);
                current = current.copyWith(rejectedDuplicates: streamRejected);
                existing.add(DedupeRecord.fromGenerated(accepted));
                tested.add(
                  _testedLabel(
                    question: accepted.question,
                    objective: accepted.learningObjective,
                    answer: accepted.answerText,
                  ),
                );
                return;
              }
              if (!ledger.consumeReserved()) {
                requestState.localReserved--;
                return;
              }
              requestState.localReserved--;
              requestState.accepted++;
              streamGenerated++;
              existing.add(DedupeRecord.fromGenerated(accepted));
              tested.add(
                _testedLabel(
                  question: accepted.question,
                  objective: accepted.learningObjective,
                  answer: accepted.answerText,
                ),
              );
              markFirstQuestionIfNeeded(streamGenerated);
              applyMetrics();
              current = current.copyWith(
                generatedCount: streamGenerated,
                completedBatches: streamBatches,
                rejectedDuplicates: streamRejected,
                stage: AiGenerationStage.savingBank,
                updatedAt: operationOnInserted.updatedAt,
              );
              await _operations.persistPageProgress(current);
              onUpdate?.call(current);
              if (_stopRequests.contains(current.id)) {
                stopRequested = true;
              }
              if (ledger.saved >= ledger.requested) {
                targetReached = true;
              }
            });
          }

          Future<void> runFastRequest(
            _FastSectionState section,
            int granted,
          ) async {
            final _FastRequestState requestState = _FastRequestState(granted);
            int attempts = 0;
            bool streamCompleted = false;
            String usedModel = activeConfig.model;
            try {
              while (true) {
                if (shouldCancelStreams() ||
                    _stopRequests.contains(current.id)) {
                  if (isRunActive() && _stopRequests.contains(current.id)) {
                    stopRequested = true;
                  }
                  break;
                }
                attempts++;
                final List<String> testedSnapshot = tested.length > 250
                    ? tested.sublist(tested.length - 250)
                    : List<String>.of(tested);
                final AiGenerationRequest sectionRequest = AiGenerationRequest(
                  materialId: current.materialId,
                  materialTitle: current.materialTitle,
                  questionType: current.questionType,
                  questionCount: granted,
                  difficulty: current.difficulty,
                  outputLanguage: current.outputLanguage,
                  lectureTitle: current.sourceTitle,
                  sourceKind: current.sourceKind,
                  sourceText: current.sourceKind == 'pdf' ? '' : section.text,
                  sourceLanguage: current.sourceLanguage,
                  targetLanguage: current.targetLanguage,
                  resourceKind: current.resourceKind,
                  sourceQuotes: const <String>[],
                  pipelineMode: 'fast',
                );
                final String prompt = _promptEngine.buildFastSectionPrompt(
                  request: sectionRequest,
                  batchNumber: section.attempts + 1,
                  batchCount: max(
                    1,
                    (current.requestedCount / AppConstants.aiPipelineBatchSize)
                        .ceil(),
                  ),
                  batchSize: granted,
                  alreadyTested: testedSnapshot,
                );
                final IncrementalJsonArrayParser streamParser =
                    IncrementalJsonArrayParser(
                  arrayKey: current.isFlashcards ? 'cards' : 'questions',
                );
                try {
                  await stateMutex.run(
                    () => stage(AiGenerationStage.generatingQuestions),
                  );
                  await gate.acquire();
                  final AiStreamOutput output;
                  try {
                    output = await _ai.generateQuestionsStreaming(
                      config: activeConfig,
                      apiKey: apiKey,
                      prompt: prompt,
                      responseJsonSchema: current.isFlashcards
                          ? _promptEngine.flashcardResponseSchema()
                          : _promptEngine.responseSchema(current.questionType),
                      pdfBytes: current.sourceKind == 'pdf' ? inlinePdf : null,
                      pdfFilename: current.sourceKind == 'pdf'
                          ? current.sourceTitle
                          : null,
                      fileUri: current.sourceKind == 'pdf' &&
                              current.sourceRemoteUri.isNotEmpty
                          ? current.sourceRemoteUri
                          : null,
                      fileMimeType: current.sourceKind == 'pdf'
                          ? 'application/pdf'
                          : null,
                      thinkingLevel: AiService.resolveConfiguredThinkingLevel(
                        config: activeConfig,
                        type: current.questionType,
                        flashcards: current.isFlashcards,
                        fast: true,
                      ),
                      isCancelled: shouldCancelStreams,
                      onText: (String delta) async {
                        final List<Map<String, Object?>> rows =
                            streamParser.feed(delta);
                        for (final Map<String, Object?> row in rows) {
                          if (!isRunActive() ||
                              stopRequested ||
                              fatalCode != null ||
                              targetReached ||
                              _stopRequests.contains(current.id)) {
                            if (isRunActive() &&
                                _stopRequests.contains(current.id)) {
                              stopRequested = true;
                            }
                            break;
                          }
                          requestState.rowsSeen++;
                          await processFastRow(
                            row,
                            section,
                            sectionRequest,
                            requestState,
                          );
                          if (targetReached ||
                              stopRequested ||
                              fatalCode != null) {
                            break;
                          }
                        }
                      },
                    );
                  } finally {
                    gate.release();
                  }
                  addStream(output);
                  if (output.cancelled ||
                      !isRunActive() ||
                      stopRequested ||
                      fatalCode != null ||
                      _stopRequests.contains(current.id)) {
                    if (isRunActive() && _stopRequests.contains(current.id)) {
                      stopRequested = true;
                    }
                    break;
                  }
                  if (output.model.isNotEmpty &&
                      output.model != activeConfig.model) {
                    activeConfig = activeConfig.copyWith(model: output.model);
                  }
                  usedModel = output.model.isNotEmpty
                      ? output.model
                      : activeConfig.model;
                  if (streamParser.error != null) {
                    // A malformed/truncated stream is handled like a failed
                    // attempt for this section, never as a fatal operation
                    // error that discards the whole run. Complete rows were
                    // already validated and saved incrementally.
                    if (requestState.accepted > 0) {
                      streamCompleted = true;
                    }
                    break;
                  }
                  if (streamParser.arrayFound &&
                      streamParser.arrayClosed &&
                      requestState.rowsSeen == 0) {
                    requestState.exhausted = true;
                  }
                  streamCompleted = true;
                  break;
                } on AiException catch (error) {
                  requestCount++;
                  if (error.code == 'quota' &&
                      !error.dailyQuota &&
                      attempts < 4) {
                    gate.setMaxParallel(1);
                    await _delay(
                      error.retryAfter ?? const Duration(seconds: 1),
                    );
                    if (shouldCancelStreams() ||
                        _stopRequests.contains(current.id)) {
                      if (isRunActive() && _stopRequests.contains(current.id)) {
                        stopRequested = true;
                      }
                      break;
                    }
                    continue;
                  }
                  if (isRunActive() && _stopRequests.contains(current.id)) {
                    stopRequested = true;
                    break;
                  }
                  fatalCode = _quotaAwareCode(error);
                  fatalDetail = error.dailyQuota
                      ? 'Daily quota reached. Saved questions were kept.'
                      : (error.detail ?? '');
                  break;
                }
              }

              if (streamCompleted &&
                  fatalCode == null &&
                  !stopRequested &&
                  isRunActive()) {
                await stateMutex.run(() async {
                  if (!isRunActive()) return;
                  if (requestState.exhausted) {
                    section.exhausted = true;
                    section.noProgressAttempts = 0;
                  } else if (requestState.accepted == 0) {
                    section.noProgressAttempts++;
                    if (section.noProgressAttempts >= 3) {
                      section.exhausted = true;
                    }
                  } else {
                    section.noProgressAttempts = 0;
                  }
                  section.attempts++;
                  streamBatches++;
                  applyMetrics();
                  current = current.copyWith(
                    model: usedModel.isEmpty ? current.model : usedModel,
                    generatedCount: streamGenerated,
                    completedBatches: streamBatches,
                    rejectedDuplicates: streamRejected,
                    updatedAt: _clock(),
                  );
                  await _operations.update(current);
                  onUpdate?.call(current);
                  if (_stopRequests.contains(current.id)) {
                    stopRequested = true;
                  }
                });
              } else if (!streamCompleted &&
                  fatalCode == null &&
                  !stopRequested &&
                  isRunActive()) {
                await stateMutex.run(() async {
                  if (!isRunActive()) return;
                  section.attempts++;
                  if (requestState.accepted == 0) {
                    section.noProgressAttempts++;
                    if (section.noProgressAttempts >= 3) {
                      section.exhausted = true;
                    }
                  } else {
                    section.noProgressAttempts = 0;
                  }
                  applyMetrics();
                  current = current.copyWith(
                    generatedCount: streamGenerated,
                    completedBatches: streamBatches,
                    rejectedDuplicates: streamRejected,
                    updatedAt: _clock(),
                  );
                  await _operations.update(current);
                  onUpdate?.call(current);
                });
              }
            } catch (error) {
              if (fatalCode == null) {
                fatalCode = 'unexpected';
                fatalDetail = '$error';
              }
            } finally {
              final int unused = requestState.localReserved;
              if (unused > 0) {
                requestState.localReserved = 0;
                ledger.release(unused);
              }
              section.active = false;
            }
          }

          _FastSectionState? pickSection() {
            for (int offset = 0; offset < sections.length; offset++) {
              final int idx = (nextSectionCursor + offset) % sections.length;
              final _FastSectionState section = sections[idx];
              if (!section.exhausted && !section.active) {
                nextSectionCursor = (idx + 1) % sections.length;
                return section;
              }
            }
            return null;
          }

          final List<_FastActiveRun> activeRuns = <_FastActiveRun>[];
          while (true) {
            if (!isRunActive()) break;
            if (_stopRequests.contains(current.id)) {
              stopRequested = true;
            }
            if (!stopRequested &&
                fatalCode == null &&
                !targetReached &&
                ledger.available > 0) {
              while (activeRuns.length < gate.maxParallel) {
                final int available = ledger.available;
                if (available <= 0) break;
                final _FastSectionState? section = pickSection();
                if (section == null) break;
                final int granted = ledger.reserve(
                  min(AppConstants.aiPipelineBatchSize, available),
                );
                if (granted <= 0) break;
                section.active = true;
                final _FastActiveRun run = _FastActiveRun(section);
                run.future = runFastRequest(section, granted).whenComplete(
                  () {
                    run.done = true;
                  },
                );
                activeRuns.add(run);
              }
            }
            if (activeRuns.isEmpty) break;
            final _FastActiveRun completedRun =
                await Future.any<_FastActiveRun>(
              activeRuns.map(
                (_FastActiveRun run) => run.future.then((_) => run),
              ),
            );
            activeRuns.removeWhere((_FastActiveRun run) => run.done);
            if (!completedRun.done) {
              activeRuns.remove(completedRun);
            }
          }
          await Future.wait<void>(
            activeRuns.map((_FastActiveRun run) => run.future),
          );

          if (fatalCode != null) {
            await fail(fatalCode!, fatalDetail);
            return current;
          }
          if (stopRequested || _stopRequests.contains(current.id)) {
            _consumeStop(current.id);
            return await pause();
          }
          applyMetrics();
          current = current.copyWith(
            status: AiGenerationStatus.completed,
            stage: AiGenerationStage.completed,
            generatedCount: streamGenerated,
            completedBatches: streamBatches,
            rejectedDuplicates: streamRejected,
            updatedAt: _clock(),
            finishedAt: _clock(),
            errorDetail: streamGenerated < current.requestedCount
                ? 'The source supported $streamGenerated of '
                    '${current.requestedCount} requested items.'
                : '',
          );
          await _operations.update(current);
          onUpdate?.call(current);
          return current;
        } finally {
          if (identical(_activeRunTokens[current.id], runToken)) {
            _activeRunTokens.remove(current.id);
          }
        }
      }

      await stage(AiGenerationStage.identifyingInformation);

      if (current.isAccuratePipeline) {
        KnowledgeMap map;
        try {
          final KnowledgeMapExtractionResult mapResult =
              await _knowledgeMap.extract(
            ownerId: current.materialId,
            sourceKind: current.sourceKind,
            sourceText: current.sourceKind == 'pdf' ? '' : current.sourceText,
            pdfBytes: sourceBytes,
            fileUri: current.sourceRemoteUri.isEmpty
                ? null
                : current.sourceRemoteUri,
            sourceTitle: current.sourceTitle,
            config: config,
            apiKey: apiKey,
            isCancelled: () => _stopRequests.contains(current.id),
          );
          requestCount += mapResult.requestCount;
          inputTokens += mapResult.inputTokens;
          outputTokens += mapResult.outputTokens;
          thinkingTokens += mapResult.thinkingTokens;
          cachedTokens += mapResult.cachedTokens;
          map = mapResult.map;
          current = current.copyWith(
            model: mapResult.model.isEmpty ? current.model : mapResult.model,
            totalPages: map.totalPages,
            currentPage: map.totalPages,
            completedPages: map.okPages.length,
            skippedPages: map.skippedPages,
            failedPages: map.failedPages,
          );
          applyMetrics();
          await _operations.update(current);
          onUpdate?.call(current);
        } on KnowledgeMapException catch (error) {
          if (error.code == 'paused') return await pause();
          await fail(_quotaAwareCode(error), error.detail);
          return current;
        } on AiException catch (error) {
          await fail(_quotaAwareCode(error), error.detail ?? '');
          return current;
        }
        if (_stopRequests.contains(current.id)) return await pause();

        GenerationPlan? plan = await _planStore.load(current.id);
        Set<String> done = await _planStore.loadDoneItemIds(current.id);
        if (plan == null) {
          plan = const GenerationAllocator().allocate(
            map: map,
            requestedCount: current.requestedCount,
            itemsPerRequest: AppConstants.aiPipelineBatchSize,
          );
          done = <String>{};
          await _planStore.save(
            operationId: current.id,
            plan: plan,
            doneItemIds: done,
          );
        }
        final List<String> quotes = <String>{
          ...map.quotes,
          for (final KnowledgeItem item in plan.allItems)
            if (item.quote.trim().isNotEmpty) item.quote.trim(),
        }.toList(growable: false);
        List<GenerationDraft> activeDrafts = current.isAccuratePipeline
            ? List<GenerationDraft>.of(await _draftStore.load(current.id))
            : <GenerationDraft>[];
        if (activeDrafts.isNotEmpty) {
          activeDrafts.removeWhere(
            (GenerationDraft draft) => done.contains(draft.item.id),
          );
          await _draftStore.save(current.id, activeDrafts);
          if (current.draftCount != activeDrafts.length) {
            current = current.copyWith(draftCount: activeDrafts.length);
            await _operations.update(current);
            onUpdate?.call(current);
          }
        }
        int streamGenerated = current.generatedCount;
        int streamBatches = current.completedBatches;
        int streamRejected = current.rejectedDuplicates;
        bool stopRequested = false;
        String? fatalCode;
        String fatalDetail = '';
        final _AdaptiveGate gate = _AdaptiveGate(
          maxParallel: plan.batches.length < AppConstants.aiPipelineMaxParallel
              ? (plan.batches.isEmpty ? 1 : plan.batches.length)
              : AppConstants.aiPipelineMaxParallel,
        );

        void addStream(AiStreamOutput output) {
          requestCount += output.requestCount;
          inputTokens += output.inputTokens;
          outputTokens += output.outputTokens;
          thinkingTokens += output.thinkingTokens;
          cachedTokens += output.cachedTokens;
        }

        Future<void> markDoneAndPersist(
          String itemId, {
          String? rejection,
          int count = 1,
        }) async {
          if (itemId.isNotEmpty) done.add(itemId);
          if (rejection != null && count > 0) {
            addRejection(rejection, count);
          }
          await _planStore.save(
            operationId: current.id,
            plan: plan!,
            doneItemIds: done,
          );
          applyMetrics();
          current = current.copyWith(
            generatedCount: streamGenerated,
            completedBatches: streamBatches,
            rejectedDuplicates: streamRejected,
            draftCount: activeDrafts.length,
          );
          await _operations.update(current);
          onUpdate?.call(current);
        }

        Future<void> removeDraft(String itemId) async {
          activeDrafts.removeWhere(
            (GenerationDraft draft) => draft.item.id == itemId,
          );
          await _draftStore.save(current.id, activeDrafts);
          applyMetrics();
          current = current.copyWith(
            generatedCount: streamGenerated,
            completedBatches: streamBatches,
            rejectedDuplicates: streamRejected,
            draftCount: activeDrafts.length,
          );
          await _operations.update(current);
          onUpdate?.call(current);
        }

        Future<void> dropDraft(GenerationDraft draft, String reason) async {
          activeDrafts.removeWhere(
            (GenerationDraft item) => item.item.id == draft.item.id,
          );
          await _draftStore.save(current.id, activeDrafts);
          await markDoneAndPersist(draft.item.id, rejection: reason);
        }

        Future<bool> saveCandidate(
          AiGeneratedQuestion candidate,
          KnowledgeItem item,
        ) async {
          await stage(AiGenerationStage.savingBank);
          final AiGenerationOperation operationOnInserted = current.copyWith(
            generatedCount: streamGenerated + 1,
            completedBatches: streamBatches,
            rejectedDuplicates: streamRejected,
            updatedAt: _clock(),
          );
          bool inserted = true;
          if (current.isFlashcards) {
            await _saveFlashcardBatch(
              bankId: bankId,
              materialId: current.materialId,
              questions: <AiGeneratedQuestion>[candidate],
              operationOnSaved: operationOnInserted,
            );
          } else {
            final QuestionInsertResult persisted =
                await _saveSingleGeneratedQuestion(
              operationId: current.id,
              bankId: bankId,
              materialId: current.materialId,
              question: candidate,
              externalId: '${current.id}-p${item.page}-${item.id}',
              operationOnInserted: operationOnInserted,
            );
            inserted = persisted.inserted;
          }
          if (!inserted) {
            streamRejected++;
            await markDoneAndPersist(item.id, rejection: 'duplicate');
            return false;
          }
          streamGenerated++;
          done.add(item.id);
          markFirstQuestionIfNeeded(streamGenerated);
          current = current.copyWith(
            generatedCount: streamGenerated,
            completedBatches: streamBatches,
            rejectedDuplicates: streamRejected,
            draftCount: activeDrafts.length,
          );
          await _operations.persistPageProgress(current);
          await _planStore.save(
            operationId: current.id,
            plan: plan!,
            doneItemIds: done,
          );
          applyMetrics();
          current = current.copyWith(
            generatedCount: streamGenerated,
            completedBatches: streamBatches,
            rejectedDuplicates: streamRejected,
            draftCount: activeDrafts.length,
          );
          await _operations.persistPageProgress(current);
          onUpdate?.call(current);
          return true;
        }

        Future<
            ({
              KnowledgeItem? item,
              AiGeneratedQuestion? candidate,
              String? reason,
            })> validateRowCore(
          Map<String, Object?> row,
          AiGenerationRequest request,
          Map<String, KnowledgeItem> itemsById,
        ) async {
          final String itemId =
              row['itemId'] is String ? (row['itemId'] as String).trim() : '';
          final int? page = row['page'] is int ? row['page'] as int : null;
          final KnowledgeItem? item = itemsById[itemId];
          if (item == null) {
            return (item: null, candidate: null, reason: 'invalid');
          }
          if (page == null || page != item.page) {
            return (item: item, candidate: null, reason: 'invalid');
          }
          await stage(AiGenerationStage.validatingQuestions);
          AiGeneratedQuestion? candidate;
          if (current.isFlashcards) {
            final AiFlashcardParseResult parsed = _parser.parseFlashcards(
              jsonEncode(<String, Object?>{
                'cards': <Object?>[row],
              }),
            );
            if (parsed.cards.isNotEmpty && parsed.issues.isEmpty) {
              final AiGeneratedFlashcard card = parsed.cards.single;
              candidate = AiGeneratedQuestion(
                question: card.front,
                correctAnswer: card.back,
                explanation: card.explanation,
                learningObjective: card.learningObjective,
                questionType: AiQuestionType.multipleChoice,
                difficulty: current.difficulty,
                sourcePage: item.page,
                sourceReference: item.id,
                sourceItemId: item.id,
              );
            }
          } else {
            final AiBatchParseResult parsed = _parser.parse(
              raw: jsonEncode(<String, Object?>{
                'questions': <Object?>[row],
              }),
              request: request,
            );
            if (parsed.questions.isNotEmpty && parsed.issues.isEmpty) {
              candidate = parsed.questions.single.copyWith(
                sourcePage: item.page,
                sourceReference: item.id,
                sourceItemId: item.id,
              );
            }
          }
          if (candidate == null) {
            return (item: item, candidate: null, reason: 'invalid');
          }
          if (candidate.questionType == AiQuestionType.multipleChoice &&
              candidate.options.length == 4) {
            final Question temp = Question(
              bankId: bankId,
              externalId: item.id,
              text: candidate.question,
              options: <QuestionOption>[
                for (int i = 0; i < candidate.options.length; i++)
                  QuestionOption(position: i, text: candidate.options[i]),
              ],
              correctAnswerIndex: candidate.correctAnswerIndex,
            );
            final ShuffledQuestion shuffled =
                const OptionShuffler().shuffle(temp);
            candidate = candidate.copyWith(
              options: <String>[
                for (final QuestionOption option in shuffled.question.options)
                  option.text,
              ],
              correctAnswerIndex: shuffled.question.correctAnswerIndex,
            );
          }
          return (item: item, candidate: candidate, reason: null);
        }

        Future<void> handleRow(
          Map<String, Object?> row,
          AiGenerationRequest request,
          Map<String, KnowledgeItem> itemsById, {
          required int batchIndex,
          required List<GenerationDraft> batchDrafts,
        }) async {
          final result = await validateRowCore(row, request, itemsById);
          final KnowledgeItem? item = result.item;
          if (item == null) {
            addRejection('invalid', 1);
            return;
          }
          if (result.candidate == null) {
            await markDoneAndPersist(item.id, rejection: 'invalid');
            return;
          }
          if (done.contains(item.id)) {
            streamRejected++;
            await markDoneAndPersist(item.id, rejection: 'duplicate');
            return;
          }
          if (activeDrafts.any(
            (GenerationDraft draft) => draft.item.id == item.id,
          )) {
            streamRejected++;
            addRejection('duplicate', 1);
            applyMetrics();
            current = current.copyWith(
              generatedCount: streamGenerated,
              completedBatches: streamBatches,
              rejectedDuplicates: streamRejected,
              draftCount: activeDrafts.length,
            );
            await _operations.update(current);
            onUpdate?.call(current);
            return;
          }
          final List<AiGeneratedQuestion> deduped = _deduplicator.filter(
            <AiGeneratedQuestion>[result.candidate!],
            existing: existing,
          );
          if (deduped.isEmpty) {
            streamRejected++;
            await markDoneAndPersist(item.id, rejection: 'duplicate');
            return;
          }
          final AiGeneratedQuestion candidate = deduped.single;
          existing.add(DedupeRecord.fromGenerated(candidate));
          tested.add(
            _testedLabel(
              question: candidate.question,
              objective: candidate.learningObjective,
              answer: candidate.answerText,
            ),
          );
          if (current.isAccuratePipeline) {
            final GenerationDraft draft = GenerationDraft(
              item: item,
              candidate: candidate,
              batchIndex: batchIndex,
            );
            batchDrafts.add(draft);
            activeDrafts.add(draft);
            await _draftStore.save(current.id, activeDrafts);
            applyMetrics();
            current = current.copyWith(
              generatedCount: streamGenerated,
              completedBatches: streamBatches,
              rejectedDuplicates: streamRejected,
              draftCount: activeDrafts.length,
            );
            await _operations.update(current);
            onUpdate?.call(current);
          } else {
            await saveCandidate(candidate, item);
          }
        }

        Future<bool> streamItems({
          required List<KnowledgeItem> items,
          required int batchIndex,
          required Future<void> Function(
            Map<String, Object?> row,
            Map<String, KnowledgeItem> itemsById,
            AiGenerationRequest request,
          ) onRow,
        }) async {
          if (stopRequested || fatalCode != null) return false;
          final Map<String, KnowledgeItem> itemsById = <String, KnowledgeItem>{
            for (final KnowledgeItem item in items) item.id: item,
          };
          final AiGenerationRequest request = AiGenerationRequest(
            materialId: current.materialId,
            materialTitle: current.materialTitle,
            questionType: current.questionType,
            questionCount: items.length,
            difficulty: current.difficulty,
            outputLanguage: current.outputLanguage,
            lectureTitle: current.sourceTitle,
            sourceKind: current.sourceKind,
            sourceText: '',
            sourceLanguage: current.sourceLanguage,
            targetLanguage: current.targetLanguage,
            resourceKind: current.resourceKind,
            sourceQuotes: quotes,
            pipelineMode: current.pipelineMode,
          );
          final String prompt = _promptEngine.buildKnowledgeGenerationPrompt(
            request: request,
            items: items,
            batchNumber: batchIndex,
            batchCount: plan!.batches.length,
          );
          final IncrementalJsonArrayParser streamParser =
              IncrementalJsonArrayParser(
            arrayKey: current.isFlashcards ? 'cards' : 'questions',
          );
          int attempts = 0;
          const int maxRateLimitAttempts = 4;
          while (true) {
            if (stopRequested || fatalCode != null) return false;
            attempts++;
            try {
              await stage(AiGenerationStage.generatingQuestions);
              final AiStreamOutput output =
                  await _ai.generateQuestionsStreaming(
                config: config,
                apiKey: apiKey,
                prompt: prompt,
                responseJsonSchema: _promptEngine.knowledgeResponseSchema(
                  current.questionType,
                  flashcards: current.isFlashcards,
                ),
                thinkingLevel: AiService.resolveConfiguredThinkingLevel(
                  config: config,
                  type: current.questionType,
                  flashcards: current.isFlashcards,
                ),
                isCancelled: () =>
                    stopRequested || _stopRequests.contains(current.id),
                onText: (String delta) async {
                  final List<Map<String, Object?>> rows =
                      streamParser.feed(delta);
                  for (final Map<String, Object?> row in rows) {
                    if (stopRequested || _stopRequests.contains(current.id)) {
                      stopRequested = true;
                      break;
                    }
                    await onRow(row, itemsById, request);
                  }
                },
              );
              addStream(output);
              if (output.cancelled ||
                  stopRequested ||
                  _stopRequests.contains(current.id)) {
                stopRequested = true;
                return false;
              }
              if (streamParser.error != null) {
                fatalCode = 'invalidResponse';
                fatalDetail = streamParser.error!;
                return false;
              }
              return true;
            } on AiException catch (error) {
              requestCount++;
              if (error.code == 'quota' &&
                  !error.dailyQuota &&
                  (error.retryAfter != null || error.perMinuteQuota) &&
                  attempts < maxRateLimitAttempts) {
                gate.setMaxParallel(1);
                await _delay(
                  error.retryAfter ?? const Duration(seconds: 1),
                );
                if (stopRequested || _stopRequests.contains(current.id)) {
                  stopRequested = true;
                  return false;
                }
                continue;
              }
              fatalCode = _quotaAwareCode(error);
              fatalDetail = error.detail ?? '';
              return false;
            }
          }
        }

        Future<Map<String, String?>> verifyDrafts(
          List<GenerationDraft> drafts,
        ) async {
          final Map<String, KnowledgeItem> itemsById = <String, KnowledgeItem>{
            for (final GenerationDraft draft in drafts)
              draft.item.id: draft.item,
          };
          final _VerificationRunResult result = await _verifyCandidates(
            candidates: <AiGeneratedQuestion>[
              for (final GenerationDraft draft in drafts) draft.candidate,
            ],
            itemsById: itemsById,
            config: config,
            apiKey: apiKey,
          );
          requestCount += result.requestCount;
          inputTokens += result.inputTokens;
          outputTokens += result.outputTokens;
          thinkingTokens += result.thinkingTokens;
          cachedTokens += result.cachedTokens;
          applyMetrics();
          return result.decisions;
        }

        Future<void> finalizeDrafts(List<GenerationDraft> drafts) async {
          if (drafts.isEmpty || stopRequested || fatalCode != null) return;
          final Map<String, String?> decisions = await verifyDrafts(drafts);
          final List<GenerationDraft> failed = <GenerationDraft>[];
          for (final GenerationDraft draft in drafts) {
            if (stopRequested || fatalCode != null) return;
            final String? reason = decisions.containsKey(draft.item.id)
                ? decisions[draft.item.id]
                : 'verifierFailure';
            if (reason == null) {
              await saveCandidate(draft.candidate, draft.item);
              await removeDraft(draft.item.id);
            } else {
              failed.add(draft);
            }
          }
          if (failed.isEmpty || stopRequested || fatalCode != null) return;
          // A failed draft must not block its own replacement as a duplicate.
          for (final GenerationDraft draft in failed) {
            existing.removeWhere(
              (DedupeRecord record) =>
                  record.question == draft.candidate.question &&
                  record.answer == draft.candidate.answerText,
            );
          }
          final Map<String, AiGeneratedQuestion> regenerated =
              <String, AiGeneratedQuestion>{};
          final List<KnowledgeItem> failedItems = <KnowledgeItem>[
            for (final GenerationDraft draft in failed) draft.item,
          ];
          final bool streamed = await streamItems(
            items: failedItems,
            batchIndex: failed.first.batchIndex,
            onRow: (
              Map<String, Object?> row,
              Map<String, KnowledgeItem> itemsById,
              AiGenerationRequest request,
            ) async {
              final result = await validateRowCore(row, request, itemsById);
              final KnowledgeItem? item = result.item;
              final AiGeneratedQuestion? candidate = result.candidate;
              if (item == null || candidate == null) return;
              if (regenerated.containsKey(item.id)) return;
              final List<AiGeneratedQuestion> deduped = _deduplicator.filter(
                <AiGeneratedQuestion>[candidate],
                existing: existing,
              );
              if (deduped.isEmpty) return;
              regenerated[item.id] = deduped.single;
              existing.add(DedupeRecord.fromGenerated(deduped.single));
              tested.add(
                _testedLabel(
                  question: deduped.single.question,
                  objective: deduped.single.learningObjective,
                  answer: deduped.single.answerText,
                ),
              );
            },
          );
          if (!streamed || stopRequested || fatalCode != null) return;
          final List<GenerationDraft> regenDrafts = <GenerationDraft>[];
          for (final GenerationDraft draft in failed) {
            final AiGeneratedQuestion? candidate = regenerated[draft.item.id];
            if (candidate == null) {
              await dropDraft(
                draft,
                decisions[draft.item.id] ?? 'verifierFailure',
              );
            } else {
              final GenerationDraft updated = draft.copyWith(
                candidate: candidate,
                regenerateAttempted: true,
              );
              final int index = activeDrafts.indexWhere(
                (GenerationDraft item) => item.item.id == draft.item.id,
              );
              if (index >= 0) activeDrafts[index] = updated;
              await _draftStore.save(current.id, activeDrafts);
              regenDrafts.add(updated);
            }
          }
          if (regenDrafts.isEmpty || stopRequested || fatalCode != null) return;
          final Map<String, String?> secondDecisions =
              await verifyDrafts(regenDrafts);
          for (final GenerationDraft draft in regenDrafts) {
            if (stopRequested || fatalCode != null) return;
            final String? reason = secondDecisions.containsKey(draft.item.id)
                ? secondDecisions[draft.item.id]
                : 'verifierFailure';
            if (reason == null) {
              await saveCandidate(draft.candidate, draft.item);
              await removeDraft(draft.item.id);
            } else {
              await dropDraft(draft, reason);
            }
          }
        }

        Future<void> processBatch(AllocationBatch batch) async {
          if (stopRequested || fatalCode != null) return;
          final List<KnowledgeItem> remaining = batch.items
              .where((KnowledgeItem item) => !done.contains(item.id))
              .toList(growable: false);
          if (remaining.isEmpty) return;
          final List<GenerationDraft> batchDrafts = <GenerationDraft>[];
          final bool streamed = await streamItems(
            items: remaining,
            batchIndex: batch.index,
            onRow: (
              Map<String, Object?> row,
              Map<String, KnowledgeItem> itemsById,
              AiGenerationRequest request,
            ) async {
              await handleRow(
                row,
                request,
                itemsById,
                batchIndex: batch.index,
                batchDrafts: batchDrafts,
              );
            },
          );
          if (!streamed || stopRequested || fatalCode != null) return;
          if (current.isAccuratePipeline && batchDrafts.isNotEmpty) {
            if (stopRequested || _stopRequests.contains(current.id)) {
              stopRequested = true;
              return;
            }
            await finalizeDrafts(batchDrafts);
            if (fatalCode != null || stopRequested) return;
            if (_stopRequests.contains(current.id)) {
              stopRequested = true;
              return;
            }
          }
          final List<KnowledgeItem> missing = remaining
              .where((KnowledgeItem item) => !done.contains(item.id))
              .toList(growable: false);
          if (missing.isNotEmpty) {
            for (final KnowledgeItem item in missing) {
              done.add(item.id);
              activeDrafts.removeWhere(
                (GenerationDraft draft) => draft.item.id == item.id,
              );
            }
            await _draftStore.save(current.id, activeDrafts);
            addRejection('insufficient', missing.length);
          }
          await _planStore.save(
            operationId: current.id,
            plan: plan!,
            doneItemIds: done,
          );
          streamBatches++;
          applyMetrics();
          current = current.copyWith(
            generatedCount: streamGenerated,
            completedBatches: streamBatches,
            rejectedDuplicates: streamRejected,
            draftCount: activeDrafts.length,
          );
          await _operations.update(current);
          onUpdate?.call(current);
        }

        if (current.isAccuratePipeline && activeDrafts.isNotEmpty) {
          final List<GenerationDraft> pending =
              List<GenerationDraft>.of(activeDrafts);
          await finalizeDrafts(pending);
          if (fatalCode != null) {
            await fail(fatalCode!, fatalDetail);
            return current;
          }
          if (stopRequested || _stopRequests.contains(current.id)) {
            _consumeStop(current.id);
            return await pause();
          }
        }

        int nextBatch = 0;
        Future<void> worker() async {
          while (true) {
            if (stopRequested || fatalCode != null) break;
            await gate.acquire();
            if (stopRequested || fatalCode != null) {
              gate.release();
              break;
            }
            if (nextBatch >= plan!.batches.length) {
              gate.release();
              break;
            }
            final AllocationBatch batch = plan.batches[nextBatch++];
            try {
              await processBatch(batch);
            } finally {
              gate.release();
            }
          }
        }

        final int workerCount = plan.batches.isEmpty
            ? 0
            : (plan.batches.length < AppConstants.aiPipelineMaxParallel
                ? plan.batches.length
                : AppConstants.aiPipelineMaxParallel);
        await Future.wait(<Future<void>>[
          for (int i = 0; i < workerCount; i++) worker(),
        ]);
        if (fatalCode != null) {
          await fail(fatalCode!, fatalDetail);
          return current;
        }
        if (stopRequested || _stopRequests.contains(current.id)) {
          _consumeStop(current.id);
          return await pause();
        }
        applyMetrics();
        current = current.copyWith(
          status: AiGenerationStatus.completed,
          stage: AiGenerationStage.completed,
          generatedCount: streamGenerated,
          completedBatches: streamBatches,
          rejectedDuplicates: streamRejected,
          updatedAt: _clock(),
          finishedAt: _clock(),
          errorDetail: streamGenerated < current.requestedCount
              ? 'The source supported $streamGenerated of '
                  '${current.requestedCount} requested items.'
              : '',
        );
        await _operations.update(current);
        onUpdate?.call(current);
        return current;
      }

      List<String> sourceQuotes = const <String>[];
      if (current.sourceKind == 'pdf' &&
          !current.isFlashcards &&
          (current.questionType == AiQuestionType.definitions ||
              current.questionType == AiQuestionType.translationWriting)) {
        try {
          final KnowledgeMapExtractionResult mapResult =
              await _knowledgeMap.extract(
            ownerId: current.materialId,
            sourceKind: 'pdf',
            pdfBytes: sourceBytes,
            fileUri: current.sourceRemoteUri.isEmpty
                ? null
                : current.sourceRemoteUri,
            sourceTitle: current.sourceTitle,
            config: config,
            apiKey: apiKey,
            isCancelled: () => _stopRequests.contains(current.id),
          );
          requestCount += mapResult.requestCount;
          inputTokens += mapResult.inputTokens;
          outputTokens += mapResult.outputTokens;
          thinkingTokens += mapResult.thinkingTokens;
          cachedTokens += mapResult.cachedTokens;
          sourceQuotes = mapResult.map.quotes;
          current = current.copyWith(
            model: mapResult.model.isEmpty ? current.model : mapResult.model,
            totalPages: mapResult.map.totalPages,
            currentPage: mapResult.map.totalPages,
            completedPages: mapResult.map.okPages.length,
            skippedPages: mapResult.map.skippedPages,
            failedPages: mapResult.map.failedPages,
          );
          applyMetrics();
          await _operations.update(current);
          onUpdate?.call(current);
        } on KnowledgeMapException catch (error) {
          if (error.code == 'paused') return await pause();
          await fail(_quotaAwareCode(error), error.detail);
          return current;
        } on AiException catch (error) {
          await fail(_quotaAwareCode(error), error.detail ?? '');
          return current;
        }
      }

      // Native PDF requests must carry the PDF itself (inlineData/fileUri),
      // never hand-written extractor text. Page-by-page processing is used for
      // form-feed separated text sources only.
      final bool usePageProcessing =
          current.sourceKind != 'pdf' && current.sourceText.contains('\f');
      if (usePageProcessing) {
        const SourcePageExtractor extractor = SourcePageExtractor();
        final String fingerprint = extractor.fingerprintFor(
          sourceKind: current.sourceKind,
          sourceText: current.sourceText,
          pdfBytes: sourceBytes,
        );
        final PersistedPageDocument? persisted = await _pageStore.loadContent(
          fingerprint: fingerprint,
          ownerId: current.materialId,
        );
        final PageExtractionResult extraction;
        if (persisted != null) {
          extraction = PageExtractionResult(
            sourceFingerprint: fingerprint,
            pages: persisted.pages,
            extractionVersion: persisted.extractionVersion,
          );
        } else {
          extraction = await extractor.extract(
            sourceKind: current.sourceKind,
            sourceText: current.sourceText,
            pdfBytes: sourceBytes,
            sourceTitle: current.sourceTitle,
          );
          if (extraction.pages.isEmpty) {
            throw const AiGenerationException('missingSource');
          }
          await _pageStore.saveContent(
            extraction: extraction,
            pages: extraction.pages,
            sourceKind: current.sourceKind,
            sourceTitle: current.sourceTitle,
            ownerId: current.materialId,
          );
        }
        final Map<int, PageProgressEntry> progress =
            await _pageStore.loadProgress(
          operationId: current.id,
          ownerId: current.materialId,
        );
        final List<SourcePage> previousPages =
            _pageStore.applyProgress(extraction.pages, progress);
        if (!_pageStore.beginJob(fingerprint, ownerId: current.materialId)) {
          throw const AiGenerationException('pageJobAlreadyRunning');
        }
        Future<void> updatePageProgress(List<SourcePage> pages) async {
          int currentPage = 0;
          int completed = 0;
          int skipped = 0;
          int failed = 0;
          for (final SourcePage page in pages) {
            if (page.status == SourcePageStatus.completed) completed++;
            if (page.status == SourcePageStatus.skipped) skipped++;
            if (page.status == SourcePageStatus.failed) failed++;
            if (page.status != SourcePageStatus.pending &&
                page.pageNumber > currentPage) {
              currentPage = page.pageNumber;
            }
          }
          current = current.copyWith(
            totalPages: pages.length,
            currentPage: currentPage,
            completedPages: completed,
            skippedPages: skipped,
            failedPages: failed,
          );
          await _operations.update(current);
          onUpdate?.call(current);
        }

        await updatePageProgress(
          previousPages.isNotEmpty ? previousPages : extraction.pages,
        );
        int pageGenerated = current.generatedCount;
        int pageBatches = current.completedBatches;
        int pageRejected = current.rejectedDuplicates;
        final List<String> pageTested = List<String>.of(tested);
        late final PageProcessingResult result;
        try {
          result = await PageByPageProcessor(
            maxConcurrency: _pageConcurrency,
          ).process(
            pages: extraction.pages,
            requestedCount: current.requestedCount,
            existing: existing,
            previousPages: previousPages,
            isCancelled: () => _stopRequests.contains(current.id),
            isFatalError: (Object error) =>
                error is AiGenerationException &&
                _fatalGenerationCodes.contains(error.code),
            onPagesChanged: (List<SourcePage> pages) async {
              await _pageStore.saveProgress(
                operationId: current.id,
                pages: pages,
                ownerId: current.materialId,
              );
              await updatePageProgress(pages);
            },
            generatePageWithQuota: (SourcePage page, int quota) async {
              final int remaining = min(
                quota,
                current.requestedCount - pageGenerated,
              );
              if (remaining <= 0) return const <AiGeneratedQuestion>[];
              final List<AiGeneratedQuestion> candidates =
                  <AiGeneratedQuestion>[];
              int attempts = 0;
              final int maxPageAttempts =
                  (remaining / AppConstants.aiBatchSize).ceil() + 2;
              while (
                  candidates.length < remaining && attempts < maxPageAttempts) {
                if (_stopRequests.contains(current.id)) break;
                attempts++;
                final int batchSize = min(
                    AppConstants.aiBatchSize, remaining - candidates.length);
                final AiGenerationRequest pageRequest = AiGenerationRequest(
                  materialId: current.materialId,
                  materialTitle: current.materialTitle,
                  questionType: current.questionType,
                  questionCount: current.requestedCount,
                  difficulty: current.difficulty,
                  outputLanguage: current.outputLanguage,
                  lectureTitle: current.sourceTitle,
                  sourceKind: 'text',
                  sourceText: page.text,
                  sourceLanguage: current.sourceLanguage,
                  targetLanguage: current.targetLanguage,
                  resourceKind: current.resourceKind,
                  sourceQuotes: sourceQuotes,
                );
                await stage(AiGenerationStage.generatingQuestions);
                String raw;
                String usedModel = current.model;
                try {
                  final AiGenerationOutput output =
                      await _ai.generateQuestionsDetailed(
                    config: config,
                    apiKey: apiKey,
                    prompt: current.isFlashcards
                        ? _promptEngine.buildFlashcardRequest(
                            request: pageRequest,
                            batchNumber: pageBatches + attempts,
                            batchCount: max(1, maxPageAttempts),
                            batchSize: batchSize,
                            alreadyTested: pageTested.length > 250
                                ? pageTested.sublist(pageTested.length - 250)
                                : pageTested,
                          )
                        : _promptEngine.buildRequest(
                            request: pageRequest,
                            batchNumber: pageBatches + attempts,
                            batchCount: max(1, maxPageAttempts),
                            batchSize: batchSize,
                            alreadyTested: pageTested.length > 250
                                ? pageTested.sublist(pageTested.length - 250)
                                : pageTested,
                          ),
                    responseJsonSchema: current.isFlashcards
                        ? _promptEngine.flashcardResponseSchema()
                        : _promptEngine.responseSchema(current.questionType),
                    thinkingLevel: AiService.resolveConfiguredThinkingLevel(
                      config: config,
                      type: current.questionType,
                      flashcards: current.isFlashcards,
                    ),
                  );
                  raw = output.text;
                  usedModel = output.model;
                  addOutput(output);
                } on AiException catch (error) {
                  requestCount++;
                  throw AiGenerationException(
                    _quotaAwareCode(error),
                    detail: error.detail ?? '',
                  );
                }
                if (usedModel != current.model) {
                  current = current.copyWith(model: usedModel);
                  await _operations.update(current);
                  onUpdate?.call(current);
                }
                await stage(AiGenerationStage.validatingQuestions);
                List<AiGeneratedQuestion> parsedCandidates =
                    const <AiGeneratedQuestion>[];
                List<String> issues = const <String>[];
                bool sourceExhausted = false;
                if (current.isFlashcards) {
                  final AiFlashcardParseResult parsed =
                      _parser.parseFlashcards(raw);
                  issues = parsed.issues;
                  parsedCandidates = <AiGeneratedQuestion>[
                    for (final AiGeneratedFlashcard card in parsed.cards)
                      AiGeneratedQuestion(
                        question: card.front,
                        correctAnswer: card.back,
                        explanation: card.explanation,
                        learningObjective: card.learningObjective,
                        questionType: AiQuestionType.multipleChoice,
                        difficulty: current.difficulty,
                      ),
                  ];
                } else {
                  final AiBatchParseResult parsed = _parser.parse(
                    raw: raw,
                    request: pageRequest,
                  );
                  issues = parsed.issues;
                  parsedCandidates = parsed.questions;
                  sourceExhausted = parsed.sourceExhausted;
                }
                if (issues.isNotEmpty) {
                  addRejection('invalid', issues.length);
                }
                if (parsedCandidates.isEmpty) {
                  if (sourceExhausted) break;
                  if (issues.isNotEmpty) {
                    // Valid candidates already accepted for this page are
                    // preserved; a later malformed batch cannot make them
                    // disappear.
                    if (candidates.isNotEmpty) break;
                    throw AiGenerationException(
                      'invalidResponse',
                      detail: issues.take(3).join(' '),
                    );
                  }
                  break;
                }
                final List<AiGeneratedQuestion> newCandidates =
                    _deduplicator.filter(
                  parsedCandidates,
                  existing: <DedupeRecord>[
                    ...existing,
                    ...candidates.map(DedupeRecord.fromGenerated),
                  ],
                );
                final int duplicateCandidates =
                    parsedCandidates.length - newCandidates.length;
                if (duplicateCandidates > 0) {
                  pageRejected += duplicateCandidates;
                  addRejection('duplicate', duplicateCandidates);
                }
                if (newCandidates.isEmpty) break;
                for (final AiGeneratedQuestion question in newCandidates) {
                  if (candidates.length >= remaining) break;
                  candidates.add(question);
                }
                if (parsedCandidates.length < batchSize) break;
              }
              return candidates;
            },
            onPagePersisted:
                (SourcePage page, List<AiGeneratedQuestion> accepted) async {
              await stage(AiGenerationStage.savingBank);
              final int toSave = min(
                accepted.length,
                current.requestedCount - pageGenerated,
              );
              final List<AiGeneratedQuestion> saving =
                  accepted.take(toSave).toList(growable: false);
              int inserted = saving.length;
              int dbDuplicates = 0;
              if (current.isFlashcards) {
                final AiGenerationOperation operationOnSaved = current.copyWith(
                  generatedCount: pageGenerated + saving.length,
                  completedBatches: pageBatches + (saving.isEmpty ? 0 : 1),
                  rejectedDuplicates: pageRejected,
                  updatedAt: _clock(),
                );
                await _saveFlashcardBatch(
                  bankId: bankId,
                  materialId: current.materialId,
                  questions: saving,
                  operationOnSaved: operationOnSaved,
                );
              } else {
                final ({int inserted, int duplicates}) persisted =
                    await _saveBatch(
                  operationId: current.id,
                  batchNumber: pageBatches + 1,
                  bankId: bankId,
                  materialId: current.materialId,
                  questions: saving,
                  operationBeforeInsert: current,
                  generatedBefore: pageGenerated,
                  rejectedBefore: pageRejected,
                  batchesBefore: pageBatches,
                  pageNumber: page.pageNumber,
                );
                inserted = persisted.inserted;
                dbDuplicates = persisted.duplicates;
              }
              if (dbDuplicates > 0) {
                pageRejected += dbDuplicates;
                addRejection('duplicate', dbDuplicates);
              }
              pageGenerated += inserted;
              if (inserted > 0) pageBatches++;
              markFirstQuestionIfNeeded(pageGenerated);
              for (final AiGeneratedQuestion question in saving) {
                pageTested.add(
                  _testedLabel(
                    question: question.question,
                    objective: question.learningObjective,
                    answer: question.answerText,
                  ),
                );
              }
              applyMetrics();
              current = current.copyWith(
                generatedCount: pageGenerated,
                completedBatches: pageBatches,
                rejectedDuplicates: pageRejected,
              );
              await _operations.persistPageProgress(current);
              onUpdate?.call(current);
              return inserted;
            },
          );
        } finally {
          _pageStore.endJob(fingerprint, ownerId: current.materialId);
        }
        await _pageStore.saveProgress(
          operationId: current.id,
          pages: result.pages,
          ownerId: current.materialId,
        );
        if (result.rejectedDuplicates > 0) {
          addRejection('duplicate', result.rejectedDuplicates);
        }
        pageRejected = current.rejectedDuplicates + result.rejectedDuplicates;
        applyMetrics();
        current = current.copyWith(
          generatedCount: current.generatedCount,
          completedBatches: current.completedBatches,
          rejectedDuplicates: pageRejected,
        );
        await updatePageProgress(result.pages);
        await _operations.update(current);
        onUpdate?.call(current);
        if (_consumeStop(current.id) || result.cancelled) return await pause();
        if (result.hasFailedPages || result.hasPendingPages) {
          final List<String> failed = result.pages
              .where((SourcePage p) => p.status == SourcePageStatus.failed)
              .map((SourcePage p) => 'page ${p.pageNumber}: ${p.error}')
              .toList(growable: false);
          await fail(
            'pageProcessingIncomplete',
            failed.isEmpty
                ? 'Some pages were not processed.'
                : failed.take(3).join(' '),
          );
          return current;
        }
        applyMetrics();
        current = current.copyWith(
          status: AiGenerationStatus.completed,
          stage: AiGenerationStage.completed,
          generatedCount: current.generatedCount,
          completedBatches: current.completedBatches,
          rejectedDuplicates: pageRejected,
          updatedAt: _clock(),
          finishedAt: _clock(),
          errorDetail: current.generatedCount < current.requestedCount
              ? 'The source supported ${current.generatedCount} of '
                  '${current.requestedCount} requested items.'
              : '',
        );
        await _operations.update(current);
        onUpdate?.call(current);
        return current;
      }

      int generated = current.generatedCount;
      int batches = current.completedBatches;
      int rejected = current.rejectedDuplicates;
      int attempts = 0;
      int maxBatches =
          (current.requestedCount / AppConstants.aiBatchSize).ceil() + 4;
      if (chunks.length > maxBatches) maxBatches = chunks.length;

      while (generated < current.requestedCount && attempts < maxBatches) {
        if (_consumeStop(current.id)) return await pause();
        attempts++;
        final int remaining = current.requestedCount - generated;
        final int batchSize = min(AppConstants.aiBatchSize, remaining);
        final int chunkIndex =
            chunks.isEmpty ? 0 : (attempts - 1) % chunks.length;
        final String sourceForBatch = chunks.length > 1
            ? '[Source section ${chunkIndex + 1} of ${chunks.length}]\n'
                '${chunks[chunkIndex]}'
            : (chunks.isEmpty ? current.sourceText : chunks.first);
        final AiGenerationRequest request = AiGenerationRequest(
          materialId: current.materialId,
          materialTitle: current.materialTitle,
          questionType: current.questionType,
          questionCount: current.requestedCount,
          difficulty: current.difficulty,
          outputLanguage: current.outputLanguage,
          lectureTitle: current.sourceTitle,
          sourceKind: current.sourceKind,
          sourceText: current.sourceKind == 'pdf' ? '' : sourceForBatch,
          pdfBytes: inlinePdf,
          pdfFilename: current.sourceTitle,
          sourceLanguage: current.sourceLanguage,
          targetLanguage: current.targetLanguage,
          resourceKind: current.resourceKind,
          sourceQuotes: sourceQuotes,
        );
        await stage(AiGenerationStage.generatingQuestions);
        String raw;
        String usedModel = current.model;
        try {
          final AiGenerationOutput output = await _ai.generateQuestionsDetailed(
            config: config,
            apiKey: apiKey,
            prompt: current.isFlashcards
                ? _promptEngine.buildFlashcardRequest(
                    request: request,
                    batchNumber: batches + 1,
                    batchCount: max(1, maxBatches),
                    batchSize: batchSize,
                    alreadyTested: tested.length > 250
                        ? tested.sublist(tested.length - 250)
                        : tested,
                  )
                : _promptEngine.buildRequest(
                    request: request,
                    batchNumber: batches + 1,
                    batchCount: max(1, maxBatches),
                    batchSize: batchSize,
                    alreadyTested: tested.length > 250
                        ? tested.sublist(tested.length - 250)
                        : tested,
                  ),
            pdfBytes: inlinePdf,
            pdfFilename: current.sourceTitle,
            responseJsonSchema: current.isFlashcards
                ? _promptEngine.flashcardResponseSchema()
                : _promptEngine.responseSchema(current.questionType),
            fileUri: current.sourceRemoteUri.isEmpty
                ? null
                : current.sourceRemoteUri,
            fileMimeType: 'application/pdf',
            thinkingLevel: AiService.resolveConfiguredThinkingLevel(
              config: config,
              type: current.questionType,
              flashcards: current.isFlashcards,
            ),
          );
          raw = output.text;
          usedModel = output.model;
          addOutput(output);
        } on AiException catch (error) {
          requestCount++;
          if (_consumeStop(current.id)) return await pause();
          await fail(_quotaAwareCode(error), error.detail ?? '');
          return current;
        }
        if (_consumeStop(current.id)) return await pause();
        if (usedModel != current.model) {
          current = current.copyWith(model: usedModel);
          await _operations.update(current);
          onUpdate?.call(current);
        }

        await stage(AiGenerationStage.validatingQuestions);
        List<AiGeneratedQuestion> candidates = const <AiGeneratedQuestion>[];
        List<String> issues = const <String>[];
        bool sourceExhausted = false;
        if (current.isFlashcards) {
          final AiFlashcardParseResult parsed = _parser.parseFlashcards(raw);
          issues = parsed.issues;
          candidates = <AiGeneratedQuestion>[
            for (final AiGeneratedFlashcard card in parsed.cards)
              AiGeneratedQuestion(
                question: card.front,
                correctAnswer: card.back,
                explanation: card.explanation,
                learningObjective: card.learningObjective,
                questionType: AiQuestionType.multipleChoice,
                difficulty: current.difficulty,
              ),
          ];
        } else {
          final AiBatchParseResult parsed = _parser.parse(
            raw: raw,
            request: request,
          );
          issues = parsed.issues;
          candidates = parsed.questions;
          sourceExhausted = parsed.sourceExhausted;
        }
        if (issues.isNotEmpty) {
          addRejection('invalid', issues.length);
        }
        if (candidates.isEmpty) {
          if (issues.isNotEmpty) {
            // One malformed batch does not destroy already saved batches.
            current = current.copyWith(
              errorDetail: issues.take(3).join(' '),
            );
          }
          // An explicit valid empty questions array means the source cannot
          // support more items. This applies to every content type (for
          // example a source with fewer English terms than requested); keep
          // every valid item already saved and finish with the partial note.
          if (sourceExhausted) break;
          if (attempts >= maxBatches) {
            // Already-saved valid items are never discarded because a later
            // malformed batch failed.
            if (generated > 0) break;
            await fail(
              'invalidResponse',
              issues.take(3).join(' '),
            );
            return current;
          }
          continue;
        }

        final List<AiGeneratedQuestion> accepted =
            _deduplicator.filter(candidates, existing: existing);
        final int duplicates = candidates.length - accepted.length;
        rejected += duplicates;
        addRejection('duplicate', duplicates);
        if (accepted.isEmpty) {
          current = current.copyWith(rejectedDuplicates: rejected);
          if (attempts >= maxBatches) {
            if (generated > 0) break;
            await fail(
              'duplicatesOnly',
              'No new, non-duplicate items could be generated.',
            );
            return current;
          }
          continue;
        }

        if (_consumeStop(current.id)) return await pause();
        await stage(AiGenerationStage.savingBank);
        final int toSave = min(accepted.length, remaining);
        final List<AiGeneratedQuestion> saving =
            accepted.take(toSave).toList(growable: false);
        int inserted = saving.length;
        int dbDuplicates = 0;
        if (current.isFlashcards) {
          final AiGenerationOperation operationOnSaved = current.copyWith(
            generatedCount: generated + saving.length,
            completedBatches: batches + (saving.isEmpty ? 0 : 1),
            rejectedDuplicates: rejected,
            updatedAt: _clock(),
          );
          await _saveFlashcardBatch(
            bankId: bankId,
            materialId: current.materialId,
            questions: saving,
            operationOnSaved: operationOnSaved,
          );
        } else {
          final ({int inserted, int duplicates}) persisted = await _saveBatch(
            operationId: current.id,
            batchNumber: batches + 1,
            bankId: bankId,
            materialId: current.materialId,
            questions: saving,
            operationBeforeInsert: current,
            generatedBefore: generated,
            rejectedBefore: rejected,
            batchesBefore: batches,
          );
          inserted = persisted.inserted;
          dbDuplicates = persisted.duplicates;
        }
        if (dbDuplicates > 0) {
          rejected += dbDuplicates;
          addRejection('duplicate', dbDuplicates);
        }
        existing.addAll(saving.map(DedupeRecord.fromGenerated));
        tested.addAll(
          saving.map(
            (AiGeneratedQuestion q) => _testedLabel(
              question: q.question,
              objective: q.learningObjective,
              answer: q.answerText,
            ),
          ),
        );
        generated += inserted;
        if (inserted > 0) batches++;
        markFirstQuestionIfNeeded(generated);
        applyMetrics();
        current = current.copyWith(
          generatedCount: generated,
          completedBatches: batches,
          rejectedDuplicates: rejected,
        );
        await _operations.persistPageProgress(current);
        onUpdate?.call(current);
      }

      applyMetrics();
      current = current.copyWith(
        status: AiGenerationStatus.completed,
        stage: AiGenerationStage.completed,
        generatedCount: generated,
        completedBatches: batches,
        rejectedDuplicates: rejected,
        updatedAt: _clock(),
        finishedAt: _clock(),
        errorDetail: generated < current.requestedCount
            ? 'The source supported $generated of ${current.requestedCount} '
                'requested items.'
            : '',
      );
      await _operations.update(current);
      onUpdate?.call(current);
      return current;
    } on AiGenerationException catch (error) {
      await fail(_quotaAwareCode(error), error.detail);
      return current;
    } catch (error) {
      await fail('unexpected', '$error');
      return current;
    }
  }

  Future<AiGenerationOperation> resume({
    required String operationId,
    required AiConfig config,
    required String apiKey,
    void Function(AiGenerationOperation operation)? onUpdate,
  }) async {
    final AiGenerationOperation? operation =
        await _operations.byId(operationId);
    if (operation == null) {
      throw const AiGenerationException('operationMissing');
    }
    if (operation.status == AiGenerationStatus.completed) return operation;
    final AiGenerationOperation resumed = operation.copyWith(
      status: AiGenerationStatus.running,
      stage: AiGenerationStage.receivingContent,
      updatedAt: _clock(),
      startedAt: _clock(),
    );
    await _operations.update(resumed);
    onUpdate?.call(resumed);
    return run(
      operation: resumed,
      config: config,
      apiKey: apiKey,
      onUpdate: onUpdate,
    );
  }

  Future<List<FlashcardView>> _materialFlashcards(int materialId) async {
    final List<QuestionBank> banks =
        await _banks.getAll(materialId: materialId);
    final List<FlashcardView> cards = <FlashcardView>[];
    for (final QuestionBank bank in banks) {
      final int? id = bank.id;
      if (id == null) continue;
      cards.addAll(await _flashcards.allForBank(id));
    }
    return cards;
  }

  Future<void> _saveFlashcardBatch({
    required int bankId,
    required int materialId,
    required List<AiGeneratedQuestion> questions,
    AiGenerationOperation? operationOnSaved,
  }) async {
    final DateTime stamp = _clock();
    final List<Flashcard> cards = <Flashcard>[
      for (final AiGeneratedQuestion q in questions)
        Flashcard(
          bankId: bankId,
          front: q.question,
          back: q.correctAnswer,
          explanation: q.explanation,
        ),
    ];
    await _db.transaction((Transaction txn) async {
      await _flashcards.insertCards(cards, executor: txn, now: stamp);
      if (operationOnSaved != null) {
        await _operations.updateInTransaction(txn, operationOnSaved);
      }
      await _banks.touch(bankId, now: stamp, executor: txn);
      await _banks.touchMaterial(materialId, now: stamp, executor: txn);
    });
  }

  Future<List<Question>> _materialQuestions(int materialId) async {
    final List<QuestionBank> banks =
        await _banks.getAll(materialId: materialId);
    final List<Question> questions = <Question>[];
    for (final QuestionBank bank in banks) {
      final int? id = bank.id;
      if (id == null) continue;
      questions.addAll(await _questions.getByBank(id));
    }
    return questions;
  }

  /// Runs the independent Phase 5 verifier in batches of at most 20 questions.
  /// A verifier transport/parse failure is reported as `verifierFailure` for
  /// its questions (so the caller can regenerate once then drop), never as a
  /// silent acceptance.
  Future<_VerificationRunResult> _verifyCandidates({
    required List<AiGeneratedQuestion> candidates,
    required Map<String, KnowledgeItem> itemsById,
    required AiConfig config,
    required String apiKey,
  }) async {
    final Map<String, String?> decisions = <String, String?>{};
    int requestCount = 0;
    int inputTokens = 0;
    int outputTokens = 0;
    int thinkingTokens = 0;
    int cachedTokens = 0;
    final Map<String, AiGeneratedQuestion> candidatesById =
        <String, AiGeneratedQuestion>{
      for (final AiGeneratedQuestion candidate in candidates)
        if (candidate.sourceItemId.isNotEmpty)
          candidate.sourceItemId: candidate,
    };
    final Map<String, String> independentAnswers = <String, String>{};
    for (int offset = 0; offset < candidates.length; offset += 20) {
      final int end =
          offset + 20 > candidates.length ? candidates.length : offset + 20;
      final List<AiGeneratedQuestion> chunk = candidates.sublist(offset, end);
      final List<VerificationQuestion> questions = <VerificationQuestion>[];
      final Map<String, AiGeneratedQuestion> byId =
          <String, AiGeneratedQuestion>{};
      for (final AiGeneratedQuestion candidate in chunk) {
        final String id = candidate.sourceItemId;
        final KnowledgeItem? item = itemsById[id];
        if (id.isEmpty || item == null) {
          decisions[id.isEmpty ? candidate.question : id] = 'verifierFailure';
          continue;
        }
        byId[id] = candidate;
        questions.add(
          VerificationQuestion(
            questionId: id,
            question: candidate.question,
            options: candidate.options,
            sourceItem: item,
          ),
        );
      }
      if (questions.isEmpty) continue;
      final Set<String> ids = questions.map((q) => q.questionId).toSet();
      try {
        final AiGenerationOutput output = await _ai.generateQuestionsDetailed(
          config: config,
          apiKey: apiKey,
          prompt: QuestionVerifier.buildPrompt(questions),
          responseJsonSchema: QuestionVerifier.responseSchema,
          thinkingLevel: 'low',
        );
        requestCount += output.requestCount;
        inputTokens += output.inputTokens;
        outputTokens += output.outputTokens;
        thinkingTokens += output.thinkingTokens;
        cachedTokens += output.cachedTokens;
        final VerificationParseResult parsed =
            QuestionVerifier.parse(output.text, expectedIds: ids);
        if (!parsed.isValid) {
          for (final String id in ids) {
            decisions[id] = 'verifierFailure';
          }
          continue;
        }
        for (final String id in ids) {
          final VerificationCheck? check = parsed.checks[id];
          final AiGeneratedQuestion? candidate = byId[id];
          if (check == null || candidate == null) {
            decisions[id] = 'verifierFailure';
          } else {
            independentAnswers[id] = check.answer;
            decisions[id] = QuestionVerifier.evaluate(
              candidate: candidate,
              check: check,
            );
          }
        }
      } on AiException catch (_) {
        requestCount++;
        for (final String id in ids) {
          decisions[id] = 'verifierFailure';
        }
      } catch (_) {
        requestCount++;
        for (final String id in ids) {
          decisions[id] = 'verifierFailure';
        }
      }
    }

    final List<String> openMismatchIds = <String>[];
    for (final MapEntry<String, String?> entry in decisions.entries) {
      if (entry.value != 'mismatch') continue;
      final AiGeneratedQuestion? candidate = candidatesById[entry.key];
      if (candidate != null &&
          candidate.questionType.acceptsFreeText &&
          itemsById[entry.key] != null &&
          (independentAnswers[entry.key] ?? '').isNotEmpty) {
        openMismatchIds.add(entry.key);
      }
    }
    for (int offset = 0; offset < openMismatchIds.length; offset += 20) {
      final int end = offset + 20 > openMismatchIds.length
          ? openMismatchIds.length
          : offset + 20;
      final List<String> chunkIds = openMismatchIds.sublist(offset, end);
      final List<OpenAnswerVerificationQuestion> questions =
          <OpenAnswerVerificationQuestion>[
        for (final String id in chunkIds)
          OpenAnswerVerificationQuestion(
            questionId: id,
            question: candidatesById[id]!.question,
            originalAnswer: candidatesById[id]!.answerText,
            independentAnswer: independentAnswers[id]!,
            sourceItem: itemsById[id]!,
          ),
      ];
      final Set<String> ids = chunkIds.toSet();
      try {
        final AiGenerationOutput output = await _ai.generateQuestionsDetailed(
          config: config,
          apiKey: apiKey,
          prompt: QuestionVerifier.buildOpenAnswerSecondCheckPrompt(questions),
          responseJsonSchema: QuestionVerifier.openSecondCheckResponseSchema,
          thinkingLevel: 'low',
        );
        requestCount += output.requestCount;
        inputTokens += output.inputTokens;
        outputTokens += output.outputTokens;
        thinkingTokens += output.thinkingTokens;
        cachedTokens += output.cachedTokens;
        final OpenAnswerSecondCheckParseResult parsed =
            QuestionVerifier.parseOpenAnswerSecondCheck(
          output.text,
          expectedIds: ids,
        );
        if (!parsed.isValid) {
          for (final String id in ids) {
            decisions[id] = 'verifierFailure';
          }
          continue;
        }
        for (final String id in ids) {
          final OpenAnswerSecondCheck? check = parsed.checks[id];
          decisions[id] = check == null
              ? 'verifierFailure'
              : QuestionVerifier.evaluateOpenAnswerSecondCheck(check);
        }
      } on AiException catch (_) {
        requestCount++;
        for (final String id in ids) {
          decisions[id] = 'verifierFailure';
        }
      } catch (_) {
        requestCount++;
        for (final String id in ids) {
          decisions[id] = 'verifierFailure';
        }
      }
    }

    return _VerificationRunResult(
      decisions: decisions,
      requestCount: requestCount,
      inputTokens: inputTokens,
      outputTokens: outputTokens,
      thinkingTokens: thinkingTokens,
      cachedTokens: cachedTokens,
    );
  }

  Future<void> _delay(Duration duration) {
    final Future<void> Function(Duration)? override = _delayOverride;
    return override == null
        ? Future<void>.delayed(duration)
        : override(duration);
  }

  /// Saves one locally-validated streamed question immediately and updates
  /// its operation row in the same SQLite transaction. A DB dedupe conflict is
  /// returned as an ignored duplicate so the caller never counts it as saved.
  Future<QuestionInsertResult> _saveSingleGeneratedQuestion({
    required String operationId,
    required int bankId,
    required int materialId,
    required AiGeneratedQuestion question,
    required String externalId,
    required AiGenerationOperation operationOnInserted,
  }) async {
    final DateTime stamp = _clock();
    final String answer = question.correctAnswer.trim();
    final String dedupe = _deduplicator.fingerprint(
      question: question.question,
      answer: answer,
    );
    final Question row = Question(
      bankId: bankId,
      externalId: externalId,
      text: question.question,
      options: <QuestionOption>[
        for (int i = 0; i < question.options.length; i++)
          QuestionOption(position: i, text: question.options[i]),
      ],
      correctAnswerIndex: question.correctAnswerIndex,
      explanation: question.explanation,
      answerText: answer,
      acceptedAnswers: question.acceptedAnswers,
      learningObjective: question.learningObjective,
      sourceLanguage: question.sourceLanguage,
      targetLanguage: question.targetLanguage,
      difficulty: question.difficulty,
      type: question.questionType.storedType,
      dedupeKey: dedupe,
    );
    late QuestionInsertResult result;
    await _db.transaction((Transaction txn) async {
      result = await _questions.insertForGeneration(
        row,
        executor: txn,
        now: stamp,
      );
      if (result.inserted) {
        await _operations.updateInTransaction(txn, operationOnInserted);
      }
      await _banks.touch(bankId, now: stamp, executor: txn);
      await _banks.touchMaterial(materialId, now: stamp, executor: txn);
    });
    return result;
  }

  Future<({int inserted, int duplicates})> _saveBatch({
    required String operationId,
    required int batchNumber,
    required int bankId,
    required int materialId,
    required List<AiGeneratedQuestion> questions,
    required AiGenerationOperation operationBeforeInsert,
    required int generatedBefore,
    required int rejectedBefore,
    required int batchesBefore,
    int pageNumber = 0,
  }) async {
    final DateTime stamp = _clock();
    int inserted = 0;
    int duplicates = 0;
    await _db.transaction((Transaction txn) async {
      int index = 0;
      for (final AiGeneratedQuestion question in questions) {
        index++;
        final String answer = question.correctAnswer.trim();
        final String dedupe = _deduplicator.fingerprint(
          question: question.question,
          answer: answer,
        );
        final Question row = Question(
          bankId: bankId,
          externalId: pageNumber > 0
              ? '$operationId-p$pageNumber-b$batchNumber-$index'
              : '$operationId-b$batchNumber-$index',
          text: question.question,
          options: <QuestionOption>[
            for (int i = 0; i < question.options.length; i++)
              QuestionOption(position: i, text: question.options[i]),
          ],
          correctAnswerIndex: question.correctAnswerIndex,
          explanation: question.explanation,
          answerText: answer,
          acceptedAnswers: question.acceptedAnswers,
          learningObjective: question.learningObjective,
          sourceLanguage: question.sourceLanguage,
          targetLanguage: question.targetLanguage,
          difficulty: question.difficulty,
          type: question.questionType.storedType,
          dedupeKey: dedupe,
        );
        final QuestionInsertResult result =
            await _questions.insertForGeneration(
          row,
          executor: txn,
          now: stamp,
        );
        if (result.inserted) {
          inserted++;
        } else {
          duplicates++;
        }
      }
      final AiGenerationOperation operationAfterInsert =
          operationBeforeInsert.copyWith(
        generatedCount: generatedBefore + inserted,
        completedBatches: batchesBefore + (inserted > 0 ? 1 : 0),
        rejectedDuplicates: rejectedBefore + duplicates,
        updatedAt: _clock(),
      );
      await _operations.updateInTransaction(txn, operationAfterInsert);
      await _banks.touch(bankId, now: stamp, executor: txn);
      await _banks.touchMaterial(materialId, now: stamp, executor: txn);
    });
    return (inserted: inserted, duplicates: duplicates);
  }

  String _testedLabel({
    required String question,
    required String objective,
    required String answer,
  }) {
    final String objectiveText = objective.trim();
    if (objectiveText.isNotEmpty) return objectiveText;
    final String answerText = answer.trim();
    if (answerText.isNotEmpty) return '$question => $answerText';
    return question;
  }

  String _quotaAwareCode(Object error) {
    if (error is AiException) {
      if (error.code == 'quota') {
        if (error.dailyQuota) return 'dailyQuota';
        if (error.perMinuteQuota) return 'perMinuteQuota';
      }
      return error.code;
    }
    if (error is KnowledgeMapException) return error.code;
    if (error is AiGenerationException) return error.code;
    return 'unexpected';
  }

  bool _isSingleSentenceExplanation(String explanation) {
    final String text = explanation.trim();
    if (text.isEmpty) return true;
    final Iterable<RegExpMatch> terminators = RegExp(
      r'[.!?؟۔!](?=\s|$)',
    ).allMatches(text);
    return terminators.length <= 1;
  }

  void _validate(AiGenerationRequest request) {
    if (request.questionCount < AppConstants.aiMinQuestionCount ||
        request.questionCount > AppConstants.aiMaxQuestionCount) {
      throw const AiGenerationException('invalidCount');
    }
    if (request.materialId == null && request.materialTitle.trim().isEmpty) {
      throw const AiGenerationException('materialTitleRequired');
    }
    if (request.lectureTitle.trim().isEmpty) {
      throw const AiGenerationException('lectureTitleRequired');
    }
    if (request.isPdf) {
      final int size = request.pdfBytes?.length ?? 0;
      if (size <= 0) {
        throw const AiGenerationException('missingSource');
      }
      if (size > AppConstants.aiMaxPdfBytes) {
        throw const AiGenerationException('sourceTooLarge');
      }
    } else if (request.sourceText.trim().isEmpty) {
      throw const AiGenerationException('missingSource');
    }
    if (!OutputLanguage.isSupported(request.outputLanguage)) {
      throw const AiGenerationException('invalidLanguage');
    }
    if (request.pipelineMode != 'batch' &&
        request.pipelineMode != 'accurate' &&
        request.pipelineMode != 'fast') {
      throw const AiGenerationException('invalidPipelineMode');
    }
  }
}

class _VerificationRunResult {
  const _VerificationRunResult({
    required this.decisions,
    this.requestCount = 0,
    this.inputTokens = 0,
    this.outputTokens = 0,
    this.thinkingTokens = 0,
    this.cachedTokens = 0,
  });

  final Map<String, String?> decisions;
  final int requestCount;
  final int inputTokens;
  final int outputTokens;
  final int thinkingTokens;
  final int cachedTokens;
}

/// Small adaptive concurrency gate: starts at up to 3 parallel requests and can
/// drop to 1 when the provider returns HTTP 429 + Retry-After.
class _AdaptiveGate {
  _AdaptiveGate({required int maxParallel})
      : _maxParallel = maxParallel < 1 ? 1 : maxParallel;

  int _maxParallel;
  int _active = 0;
  final List<Completer<void>> _waiters = <Completer<void>>[];

  int get maxParallel => _maxParallel;
  int get active => _active;

  Future<void> acquire() async {
    while (_active >= _maxParallel) {
      final Completer<void> waiter = Completer<void>();
      _waiters.add(waiter);
      await waiter.future;
    }
    _active++;
  }

  void release() {
    if (_active > 0) _active--;
    _wake();
  }

  void setMaxParallel(int value) {
    _maxParallel = value < 1 ? 1 : value;
    _wake();
  }

  void _wake() {
    if (_waiters.isEmpty) return;
    final List<Completer<void>> wake = List<Completer<void>>.of(_waiters);
    _waiters.clear();
    for (final Completer<void> waiter in wake) {
      if (!waiter.isCompleted) waiter.complete();
    }
  }
}

class _FastSectionState {
  _FastSectionState({required this.index, required this.text});

  final int index;
  final String text;
  bool exhausted = false;
  bool active = false;
  int attempts = 0;
  int noProgressAttempts = 0;
}

class _FastRequestState {
  _FastRequestState(this.localReserved);

  int localReserved;
  int accepted = 0;
  int rowsSeen = 0;
  bool exhausted = false;
}

class _FastActiveRun {
  _FastActiveRun(this.section);

  final _FastSectionState section;
  late Future<void> future;
  bool done = false;
}

class _AsyncMutex {
  Future<void> _tail = Future<void>.value();

  Future<T> run<T>(Future<T> Function() action) {
    final Completer<T> completer = Completer<T>();
    _tail = _tail.then((_) async {
      try {
        completer.complete(await action());
      } catch (error, stack) {
        completer.completeError(error, stack);
      }
    });
    return completer.future;
  }
}
