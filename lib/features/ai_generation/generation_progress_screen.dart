import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/empty_state.dart';
import '../../domain/entities/ai_config.dart';
import '../../domain/entities/ai_generation_operation.dart';
import '../../domain/entities/ai_generation_progress.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';

/// Full-screen, honest AI generation progress.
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
  });

  final String operationId;
  final bool autoStart;

  @override
  ConsumerState<GenerationProgressScreen> createState() =>
      _GenerationProgressScreenState();
}

class _GenerationProgressScreenState
    extends ConsumerState<GenerationProgressScreen> {
  AiGenerationOperation? _operation;
  bool _loading = true;
  bool _running = false;
  String? _fatalError;
  Timer? _ticker;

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
      setState(() {
        _operation = result;
        _running = false;
      });
      _invalidateAfterCompletion(result);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _running = false;
        _fatalError = '$error';
      });
    }
  }

  void _onUpdate(AiGenerationOperation operation) {
    if (!mounted) return;
    setState(() => _operation = operation);
  }

  void _invalidateAfterCompletion(AiGenerationOperation operation) {
    if (operation.status != AiGenerationStatus.completed) return;
    ref.invalidate(materialsProvider);
    ref.invalidate(banksControllerProvider);
    ref.invalidate(statisticsProvider);
    ref.invalidate(statisticsForBankProvider);
    ref.invalidate(dailyReviewProvider);
    ref.invalidate(incompleteAiOperationsProvider);
    final int? bankId = operation.bankId;
    if (bankId != null) {
      ref.invalidate(studyPlanProvider(bankId));
      ref.invalidate(curriculumProvider(bankId));
      ref.invalidate(bankByIdProvider(bankId));
      ref.invalidate(materialBanksProvider(operation.materialId));
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    if (_loading) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.aiGenerationProgressTitle)),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final AiGenerationOperation? operation = _operation;
    if (operation == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.aiGenerationProgressTitle)),
        body: EmptyState(
          icon: LucideIcons.circleAlert,
          title: l10n.aiGenerationMissingTitle,
          body: l10n.aiGenerationMissingBody,
          action: OutlinedButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.commonBack),
          ),
        ),
      );
    }

    final DateTime now = DateTime.now();
    final DateTime started = operation.startedAt ?? operation.createdAt;
    final DateTime end = operation.finishedAt ?? now;
    final Duration elapsed =
        end.isBefore(started) ? Duration.zero : end.difference(started);
    final bool failed = operation.status == AiGenerationStatus.failed;
    final bool completed = operation.status == AiGenerationStatus.completed;
    final int activeIndex = completed
        ? AiGenerationStage.pipeline.length
        : operation.stage.indexInPipeline;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.aiGenerationProgressTitle),
        leading: IconButton(
          icon: const Icon(LucideIcons.x),
          onPressed: _running ? null : () => Navigator.of(context).pop(),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppTheme.pagePadding,
          12,
          AppTheme.pagePadding,
          32,
        ),
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  operation.materialTitle,
                  style: Theme.of(context)
                      .textTheme
                      .titleLarge
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  '${operation.isFlashcards ? l10n.aiTypeFlashcards : operation.questionType.englishLabel} · '
                  '${operation.difficulty.name} · '
                  '${operation.outputLanguage}',
                  style: TextStyle(
                    fontSize: 13,
                    color: scheme.onSurfaceVariant,
                  ),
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
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.aiGenerationModel(operation.model),
                  style: TextStyle(
                    fontSize: 12,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          for (int i = 0; i < AiGenerationStage.pipeline.length; i++)
            Reveal(
              order: i,
              child: _StageTile(
                label: _stageLabel(
                  l10n,
                  AiGenerationStage.pipeline[i],
                ),
                state: _stageState(
                  index: i,
                  activeIndex: activeIndex,
                  failed: failed,
                  completed: completed,
                ),
                isLast: i == AiGenerationStage.pipeline.length - 1,
              ),
            ),
          if (_fatalError != null) ...<Widget>[
            const SizedBox(height: 14),
            _MessageCard(
              icon: LucideIcons.circleAlert,
              color: scheme.error,
              title: l10n.aiGenerationFailed,
              body: _fatalError == 'missingKey'
                  ? l10n.aiGenerationMissingKey
                  : _fatalError!,
            ),
          ] else if (failed) ...<Widget>[
            const SizedBox(height: 14),
            _MessageCard(
              icon: LucideIcons.circleAlert,
              color: scheme.error,
              title: l10n.aiGenerationFailed,
              body: _errorText(l10n, operation),
            ),
          ] else if (completed) ...<Widget>[
            const SizedBox(height: 14),
            _MessageCard(
              icon: LucideIcons.circleCheck,
              color: AppTheme.success,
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
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
          ],
          const SizedBox(height: 18),
          if (failed || _fatalError != null)
            FilledButton.icon(
              onPressed: _running ? null : () => _retry(operation),
              icon: const Icon(LucideIcons.refreshCw, size: 18),
              label: Text(l10n.aiGenerationRetry),
            )
          else if (completed && operation.bankId != null)
            FilledButton.icon(
              onPressed: () => context.push<void>(
                operation.isFlashcards
                    ? '/flashcards-collection/${operation.bankId}'
                    : '/bank/${operation.bankId}',
                extra: operation.bankTitle,
              ),
              icon: const Icon(LucideIcons.library, size: 18),
              label: Text(l10n.aiGenerationOpenBank),
            )
          else if (_running)
            Center(
              child: Text(
                l10n.aiGenerationDoNotClose,
                textAlign: TextAlign.center,
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
            ),
        ],
      ),
    );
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
  }) {
    if (completed) return _StageState.completed;
    if (index < activeIndex) return _StageState.completed;
    if (index == activeIndex) {
      return failed ? _StageState.failed : _StageState.active;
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
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Color color;
    final Widget icon;
    switch (state) {
      case _StageState.completed:
        color = AppTheme.success;
        icon = Icon(LucideIcons.check, size: 16, color: color);
        break;
      case _StageState.active:
        color = scheme.primary;
        icon = SizedBox(
          width: 16,
          height: 16,
          child: CircularProgressIndicator(strokeWidth: 2, color: color),
        );
        break;
      case _StageState.failed:
        color = scheme.error;
        icon = Icon(LucideIcons.x, size: 16, color: color);
        break;
      case _StageState.pending:
        color = scheme.onSurfaceVariant;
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
                  color: state == _StageState.pending
                      ? scheme.onSurfaceVariant
                      : scheme.onSurface,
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
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          value,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: scheme.onSurface,
          ),
        ),
        Text(
          label,
          style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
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
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
      ),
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
                  style: const TextStyle(fontSize: 13, height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
