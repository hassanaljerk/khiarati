import 'dart:async';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_motion_art.dart';
import '../../core/widgets/app_page.dart';
import '../../core/widgets/app_section.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/progress_bar.dart';
import '../../domain/entities/ai_config.dart';
import '../../domain/entities/ai_generation_operation.dart';
import '../../domain/entities/ai_generation_progress.dart';
import '../../domain/entities/question.dart';
import '../../domain/entities/question_bank.dart';
import '../../domain/services/review_sample_exporter.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';
import '../question_banks/bank_routing.dart';

/// Full-screen, honest AI generation progress with graceful stop and resume.
///
/// Every stage, count and batch shown here comes from a persisted operation
/// event emitted after real work (source preparation, Gemini call, validation,
/// incremental save). A one-second timer only refreshes the elapsed time; it
/// never advances a stage or invents progress.
class GenerationProgressScreen extends ConsumerStatefulWidget {
  const GenerationProgressScreen({
    super.key,
    required this.operationId,
    this.autoStart = true,
    this.returnToRoot = false,
  });

  final String operationId;
  final bool autoStart;

  /// When true (the v2 subject flow), the completion button returns to the app
  /// shell; when false the screen keeps the historical route behaviour.
  final bool returnToRoot;

  @override
  ConsumerState<GenerationProgressScreen> createState() =>
      _GenerationProgressScreenState();
}

