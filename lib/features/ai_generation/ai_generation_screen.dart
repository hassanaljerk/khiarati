import 'dart:io';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:path/path.dart' as p;

import '../../app/providers.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_page.dart';
import '../../core/widgets/app_section.dart';
import '../../core/widgets/bidi_text.dart';
import '../../data/repositories/bank_repository.dart';
import '../../data/services/ai_generation_service.dart';
import '../../data/services/source_text_extraction_service.dart';
import '../../domain/entities/ai_config.dart';
import '../../domain/entities/ai_generation_operation.dart';
import '../../domain/entities/ai_generation_request.dart';
import '../../domain/entities/ai_question_type.dart';
import '../../domain/entities/material.dart';
import '../../domain/entities/question_difficulty.dart';
import '../../domain/services/source_text_document.dart';
import '../../l10n/app_localizations.dart';
import '../quiz/study_mode_text.dart';
import '../subjects/subject_source_actions.dart';
import '../../ui/motion/motion.dart';

/// Dedicated AI question generation settings screen. It is independent of the
/// manual question-bank browsing flow and always generates into a bank under a
/// material (creating both automatically when needed).
class AiGenerationScreen extends ConsumerStatefulWidget {
  const AiGenerationScreen({
    super.key,
    this.initialMaterialId,
    this.initialType,
    this.initialSourceText = '',
    this.initialLectureTitle = '',
    this.initialPdfPath = '',
    this.initialFlashcards = false,
  });

  final int? initialMaterialId;
  final AiQuestionType? initialType;
  final String initialSourceText;
  final String initialLectureTitle;
  final String initialPdfPath;
  final bool initialFlashcards;

  @override
  ConsumerState<AiGenerationScreen> createState() => _AiGenerationScreenState();
}

class _AiGenerationScreenState extends ConsumerState<AiGenerationScreen> {
  static const List<int> _quickCounts = <int>[10, 20, 30, 50, 100];

  final TextEditingController _count = TextEditingController(text: '20');
  final TextEditingController _lectureTitle = TextEditingController();
  final TextEditingController _sourceText = TextEditingController();