class _GenerationProgressScreenState
    extends ConsumerState<GenerationProgressScreen> {
  AiGenerationOperation? _operation;
  bool _loading = true;
  bool _running = false;
  bool _stopping = false;
  bool _cancelling = false;
  String? _fatalError;
  Timer? _ticker;
  final List<String> _log = <String>[];
  int _lastGenerated = 0;
  String? _lastStage;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
    _load();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final AiGenerationOperation? operation = await ref
        .read(aiGenerationOperationRepositoryProvider)
        .byId(widget.operationId);
    if (!mounted) return;
    setState(() {
      _operation = operation;
      _loading = false;
      _lastGenerated = operation?.generatedCount ?? 0;
      _lastStage = operation?.stage.name;
      if (operation != null && operation.generatedCount > 0) {
        _log.add(
          AppLocalizations.of(context).aiResumeProgress(
            operation.generatedCount,
            operation.requestedCount,
          ),
        );
      }
    });
    if (operation == null) return;
    if (widget.autoStart && operation.status == AiGenerationStatus.running) {
      await _run(operation: operation, resume: true);
    }
  }

  Future<void> _run({
    required AiGenerationOperation operation,
    required bool resume,
  }) async {
    if (_running) return;
    setState(() {
      _running = true;
      _stopping = false;
      _fatalError = null;
    });
    try {
      final AiConfig config = await ref.read(aiConfigProvider.future);
      final String? key = await ref
          .read(aiSettingsRepositoryProvider)
          .readApiKey(config.provider);
      if (key == null || key.trim().isEmpty) {
        if (!mounted) return;
        setState(() {
          _running = false;
          _stopping = false;
          _fatalError = 'missingKey';
        });
        return;
      }
      final AiGenerationOperation result = resume
          ? await ref.read(aiGenerationServiceProvider).resume(
                operationId: operation.id,
                config: config,
                apiKey: key,
                onUpdate: _onUpdate,
              )
          : await ref.read(aiGenerationServiceProvider).run(
                operation: operation,
                config: config,
                apiKey: key,
                onUpdate: _onUpdate,
              );
      if (!mounted) return;
      final AppLocalizations l10n = AppLocalizations.of(context);
      setState(() {
        _operation = result;
        _running = false;
        _stopping = false;
        if (result.status == AiGenerationStatus.paused) {
          _log.add(l10n.aiGenerationStoppedTitle);
        } else if (result.status == AiGenerationStatus.completed) {
          _log.add(l10n.aiGenerationCompletedTitle);
        }
      });
      _invalidateAfterCompletion(result);
      if (result.status == AiGenerationStatus.completed) {
        await _replaceWithBankDestination(result);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _running = false;
        _stopping = false;
        _fatalError = '$error';
      });
    }
  }

  void _onUpdate(AiGenerationOperation operation) {
    if (!mounted) return;
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (operation.generatedCount > _lastGenerated) {
      final int added = operation.generatedCount - _lastGenerated;
      _log.add(
        l10n.v2GenerationBatchLog(
          added,
          operation.generatedCount,
          operation.requestedCount,
        ),
      );
    }
    _lastGenerated = operation.generatedCount;
    if (operation.stage.name != _lastStage) {
      _lastStage = operation.stage.name;
      final String label = _stageLabel(l10n, operation.stage);
      if (label.isNotEmpty) _log.add(label);
    }
    setState(() => _operation = operation);
  }

  void _stop() {
    final AiGenerationOperation? operation = _operation;
    if (operation == null || _stopping) return;
    ref.read(aiGenerationServiceProvider).requestStop(operation.id);
    setState(() => _stopping = true);
  }

  Future<void> _cancel(AiGenerationOperation operation) async {
    if (_cancelling || _running) return;
    setState(() => _cancelling = true);
    try {
      final AiGenerationOperation result =
          await ref.read(aiGenerationServiceProvider).cancel(operation);
      if (!mounted) return;
      final AppLocalizations l10n = AppLocalizations.of(context);
      setState(() {
        _operation = result;
        _cancelling = false;
        _log.add(l10n.aiGenerationCancelledTitle);
      });
      _invalidateAfterCompletion(result);
    } catch (_) {
      if (!mounted) return;
      setState(() => _cancelling = false);
    }
  }

  Future<QuestionBank?> _bankFor(AiGenerationOperation operation) async {
    final int? bankId = operation.bankId;
    if (bankId == null) return null;
    return ref.read(bankRepositoryProvider).getById(bankId);
  }

  Future<void> _replaceWithBankDestination(
    AiGenerationOperation operation,
  ) async {
    if (!mounted) return;
    final QuestionBank? bank = await _bankFor(operation);
    if (!mounted) return;
    final Widget destination = bankDestinationForDetails(
      bankId: operation.bankId!,
      title: bank?.title ?? operation.bankTitle,
      resourceKind: bank?.resourceKind ??
          (operation.isFlashcards ? 'flashcards' : 'questions'),
      questionType: bank?.questionType ?? operation.questionType,
    );
    await Navigator.of(context).pushReplacement(
      AppPageRoute<void>(builder: (_) => destination),
    );
  }

  Future<void> _openBank(AiGenerationOperation operation) async {
    await _replaceWithBankDestination(operation);
  }

  Future<void> _exportQuestions(AiGenerationOperation operation) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final int? bankId = operation.bankId;
    if (bankId == null) return;
    try {
      final String json = await ref
          .read(bankTransferServiceProvider)
          .exportReusableJson(bankId);
      bool saved = false;
      try {
        final FileSaveLocation? location = await getSaveLocation(
          suggestedName: 'khiarati-questions.json',
        );
        if (location == null || location.path.isEmpty) {
          if (!mounted) return;
          showAppSnack(context, l10n.questionsExportCancelled);
          return;
        }
        await File(location.path).writeAsString(json);
        saved = true;
      } catch (_) {
        saved = false;
      }
      if (!saved) {
        await Clipboard.setData(ClipboardData(text: json));
      }
      if (!mounted) return;
      showAppSnack(
        context,
        saved ? l10n.questionsExportSaved : l10n.questionsExportCopied,
      );
    } catch (_) {
      if (!mounted) return;
      showAppSnack(context, l10n.questionsExportFailed);
    }
  }

  void _invalidateAfterCompletion(AiGenerationOperation operation) {
    ref.invalidate(materialsProvider);
    ref.invalidate(banksControllerProvider);
    ref.invalidate(incompleteAiOperationsProvider);
    ref.invalidate(materialBanksProvider(operation.materialId));
    final int? bankId = operation.bankId;
    if (bankId != null) {
      ref.invalidate(bankByIdProvider(bankId));
      ref.invalidate(studyPlanProvider(bankId));
      ref.invalidate(curriculumProvider(bankId));
    }
    if (operation.status != AiGenerationStatus.completed) return;
    ref.invalidate(statisticsProvider);
    ref.invalidate(statisticsForBankProvider);
    ref.invalidate(dailyReviewProvider);
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    if (_loading) {
      return Scaffold(
        backgroundColor: palette.ground,
        body: const SafeArea(child: AppSkeletonList(rows: 3)),
      );
    }
    final AiGenerationOperation? operation = _operation;
    if (operation == null) {
      return AppPage(
        children: <Widget>[
          AppHeader(
            title: l10n.aiGenerationProgressTitle,
            actions: <Widget>[
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: Icon(LucideIcons.x, color: palette.text),
              ),
            ],
          ),
          EmptyState(
            icon: LucideIcons.circleAlert,
            title: l10n.aiGenerationMissingTitle,
            body: l10n.aiGenerationMissingBody,
            action: AppButton(
              l10n.commonBack,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
        ],
      );
    }

    final DateTime now = DateTime.now();
    final DateTime started = operation.startedAt ?? operation.createdAt;
    final DateTime end = operation.finishedAt ?? now;
    final Duration elapsed =
        end.isBefore(started) ? Duration.zero : end.difference(started);
    final bool failed = operation.status == AiGenerationStatus.failed;
    final bool paused = operation.status == AiGenerationStatus.paused;
    final bool completed = operation.status == AiGenerationStatus.completed;
    final bool cancelled = operation.status == AiGenerationStatus.cancelled;
    final int activeIndex = completed
        ? AiGenerationStage.pipeline.length
        : operation.stage.indexInPipeline;
    final double progress = completed
        ? 1.0
        : (operation.requestedCount <= 0
            ? 0.0
            : (operation.generatedCount / operation.requestedCount)
                .clamp(0.0, 1.0)
                .toDouble());
    final String headerTitle = widget.returnToRoot
        ? (completed ? l10n.v2GenerationCompleteTitle : l10n.v2GenerationTitle)
        : l10n.aiGenerationProgressTitle;

    Widget? bottom;
    if (_running) {
      bottom = SizedBox(
        width: double.infinity,
        child: AppButton(
          _stopping ? l10n.aiGenerationStopping : l10n.v2Stop,
          key: const ValueKey<String>('generation-stop'),
          color: palette.soft,
          foregroundColor: palette.danger,
          onPressed: _stopping ? null : _stop,
        ),
      );
    } else if (operation.status == AiGenerationStatus.running) {
      bottom = SizedBox(
        width: double.infinity,
        child: AppButton(
          l10n.v2Resume,
          key: const ValueKey<String>('generation-resume'),
          onPressed: () => _retry(operation),
        ),
      );
    } else if (failed || _fatalError != null) {
      bottom = SizedBox(
        width: double.infinity,
        child: AppButton(
          l10n.aiGenerationRetry,
          onPressed: () => _retry(operation),
        ),
      );
    } else if (paused) {
      bottom = Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SizedBox(
            width: double.infinity,
            child: AppButton(
              l10n.aiGenerationContinue,
              key: const ValueKey<String>('generation-resume'),
              onPressed: () => _retry(operation),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: AppButton(
              _cancelling
                  ? l10n.aiGenerationCancelling
                  : l10n.aiGenerationCancel,
              key: const ValueKey<String>('generation-cancel'),
              color: palette.soft,
              foregroundColor: palette.danger,
              onPressed: _cancelling ? null : () => _cancel(operation),
            ),
          ),
        ],
      );
    } else if ((completed || cancelled) && operation.bankId != null) {
      bottom = Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (completed && widget.returnToRoot) ...<Widget>[
            SizedBox(
              width: double.infinity,
              child: AppButton(
                l10n.v2Done,
                key: const ValueKey<String>('generation-done'),
                onPressed: () => Navigator.of(context)
                    .popUntil((Route<dynamic> r) => r.isFirst),
              ),
            ),
            const SizedBox(height: 8),
          ],
          SizedBox(
            width: double.infinity,
            child: AppButton(
              l10n.aiGenerationOpenBank,
              key: const ValueKey<String>('generation-open-bank'),
              color: (completed && widget.returnToRoot) || cancelled
                  ? palette.soft
                  : null,
              foregroundColor: (completed && widget.returnToRoot) || cancelled
                  ? palette.primary
                  : null,
              onPressed: () => _openBank(operation),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: AppButton(
              l10n.questionsExport,
              key: const ValueKey<String>('generation-export-questions'),
              color: palette.soft,
              foregroundColor: palette.primary,
              onPressed: () => _exportQuestions(operation),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: AppButton(
              l10n.aiExportReviewSample,
              key: const ValueKey<String>('generation-export-sample'),
              color: palette.soft,
              foregroundColor: palette.primary,
              onPressed: () => _exportReviewSample(operation),
            ),
          ),
        ],
      );
    }

    return AppPage(
      bottom: bottom,
      children: <Widget>[
        AppHeader(
          title: headerTitle,
          actions: <Widget>[
            IconButton(
              onPressed: _running ? null : () => Navigator.of(context).pop(),
              icon: Icon(LucideIcons.x, color: palette.text),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (completed)
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: Center(
              child: AppMotionArt(kind: AppMotionKind.rocket, size: 92),
            ),
          ),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                operation.materialTitle,
                style: TextStyle(
                  color: palette.text,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  height: 1.5,
                ),
              ),
              if (operation.bankTitle.isNotEmpty &&
                  operation.bankTitle != operation.materialTitle)
                Text(
                  operation.bankTitle,
                  style: TextStyle(fontSize: 13, color: palette.sub),
                ),
              const SizedBox(height: 4),
              Text(
                '${operation.isFlashcards ? l10n.aiTypeFlashcards : operation.questionType.englishLabel} · '
                '${operation.difficulty.name} · '
                '${operation.outputLanguage == 'source' ? l10n.setupOutputSameSource : operation.outputLanguage}',
                style: TextStyle(fontSize: 13, color: palette.sub),
              ),
              Text(
                l10n.aiGenerationPipelineMode(
                  _pipelineModeLabel(l10n, operation.pipelineMode),
                ),
                style: TextStyle(fontSize: 13, color: palette.sub),
              ),
              const SizedBox(height: 14),
              AppProgressBar(
                  value: progress, height: 10, color: palette.primary),
              const SizedBox(height: 8),
              Text(
                l10n.v2GenerationProgressOf(
                  operation.generatedCount,
                  operation.requestedCount,
                ),
                style: TextStyle(fontSize: 13, color: palette.sub),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 18,
                runSpacing: 12,
                children: <Widget>[
                  _Metric(
                    label: l10n.aiGenerationElapsed,
                    value: _formatDuration(elapsed),
                  ),
                  _Metric(
                    label: l10n.aiGenerationRequested,
                    value: '${operation.requestedCount}',
                  ),
                  _Metric(
                    label: l10n.aiGenerationGenerated,
                    value: '${operation.generatedCount}',
                  ),
                  _Metric(
                    label: l10n.aiGenerationBatches,
                    value: '${operation.completedBatches}',
                  ),
                  if (operation.totalPages > 0) ...<Widget>[
                    _Metric(
                      label: l10n.aiGenerationPages,
                      value: '${operation.currentPage}/${operation.totalPages}',
                    ),
                    _Metric(
                      label: l10n.aiGenerationPagesCompleted,
                      value: '${operation.completedPages}',
                    ),
                    _Metric(
                      label: l10n.aiGenerationPagesSkipped,
                      value: '${operation.skippedPages}',
                    ),
                    _Metric(
                      label: l10n.aiGenerationPagesFailed,
                      value: '${operation.failedPages}',
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 8),
              Text(
                l10n.aiGenerationModel(operation.model),
                style: TextStyle(fontSize: 12, color: palette.sub),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                l10n.aiGenerationMetricsTitle,
                style: TextStyle(
                  color: palette.text,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 18,
                runSpacing: 12,
                children: <Widget>[
                  _Metric(
                    label: l10n.aiGenerationTimeToFirstQuestion,
                    value: _formatDuration(
                      Duration(
                        milliseconds: operation.timeToFirstQuestionMs,
                      ),
                    ),
                  ),
                  _Metric(
                    label: l10n.aiGenerationTotalTime,
                    value: _formatDuration(
                      Duration(milliseconds: operation.totalTimeMs),
                    ),
                  ),
                  _Metric(
                    label: l10n.aiGenerationRequests,
                    value: '${operation.requestCount}',
                  ),
                  _Metric(
                    label: l10n.aiGenerationRejectedCount,
                    value: '${_totalRejected(operation)}',
                  ),
                  _Metric(
                    label: l10n.aiGenerationInputTokens,
                    value: '${operation.inputTokens}',
                  ),
                  _Metric(
                    label: l10n.aiGenerationOutputTokens,
                    value: '${operation.outputTokens}',
                  ),
                  _Metric(
                    label: l10n.aiGenerationThinkingTokens,
                    value: '${operation.thinkingTokens}',
                  ),
                  _Metric(
                    label: l10n.aiGenerationCachedTokens,
                    value: '${operation.cachedTokens}',
                  ),
                ],
              ),
              if (operation.draftCount > 0) ...<Widget>[
                const SizedBox(height: 10),
                Text(
                  l10n.aiGenerationDraftsChecking(operation.draftCount),
                  key: const ValueKey<String>('generation-drafts-checking'),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: palette.primary,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Text(
                '${l10n.aiGenerationRejectedReasons}: '
                '${operation.rejectedReasons.isEmpty ? l10n.aiGenerationNone : operation.rejectedReasons.entries.map((MapEntry<String, int> entry) => '${_rejectedReasonLabel(l10n, entry.key)}: ${entry.value}').join(', ')}',
                style: TextStyle(fontSize: 12, color: palette.sub),
              ),
            ],
          ),
        ),
        if (_log.isNotEmpty) ...<Widget>[
          const SizedBox(height: 12),
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: <Widget>[
                for (final String line in _log.reversed.take(8))
                  ListTile(
                    dense: true,
                    leading: Icon(
                      LucideIcons.check,
                      size: 18,
                      color: palette.primary,
                    ),
                    title: Text(
                      line,
                      style: TextStyle(fontSize: 13, color: palette.text),
                    ),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 18),
        for (int i = 0; i < AiGenerationStage.pipeline.length; i++)
          Reveal(
            order: i,
            child: _StageTile(
              label: _stageLabel(l10n, AiGenerationStage.pipeline[i]),
              state: _stageState(
                index: i,
                activeIndex: activeIndex,
                failed: failed,
                completed: completed,
                paused: paused || cancelled,
              ),
              isLast: i == AiGenerationStage.pipeline.length - 1,
            ),
          ),
        if (_fatalError != null) ...<Widget>[
          const SizedBox(height: 14),
          _MessageCard(
            icon: LucideIcons.circleAlert,
            color: palette.danger,
            title: l10n.aiGenerationFailed,
            body: _fatalError == 'missingKey'
                ? l10n.aiGenerationMissingKey
                : _fatalError!,
          ),
        ] else if (failed) ...<Widget>[
          const SizedBox(height: 14),
          _MessageCard(
            icon: LucideIcons.circleAlert,
            color: palette.danger,
            title: l10n.aiGenerationFailed,
            body: _errorText(l10n, operation),
          ),
        ] else if (paused) ...<Widget>[
          const SizedBox(height: 14),
          _MessageCard(
            icon: LucideIcons.circle,
            color: palette.primary,
            title: l10n.aiGenerationStoppedTitle,
            body: l10n.aiGenerationStoppedBody,
          ),
        ] else if (cancelled) ...<Widget>[
          const SizedBox(height: 14),
          _MessageCard(
            icon: LucideIcons.x,
            color: palette.sub,
            title: l10n.aiGenerationCancelledTitle,
            body: l10n.aiGenerationCancelledBody,
          ),
        ] else if (completed) ...<Widget>[
          const SizedBox(height: 14),
          _MessageCard(
            icon: LucideIcons.circleCheck,
            color: palette.success,
            title: l10n.aiGenerationCompletedTitle,
            body: operation.generatedCount < operation.requestedCount
                ? l10n.aiGenerationPartialBody(
                    operation.generatedCount,
                    operation.requestedCount,
                  )
                : l10n.aiGenerationCompletedBody(
                    operation.bankTitle,
                    operation.generatedCount,
                  ),
          ),
        ],
        if (operation.rejectedDuplicates > 0) ...<Widget>[
          const SizedBox(height: 10),
          Text(
            l10n.aiGenerationDuplicatesRejected(
              operation.rejectedDuplicates,
            ),
            style: TextStyle(fontSize: 12, color: palette.sub),
          ),
        ],
        if (_running) ...<Widget>[
          const SizedBox(height: 16),
          Text(
            l10n.aiGenerationDoNotClose,
            textAlign: TextAlign.center,
            style: TextStyle(color: palette.sub),
          ),
        ],
      ],
    );
  }

  int _totalRejected(AiGenerationOperation operation) {
    final int fromReasons = operation.rejectedReasons.values.fold<int>(
      0,
      (int sum, int value) => sum + value,
    );
    if (fromReasons > 0) return fromReasons;
    return operation.rejectedDuplicates;
  }

  String _pipelineModeLabel(AppLocalizations l10n, String mode) {
    switch (mode) {
      case 'accurate':
        return l10n.aiPipelineAccurate;
      case 'fast':
        return l10n.aiPipelineFast;
      case 'batch':
      default:
        return l10n.aiPipelineBatch;
    }
  }

  Future<void> _exportReviewSample(AiGenerationOperation operation) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final int? bankId = operation.bankId;
    if (bankId == null) return;
    try {
      final List<Question> rows =
          await ref.read(questionRepositoryProvider).getByBank(bankId);
      final String json = ReviewSampleExporter.buildJson(
        questions: rows,
        bankTitle: operation.bankTitle.isNotEmpty
            ? operation.bankTitle
            : operation.materialTitle,
      );
      await Clipboard.setData(ClipboardData(text: json));
      bool saved = false;
      try {
        final FileSaveLocation? location = await getSaveLocation(
          suggestedName: 'khiarati-review-sample.json',
        );
        if (location != null && location.path.isNotEmpty) {
          await File(location.path).writeAsString(json);
          saved = true;
        }
      } catch (_) {
        // Clipboard copy remains available when no file picker exists.
      }
      if (!mounted) return;
      showAppSnack(
        context,
        saved
            ? l10n.aiExportReviewSampleSaved
            : l10n.aiExportReviewSampleCopied,
      );
    } catch (_) {
      if (!mounted) return;
      showAppSnack(context, l10n.aiExportReviewSampleFailed);
    }
  }

  Future<void> _retry(AiGenerationOperation operation) async {
    if (_running) return;
    if (_fatalError == 'missingKey') {
      setState(() {
        _fatalError = null;
        _operation = operation;
      });
    }
    await _run(operation: operation, resume: true);
  }

  _StageState _stageState({
    required int index,
    required int activeIndex,
    required bool failed,
    required bool completed,
    required bool paused,
  }) {
    if (completed) return _StageState.completed;
    if (index < activeIndex) return _StageState.completed;
    if (index == activeIndex) {
      if (failed) return _StageState.failed;
      if (paused) return _StageState.pending;
      return _StageState.active;
    }
    return _StageState.pending;
  }

  String _stageLabel(AppLocalizations l10n, AiGenerationStage stage) {
    switch (stage) {
      case AiGenerationStage.receivingContent:
        return l10n.aiStageReceiving;
      case AiGenerationStage.preparingText:
        return l10n.aiStagePreparing;
      case AiGenerationStage.analyzingContent:
        return l10n.aiStageAnalyzing;
      case AiGenerationStage.identifyingInformation:
        return l10n.aiStageIdentifying;
      case AiGenerationStage.generatingQuestions:
        return l10n.aiStageGenerating;
      case AiGenerationStage.validatingQuestions:
        return l10n.aiStageValidating;
      case AiGenerationStage.savingBank:
        return l10n.aiStageSaving;
      case AiGenerationStage.completed:
      case AiGenerationStage.failed:
        return '';
    }
  }

  String _errorText(AppLocalizations l10n, AiGenerationOperation operation) {
    final String code = operation.errorCode;
    final String base;
    switch (code) {
      case 'missingKey':
        base = l10n.aiGenerationMissingKey;
        break;
      case 'invalidKey':
        base = l10n.aiErrorInvalidKey;
        break;
      case 'permissionDenied':
        base = l10n.aiErrorPermissionDenied;
        break;
      case 'modelNotFound':
        base = l10n.aiErrorModelNotFound;
        break;
      case 'unsupportedModel':
        base = l10n.aiErrorUnsupportedModel;
        break;
      case 'quota':
        base = l10n.aiErrorQuota;
        break;
      case 'dailyQuota':
        base = l10n.aiErrorDailyQuota;
        break;
      case 'perMinuteQuota':
        base = l10n.aiErrorMinuteQuota;
        break;
      case 'network':
        base = l10n.aiErrorNetwork;
        break;
      case 'server':
        base = l10n.aiErrorServer;
        break;
      case 'blocked':
        base = l10n.aiErrorBlocked;
        break;
      case 'incomplete':
        base = l10n.aiErrorIncomplete;
        break;
      case 'empty':
        base = l10n.aiErrorEmpty;
        break;
      case 'malformed':
        base = l10n.aiErrorMalformed;
        break;
      case 'invalidResponse':
        base = l10n.aiGenerationInvalidResponse;
        break;
      case 'duplicatesOnly':
        base = l10n.aiGenerationDuplicatesOnly;
        break;
      case 'knowledgeMapIncomplete':
      case 'knowledgeMapFailed':
        base = l10n.aiErrorKnowledgeMap;
        break;
      case 'missingSource':
      case 'sourceFileMissing':
        base = l10n.aiGenerationMissingSource;
        break;
      case 'sourceTooLarge':
        base = l10n.aiGenerationSourceTooLarge;
        break;
      case 'interrupted':
        base = l10n.aiGenerationInterrupted;
        break;
      default:
        base = l10n.aiErrorRequest;
    }
    final String detail = operation.errorDetail.trim();
    return detail.isEmpty ? base : '$base\n$detail';
  }

  String _rejectedReasonLabel(AppLocalizations l10n, String reason) {
    switch (reason) {
      case 'duplicate':
        return l10n.aiGenerationReasonDuplicate;
      case 'invalid':
        return l10n.aiGenerationReasonInvalid;
      case 'insufficient':
        return l10n.aiGenerationReasonInsufficient;
      case 'mismatch':
        return l10n.aiGenerationReasonMismatch;
      case 'ambiguous':
        return l10n.aiGenerationReasonAmbiguous;
      case 'unsupported':
        return l10n.aiGenerationReasonUnsupported;
      case 'verifierFailure':
        return l10n.aiGenerationReasonVerifierFailure;
      default:
        return reason;
    }
  }

  String _formatDuration(Duration duration) {
    final int minutes = duration.inMinutes;
    final String seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }
}

enum _StageState { completed, active, pending, failed }

class _StageTile extends StatelessWidget {
  const _StageTile({
    required this.label,
    required this.state,
    required this.isLast,
  });

  final String label;
  final _StageState state;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final Color color;
    final Widget icon;
    switch (state) {
      case _StageState.completed:
        color = palette.success;
        icon = Icon(LucideIcons.check, size: 16, color: color);
        break;
      case _StageState.active:
        color = palette.primary;
        icon = SizedBox(
          width: 16,
          height: 16,
          child: CircularProgressIndicator(strokeWidth: 2, color: color),
        );
        break;
      case _StageState.failed:
        color = palette.danger;
        icon = Icon(LucideIcons.x, size: 16, color: color);
        break;
      case _StageState.pending:
        color = palette.sub;
        icon = Icon(LucideIcons.circle, size: 16, color: color);
        break;
    }
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: icon,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: state == _StageState.active
                      ? FontWeight.w700
                      : FontWeight.w500,
                  color:
                      state == _StageState.pending ? palette.sub : palette.text,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          value,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: palette.text,
          ),
        ),
        Text(
          label,
          style: TextStyle(fontSize: 12, color: palette.sub),
        ),
      ],
    );
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return AppCard(
      color: palette.tint(color),
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, color: color, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  body,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: palette.text,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