  int? _materialId;
  AiQuestionType _type = AiQuestionType.multipleChoice;
  QuestionDifficulty _difficulty = QuestionDifficulty.medium;
  String _outputLanguage = 'source';
  String _pipelineMode = 'fast';
  String? _thinkingLevel;
  String _sourceLanguage = 'ar';
  String _targetLanguage = 'en';
  bool _pdfMode = false;
  bool _flashcards = false;
  Uint8List? _pdfBytes;
  Future<String>? _pdfFingerprintFuture;
  String? _pdfName;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _flashcards = widget.initialFlashcards;
    if (widget.initialType != null) _type = widget.initialType!;
    _sourceText.text = widget.initialSourceText;
    _lectureTitle.text = widget.initialLectureTitle;
    if (widget.initialPdfPath.trim().isNotEmpty) {
      _pdfMode = true;
      final File file = File(widget.initialPdfPath);
      if (file.existsSync()) {
        final Uint8List bytes = file.readAsBytesSync();
        if (bytes.isNotEmpty && bytes.length <= AppConstants.aiMaxPdfBytes) {
          _pdfBytes = bytes;
          _pdfFingerprintFuture =
              SourceTextExtractionService.fingerprintForAsync(bytes);
          _pdfName = file.uri.pathSegments.isEmpty
              ? 'study.pdf'
              : file.uri.pathSegments.last;
        }
      }
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_materialId == null && widget.initialMaterialId != null) {
      _materialId = widget.initialMaterialId;
    }
    if (_outputLanguage.isEmpty) {
      _outputLanguage = 'source';
    }
  }

  @override
  void dispose() {
    _count.dispose();
    _lectureTitle.dispose();
    _sourceText.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final AsyncValue<List<MaterialOverview>> materials =
        ref.watch(materialsProvider);
    final AsyncValue<List<AiGenerationOperation>> incomplete =
        ref.watch(incompleteAiOperationsProvider);

    final AppPalette palette = AppPalette.of(context);
    return AppPage(
      bottom: SizedBox(
        width: double.infinity,
        child: AppButton(
          _busy ? l10n.aiGenerating : l10n.aiStartGeneration,
          key: const ValueKey<String>('ai-start-generation'),
          onPressed: _busy ? null : _start,
        ),
      ),
      children: <Widget>[
        AppHeader(title: l10n.aiGenerationTitle),
        const SizedBox(height: 8),
        Text(
          l10n.aiGenerationIntro,
          style: TextStyle(color: palette.sub, height: 1.5),
        ),
        const SizedBox(height: 16),
        incomplete.when(
          data: (List<AiGenerationOperation> operations) => operations.isEmpty
              ? const SizedBox.shrink()
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      l10n.aiGenerationResumeTitle,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    for (final AiGenerationOperation operation in operations)
                      Reveal(
                        child: _ResumeCard(
                          operation: operation,
                          onResume: () => _openProgress(operation.id),
                        ),
                      ),
                    const SizedBox(height: 12),
                  ],
                ),
          loading: () => const SizedBox.shrink(),
          error: (Object error, StackTrace stack) => const SizedBox.shrink(),
        ),
        _Section(
          title: l10n.aiMaterial,
          child: materials.when(
            loading: () => const LinearProgressIndicator(minHeight: 2),
            error: (Object error, StackTrace stack) => _FieldError(
              text: l10n.errorUnexpected,
            ),
            data: (List<MaterialOverview> all) {
              if (all.isEmpty) {
                return _EmptyMaterialField(
                  hint: l10n.aiNewMaterialHint,
                  onPressed: _createMaterial,
                );
              }
              return Row(
                children: <Widget>[
                  Expanded(
                    child: _DropdownSurface(
                      child: DropdownButton<int>(
                        isExpanded: true,
                        value: _materialId ??
                            (all.length == 1 ? all.first.material.id : null),
                        hint: Text(l10n.aiSelectMaterial),
                        underline: const SizedBox.shrink(),
                        onChanged: _busy
                            ? null
                            : (int? value) =>
                                setState(() => _materialId = value),
                        items: <DropdownMenuItem<int>>[
                          for (final MaterialOverview item in all)
                            if (item.material.id != null)
                              DropdownMenuItem<int>(
                                value: item.material.id,
                                child: Text(
                                  item.material.title,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: l10n.aiNewMaterial,
                    onPressed: _busy ? null : _createMaterial,
                    icon: const Icon(LucideIcons.plus),
                  ),
                ],
              );
            },
          ),
        ),
        _Section(
          title: l10n.aiQuestionType,
          child: Column(
            children: <Widget>[
              for (final AiQuestionType type in AiQuestionType.values)
                _ChoiceRow(
                  label: _typeLabel(l10n, type),
                  selected: !_flashcards && _type == type,
                  onTap: _busy
                      ? null
                      : () => setState(() {
                            _flashcards = false;
                            _type = type;
                          }),
                ),
              _ChoiceRow(
                label: l10n.aiTypeFlashcards,
                selected: _flashcards,
                onTap: _busy ? null : () => setState(() => _flashcards = true),
              ),
            ],
          ),
        ),
        if (_type == AiQuestionType.translationWriting)
          _Section(
            title: l10n.aiTranslationDirection,
            child: Row(
              children: <Widget>[
                Expanded(
                  child: _LanguageChoice(
                    label: l10n.aiSourceLanguage,
                    value: _sourceLanguage,
                    onChanged: _busy
                        ? null
                        : (String? value) => setState(
                              () => _sourceLanguage = value ?? 'ar',
                            ),
                  ),
                ),
                const SizedBox(width: 10),
                const Icon(LucideIcons.arrowLeft, size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: _LanguageChoice(
                    label: l10n.aiTargetLanguage,
                    value: _targetLanguage,
                    onChanged: _busy
                        ? null
                        : (String? value) => setState(
                              () => _targetLanguage = value ?? 'en',
                            ),
                  ),
                ),
              ],
            ),
          ),
        _Section(
          title: l10n.aiQuestionCount,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              TextField(
                key: const ValueKey<String>('ai-question-count'),
                controller: _count,
                keyboardType: TextInputType.number,
                enabled: !_busy,
                decoration: InputDecoration(
                  hintText: '20',
                  filled: true,
                  fillColor: scheme.surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  for (final int value in _quickCounts)
                    _QuickPill(
                      label: '$value',
                      selected: _count.text.trim() == '$value',
                      onTap: _busy
                          ? null
                          : () => setState(() => _count.text = '$value'),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                l10n.aiCountHint(
                  AppConstants.aiMinQuestionCount,
                  AppConstants.aiMaxQuestionCount,
                ),
                style: TextStyle(
                  fontSize: 12,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        _Section(
          title: l10n.aiDifficulty,
          child: Row(
            children: <Widget>[
              for (final QuestionDifficulty difficulty
                  in const <QuestionDifficulty>[
                QuestionDifficulty.easy,
                QuestionDifficulty.medium,
                QuestionDifficulty.hard,
              ])
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: _ChoiceButton(
                      label: difficultyLabel(l10n, difficulty),
                      selected: _difficulty == difficulty,
                      onTap: _busy
                          ? null
                          : () => setState(() => _difficulty = difficulty),
                    ),
                  ),
                ),
            ],
          ),
        ),
        _Section(
          title: l10n.aiOutputLanguage,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: _ChoiceButton(
                      label: l10n.setupOutputSameSource,
                      selected: _outputLanguage == 'source',
                      onTap: _busy
                          ? null
                          : () => setState(() => _outputLanguage = 'source'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _ChoiceButton(
                      label: l10n.settingsLanguageArabic,
                      selected: _outputLanguage == 'ar',
                      onTap: _busy
                          ? null
                          : () => setState(() => _outputLanguage = 'ar'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _ChoiceButton(
                      label: l10n.settingsLanguageEnglish,
                      selected: _outputLanguage == 'en',
                      onTap: _busy
                          ? null
                          : () => setState(() => _outputLanguage = 'en'),
                    ),
                  ),
                ],
              ),
              if (_outputLanguage == 'source') ...<Widget>[
                const SizedBox(height: 6),
                Text(
                  l10n.setupOutputSameSourceHint,
                  style: TextStyle(
                    fontSize: 12,
                    color: palette.sub,
                    height: 1.4,
                  ),
                ),
              ],
            ],
          ),
        ),
        _Section(
          title: l10n.aiPipelineMode,
          child: Column(
            children: <Widget>[
              _ChoiceRow(
                key: const ValueKey<String>('ai-pipeline-accurate'),
                label: l10n.aiPipelineAccurate,
                subtitle: l10n.aiPipelineAccurateDesc,
                selected: _pipelineMode == 'accurate',
                onTap: _busy
                    ? null
                    : () => setState(() => _pipelineMode = 'accurate'),
              ),
              _ChoiceRow(
                key: const ValueKey<String>('ai-pipeline-fast'),
                label: l10n.aiPipelineFast,
                subtitle: l10n.aiPipelineFastDesc,
                selected: _pipelineMode == 'fast',
                onTap:
                    _busy ? null : () => setState(() => _pipelineMode = 'fast'),
              ),
              _ChoiceRow(
                key: const ValueKey<String>('ai-pipeline-batch'),
                label: l10n.aiPipelineBatch,
                subtitle: l10n.aiPipelineBatchDesc,
                selected: _pipelineMode == 'batch',
                onTap: _busy
                    ? null
                    : () => setState(() => _pipelineMode = 'batch'),
              ),
            ],
          ),
        ),
        Builder(
          builder: (BuildContext context) {
            final AiConfig? config = ref.watch(aiConfigProvider).value;
            final String selectedThinking =
                _thinkingLevel ?? normalizeThinkingLevel(config?.thinkingLevel);
            String label(String level) {
              switch (level) {
                case 'minimal':
                  return l10n.aiThinkingLevelMinimal;
                case 'low':
                  return l10n.aiThinkingLevelLow;
                case 'medium':
                  return l10n.aiThinkingLevelMedium;
                case 'high':
                  return l10n.aiThinkingLevelHigh;
                default:
                  return l10n.aiThinkingLevelAuto;
              }
            }

            return _Section(
              title: l10n.aiThinkingLevel,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    l10n.aiThinkingLevelDesc,
                    style: TextStyle(
                      fontSize: 12,
                      color: palette.sub,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      for (final String level in kThinkingLevelChoices)
                        KeyedSubtree(
                          key: ValueKey<String>('ai-thinking-$level'),
                          child: _ChoiceButton(
                            label: label(level),
                            selected: selectedThinking == level,
                            onTap:
                                _busy ? null : () => _setThinkingLevel(level),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
        _Section(
          title: l10n.aiStudySource,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: _ChoiceButton(
                      label: l10n.aiSourcePdf,
                      selected: _pdfMode,
                      onTap:
                          _busy ? null : () => setState(() => _pdfMode = true),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _ChoiceButton(
                      label: l10n.aiSourceText,
                      selected: !_pdfMode,
                      onTap:
                          _busy ? null : () => setState(() => _pdfMode = false),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (_pdfMode)
                Material(
                  color: scheme.surface,
                  borderRadius: BorderRadius.circular(20),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: _busy ? null : _pickPdf,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 22,
                      ),
                      child: Column(
                        children: <Widget>[
                          Icon(
                            _pdfBytes == null
                                ? LucideIcons.fileUp
                                : LucideIcons.fileText,
                            color: scheme.primary,
                            size: 28,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _pdfName ?? l10n.aiPickPdf,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: scheme.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            l10n.aiPdfLimit(
                              AppConstants.aiMaxPdfBytes ~/ (1024 * 1024),
                            ),
                            style: TextStyle(
                              fontSize: 12,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              else
                TextField(
                  key: const ValueKey<String>('ai-source-text'),
                  controller: _sourceText,
                  enabled: !_busy,
                  minLines: 6,
                  maxLines: 12,
                  decoration: InputDecoration(
                    hintText: l10n.aiPasteContent,
                    filled: true,
                    fillColor: scheme.surface,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
            ],
          ),
        ),
        _Section(
          title: l10n.aiLectureTitle,
          child: TextField(
            key: const ValueKey<String>('ai-lecture-title'),
            controller: _lectureTitle,
            enabled: !_busy,
            decoration: InputDecoration(
              hintText: l10n.aiLectureTitleHint,
              filled: true,
              fillColor: scheme.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Reveal(
          order: 5,
          child: _SummaryCard(
            materialTitle: _selectedMaterialTitle(materials.value),
            typeLabel:
                _flashcards ? l10n.aiTypeFlashcards : _typeLabel(l10n, _type),
            count: int.tryParse(_count.text.trim()) ?? 0,
            difficulty: difficultyLabel(l10n, _difficulty),
            outputLanguage: _outputLanguage == 'ar'
                ? l10n.settingsLanguageArabic
                : _outputLanguage == 'en'
                    ? l10n.settingsLanguageEnglish
                    : l10n.setupOutputSameSource,
            pipelineMode: _pipelineMode == 'accurate'
                ? l10n.aiPipelineAccurate
                : _pipelineMode == 'fast'
                    ? l10n.aiPipelineFast
                    : l10n.aiPipelineBatch,
          ),
        ),
        if (_error != null) ...<Widget>[
          const SizedBox(height: 12),
          _FieldError(text: _error!),
        ],
      ],
    );
  }

  String? _selectedMaterialTitle(List<MaterialOverview>? materials) {
    if (materials == null) return null;
    for (final MaterialOverview item in materials) {
      if (item.material.id == _materialId) return item.material.title;
    }
    return null;
  }

  Future<void> _createMaterial() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String? title = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) {
        final TextEditingController controller = TextEditingController();
        String? error;
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setDialogState) {
            void submit() {
              final String value = controller.text.trim();
              if (value.isEmpty) {
                setDialogState(() => error = l10n.aiMaterialTitleRequired);
                return;
              }
              Navigator.of(dialogContext).pop(value);
            }

            return AlertDialog(
              title: Text(l10n.aiNewMaterial),
              content: TextField(
                key: const ValueKey<String>('ai-material-title'),
                controller: controller,
                decoration: InputDecoration(
                  labelText: l10n.aiMaterial,
                  errorText: error,
                ),
                onSubmitted: (_) => submit(),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: Text(l10n.commonCancel),
                ),
                FilledButton(onPressed: submit, child: Text(l10n.commonSave)),
              ],
            );
          },
        );
      },
    );
    if (title == null || !mounted) return;
    try {
      final int id = await ref
          .read(bankRepositoryProvider)
          .createMaterial(StudyMaterial(title: title));
      ref.invalidate(materialsProvider);
      if (!mounted) return;
      setState(() => _materialId = id);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = l10n.errorUnexpected);
    }
  }

  Future<void> _setThinkingLevel(String level) async {
    final String normalized = normalizeThinkingLevel(level);
    setState(() => _thinkingLevel = normalized);
    try {
      final AiConfig current = await ref.read(aiConfigProvider.future);
      await ref
          .read(aiSettingsRepositoryProvider)
          .saveConfig(current.copyWith(thinkingLevel: normalized));
      ref.invalidate(aiConfigProvider);
    } catch (_) {
      // Keep the in-memory selection; the next start also applies it.
    }
  }

  Future<void> _pickPdf() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    try {
      const XTypeGroup group = XTypeGroup(
        label: 'PDF',
        extensions: <String>['pdf'],
        mimeTypes: <String>['application/pdf'],
      );
      final XFile? file = await openFile(
        acceptedTypeGroups: const <XTypeGroup>[group],
      );
      if (file == null) return;
      final Uint8List bytes = await file.readAsBytes();
      if (!mounted) return;
      if (bytes.isEmpty) {
        setState(() => _error = l10n.aiSourceMissing);
        return;
      }
      if (bytes.length > AppConstants.aiMaxPdfBytes) {
        setState(() => _error = l10n.aiSourceTooLarge);
        return;
      }
      final Future<String> fingerprintFuture =
          SourceTextExtractionService.fingerprintForAsync(bytes);
      setState(() {
        _pdfBytes = bytes;
        _pdfFingerprintFuture = fingerprintFuture;
        _pdfName = file.name;
        _error = null;
        if (_lectureTitle.text.trim().isEmpty) {
          _lectureTitle.text =
              file.name.replaceAll(RegExp(r'\.pdf$', caseSensitive: false), '');
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = l10n.aiSourceMissing);
    }
  }

  Future<void> _start() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (_busy) return;
    final int? count = int.tryParse(_count.text.trim());
    if (count == null ||
        count < AppConstants.aiMinQuestionCount ||
        count > AppConstants.aiMaxQuestionCount) {
      setState(() => _error = l10n.aiCountInvalid);
      return;
    }
    if (_lectureTitle.text.trim().isEmpty) {
      setState(() => _error = l10n.aiLectureTitleRequired);
      return;
    }
    if (_materialId == null) {
      setState(() => _error = l10n.aiSelectMaterial);
      return;
    }
    if (_pdfMode && _pdfBytes == null) {
      setState(() => _error = l10n.aiSourceMissing);
      return;
    }
    if (!_pdfMode && _sourceText.text.trim().isEmpty) {
      setState(() => _error = l10n.aiSourceMissing);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final AiConfig loadedConfig = await ref.read(aiConfigProvider.future);
      final AiConfig config = _thinkingLevel == null
          ? loadedConfig
          : loadedConfig.copyWith(thinkingLevel: _thinkingLevel);
      final String? key = await ref
          .read(aiSettingsRepositoryProvider)
          .readApiKey(config.provider);
      if (key == null || key.trim().isEmpty) {
        if (!mounted) return;
        setState(() {
          _busy = false;
          _error = l10n.aiGenerationMissingKey;
        });
        return;
      }
      await _saveGenerationSource(_materialId!);
      if (!mounted) return;
      String sourceKind = _pdfMode ? 'pdf' : 'text';
      String sourceText = _pdfMode ? '' : _sourceText.text;
      Uint8List? requestPdfBytes = _pdfMode ? _pdfBytes : null;
      if (_pdfMode && _pdfBytes != null) {
        final String? readyText = await _readyPdfText(
          _materialId!,
          _pdfBytes!,
        );
        if (readyText != null) {
          sourceKind = 'text';
          sourceText = readyText;
          requestPdfBytes = null;
        }
      }
      if (!mounted) return;
      final AiGenerationOperation operation = await ref
          .read(aiGenerationServiceProvider)
          .prepare(
            AiGenerationRequest(
              materialId: _materialId,
              materialTitle: _selectedMaterialTitle(
                    ref.read(materialsProvider).value,
                  ) ??
                  '',
              questionType: _flashcards ? AiQuestionType.multipleChoice : _type,
              resourceKind: _flashcards ? 'flashcards' : 'questions',
              questionCount: count,
              difficulty: _difficulty,
              outputLanguage: _outputLanguage,
              lectureTitle: _lectureTitle.text.trim(),
              sourceKind: sourceKind,
              sourceText: sourceText,
              pdfBytes: requestPdfBytes,
              pdfFilename: sourceKind == 'pdf' ? (_pdfName ?? '') : '',
              sourceLanguage: _sourceLanguage,
              targetLanguage: _targetLanguage,
              pipelineMode: _pipelineMode,
            ),
            config: config,
          );
      if (!mounted) return;
      setState(() => _busy = false);
      ref.invalidate(incompleteAiOperationsProvider);
      await _openProgress(operation.id);
    } on AiGenerationException catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = error.code == 'alreadyRunning'
            ? l10n.aiGenerationAlreadyRunning
            : _generationError(l10n, error.code);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = l10n.errorUnexpected;
      });
    }
  }

  Future<String?> _readyPdfText(
    int materialId,
    Uint8List bytes,
  ) async {
    try {
      if (bytes.isEmpty) return null;
      final String fingerprint = await (_pdfFingerprintFuture ??
          SourceTextExtractionService.fingerprintForAsync(bytes));
      final BankRepository banks = ref.read(bankRepositoryProvider);
      final List<SubjectSource> existing =
          await banks.sourcesForMaterial(materialId);
      for (final SubjectSource source in existing) {
        if (!source.isPdf) continue;
        final String path = source.filePath.trim();
        if (path.isEmpty) continue;
        final bool identical =
            await SourceTextExtractionService.hasIdenticalContent(path, bytes);
        if (!identical) {
          continue;
        }
        final SourceTextDocument? ready = ref
            .read(sourceTextExtractionServiceProvider)
            .readyDocumentForFingerprint(source, fingerprint);
        if (ready != null) return ready.renderedText;
      }
    } catch (_) {
      // Fall back to the PDF itself when ready text cannot be read.
    }
    return null;
  }

  Future<void> _saveGenerationSource(int materialId) async {
    final BankRepository banks = ref.read(bankRepositoryProvider);
    final List<SubjectSource> existing = await banks.sourcesForMaterial(
      materialId,
    );
    final String title = _lectureTitle.text.trim().isEmpty
        ? (_pdfMode ? (_pdfName ?? 'PDF') : 'Text source')
        : _lectureTitle.text.trim();
    if (_pdfMode) {
      final Uint8List? bytes = _pdfBytes;
      if (bytes == null || bytes.isEmpty) return;
      final String name =
          (_pdfName ?? '').trim().isEmpty ? 'study.pdf' : _pdfName!.trim();
      for (final SubjectSource source in existing) {
        if (!source.isPdf) continue;
        final String path = source.filePath.trim();
        if (path.isNotEmpty) {
          try {
            if (await SourceTextExtractionService.hasIdenticalContent(
              path,
              bytes,
            )) {
              return;
            }
          } catch (_) {
            // Continue and save a fresh copy below.
          }
        }
      }
      final String dbPath = ref.read(appDatabaseProvider).db.path;
      final Directory dir = Directory(
        p.join(p.dirname(dbPath), 'material_sources'),
      );
      await dir.create(recursive: true);
      final File target = File(
        p.join(
          dir.path,
          'material_${materialId}_${DateTime.now().microsecondsSinceEpoch}.pdf',
        ),
      );
      await target.writeAsBytes(bytes, flush: true);
      final SubjectSource saved = SubjectSource(
        materialId: materialId,
        title: title,
        kind: 'pdf',
        fileName: name,
        filePath: target.path,
      );
      final int id = await banks.addSource(saved);
      ref.invalidate(sourcesProvider(materialId));
      ref.invalidate(materialsProvider);
      if (!mounted) return;
      triggerSourceTextExtraction(
        context,
        saved.copyWith(id: id),
        bytes,
      );
      return;
    }
    final String text = _sourceText.text.trim();
    if (text.isEmpty) return;
    for (final SubjectSource source in existing) {
      if (!source.isPdf && source.text.trim() == text) return;
    }
    await banks.addSource(
      SubjectSource(
        materialId: materialId,
        title: title,
        kind: 'text',
        text: text,
      ),
    );
    ref.invalidate(sourcesProvider(materialId));
    ref.invalidate(materialsProvider);
  }

  Future<void> _openProgress(String operationId) async {
    await context.push<void>(
      '/ai-progress/$operationId',
    );
    ref.invalidate(materialsProvider);
    ref.invalidate(incompleteAiOperationsProvider);
    ref.invalidate(banksControllerProvider);
  }

  String _generationError(AppLocalizations l10n, String code) {
    switch (code) {
      case 'missingSource':
        return l10n.aiSourceMissing;
      case 'sourceTooLarge':
        return l10n.aiSourceTooLarge;
      case 'invalidCount':
        return l10n.aiCountInvalid;
      case 'materialMissing':
      case 'materialTitleRequired':
        return l10n.aiSelectMaterial;
      case 'lectureTitleRequired':
        return l10n.aiLectureTitleRequired;
      case 'alreadyRunning':
        return l10n.aiGenerationAlreadyRunning;
      default:
        return l10n.errorUnexpected;
    }
  }

  String _typeLabel(AppLocalizations l10n, AiQuestionType type) {
    switch (type) {
      case AiQuestionType.multipleChoice:
        return l10n.aiTypeMultipleChoice;
      case AiQuestionType.trueFalse:
        return l10n.aiTypeTrueFalse;
      case AiQuestionType.fillBlank:
        return l10n.aiTypeFillBlank;
      case AiQuestionType.questionAnswer:
        return l10n.aiTypeQuestionAnswer;
      case AiQuestionType.translationWriting:
        return l10n.aiTypeTranslation;
      case AiQuestionType.definitions:
        return l10n.aiTypeDefinitions;
      case AiQuestionType.understandingAnalysis:
        return l10n.aiTypeUnderstanding;
    }
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: TextStyle(
              color: palette.text,
              fontSize: 16,
              fontWeight: FontWeight.w600,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}

class _DropdownSurface extends StatelessWidget {
  const _DropdownSurface({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: child,
    );
  }
}

class _EmptyMaterialField extends StatelessWidget {
  const _EmptyMaterialField({required this.hint, required this.onPressed});

  final String hint;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return AppButton(
      hint,
      color: palette.soft,
      foregroundColor: palette.primary,
      onPressed: onPressed,
    );
  }
}

class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({
    super.key,
    required this.label,
    this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String? subtitle;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        color: selected ? palette.tint(palette.primary) : null,
        onTap: onTap,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    label,
                    style: TextStyle(
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: palette.text,
                      height: 1.5,
                    ),
                  ),
                  if (subtitle != null) ...<Widget>[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.sub,
                        height: 1.35,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Icon(
              selected ? LucideIcons.circleDot : LucideIcons.circle,
              size: 20,
              color: palette.primary,
            ),
          ],
        ),
      ),
    );
  }
}

class _ChoiceButton extends StatelessWidget {
  const _ChoiceButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return Material(
      color: selected ? palette.primary : palette.surface,
      borderRadius: BorderRadius.circular(999),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 13),
          child: Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? palette.onPrimary : palette.text,
            ),
          ),
        ),
      ),
    );
  }
}

class _QuickPill extends StatelessWidget {
  const _QuickPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return Material(
      color: selected ? palette.primary : palette.surface,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? palette.onPrimary : palette.text,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

class _LanguageChoice extends StatelessWidget {
  const _LanguageChoice({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final String value;
  final ValueChanged<String?>? onChanged;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: TextStyle(fontSize: 12, color: palette.sub),
        ),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(16),
          ),
          child: DropdownButton<String>(
            isExpanded: true,
            value: value,
            underline: const SizedBox.shrink(),
            dropdownColor: palette.surface,
            onChanged: onChanged,
            items: const <DropdownMenuItem<String>>[
              DropdownMenuItem<String>(value: 'ar', child: Text('العربية')),
              DropdownMenuItem<String>(value: 'en', child: Text('English')),
            ],
          ),
        ),
      ],
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.materialTitle,
    required this.typeLabel,
    required this.count,
    required this.difficulty,
    required this.outputLanguage,
    required this.pipelineMode,
  });

  final String? materialTitle;
  final String typeLabel;
  final int count;
  final String difficulty;
  final String outputLanguage;
  final String pipelineMode;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    return AppCard(
      color: palette.tint(palette.primary),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            l10n.aiSettingsSummary,
            style: TextStyle(
              color: palette.text,
              fontWeight: FontWeight.w700,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 10),
          _SummaryLine(label: l10n.aiMaterial, value: materialTitle ?? '—'),
          _SummaryLine(label: l10n.aiQuestionType, value: typeLabel),
          _SummaryLine(label: l10n.aiQuestionCount, value: '$count'),
          _SummaryLine(label: l10n.aiDifficulty, value: difficulty),
          _SummaryLine(
            label: l10n.aiOutputLanguage,
            value: outputLanguage,
          ),
          _SummaryLine(
            label: l10n.aiPipelineMode,
            value: pipelineMode,
          ),
        ],
      ),
    );
  }
}

class _SummaryLine extends StatelessWidget {
  const _SummaryLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: TextStyle(fontSize: 13, color: palette.sub),
            ),
          ),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: palette.text,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FieldError extends StatelessWidget {
  const _FieldError({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return AppCard(
      color: palette.tint(palette.danger),
      padding: const EdgeInsets.all(14),
      child: BidiText(
        text,
        style: TextStyle(color: palette.danger, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _ResumeCard extends StatelessWidget {
  const _ResumeCard({required this.operation, required this.onResume});

  final AiGenerationOperation operation;
  final VoidCallback onResume;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    '${operation.materialTitle} · '
                    '${operation.questionType.englishLabel}',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: palette.text,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    l10n.aiResumeProgress(
                      operation.generatedCount,
                      operation.requestedCount,
                    ),
                    style: TextStyle(fontSize: 12, color: palette.sub),
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: onResume,
              child: Text(l10n.aiResumeButton),
            ),
          ],
        ),
      ),
    );
  }
}
