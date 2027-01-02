import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_page.dart';
import '../../core/widgets/app_section.dart';
import '../../core/widgets/app_text_field.dart';
import '../../data/services/ai_generation_service.dart';
import '../../data/services/source_text_extraction_service.dart';
import '../../domain/entities/ai_config.dart';
import '../../domain/entities/ai_generation_operation.dart';
import '../../domain/entities/ai_generation_request.dart';
import '../../domain/entities/bank_overview.dart';
import '../../domain/entities/material.dart';
import '../../domain/entities/question_difficulty.dart';
import '../../domain/services/source_text_document.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';
import '../ai_generation/generation_progress_screen.dart';
import 'source_picker_sheet.dart';
import 'subject_source_actions.dart';
import 'subject_style.dart';

/// Focused generation configuration: bank name, source confirmation, count,
/// difficulty and language. Starts the real incremental generation.
class SetupScreen extends ConsumerStatefulWidget {
  const SetupScreen({
    super.key,
    required this.material,
    required this.kind,
    required this.selectedSources,
  });

  final StudyMaterial material;
  final SubjectKind kind;
  final List<SubjectSource> selectedSources;

  @override
  ConsumerState<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends ConsumerState<SetupScreen> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _count = TextEditingController(text: '10');
  late List<SubjectSource> _sources;
  QuestionDifficulty _difficulty = QuestionDifficulty.medium;
  String _outputLanguage = 'source';
  String _sourceLanguage = 'ar';
  String _targetLanguage = 'en';
  bool _initialized = false;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _sources = List<SubjectSource>.from(widget.selectedSources);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      final AppLocalizations l10n = AppLocalizations.of(context);
      _outputLanguage = 'source';
      _name.text =
          '${widget.material.title} — ${subjectKindLabelFor(context, l10n, widget.kind)}';
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _count.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    final SubjectKindInfo info = subjectKindInfo(widget.kind);
    final int materialId = widget.material.id ?? 0;
    final List<BankOverview> materialBanks =
        ref.watch(materialBanksProvider(materialId)).value ??
            const <BankOverview>[];
    BankOverview? existingBank;
    for (final BankOverview bank in materialBanks) {
      if (SubjectKind.fromBank(bank) == widget.kind) {
        existingBank = bank;
        break;
      }
    }
    return AppPage(
      bottom: AppButton(
        _busy ? l10n.aiGenerating : l10n.v2StartGeneration,
        key: const ValueKey<String>('subject-start-generation'),
        onPressed: _busy ? null : _start,
      ),
      children: <Widget>[
        AppHeader(title: subjectKindLabelFor(context, l10n, widget.kind)),
        Text(
          widget.material.title,
          style: TextStyle(color: palette.sub, fontSize: 14),
        ),
        const SizedBox(height: 16),
        const SizedBox(height: 18),
        _Label(l10n.setupSourceSection),
        const SizedBox(height: 8),
        AppCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(LucideIcons.fileText, color: palette.primary, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      l10n.v2SelectedSources(_sources.length),
                      style: TextStyle(
                        color: palette.text,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _busy ? null : _changeSources,
                    child: Text(l10n.sourceChange),
                  ),
                ],
              ),
              for (final SubjectSource source in _sources)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    '• ${source.title}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: palette.sub, fontSize: 13),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        _Label(l10n.v2Count),
        const SizedBox(height: 8),
        TextField(
          key: const ValueKey<String>('subject-count'),
          controller: _count,
          keyboardType: TextInputType.number,
          onChanged: (_) => setState(() {}),
          style: TextStyle(color: palette.text, fontSize: 15),
          decoration: InputDecoration(
            filled: true,
            fillColor: palette.surface,
            contentPadding: const EdgeInsets.all(16),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final int value in <int>[10, 20, 30, 50])
              _Pill(
                label: '$value',
                selected: _count.text.trim() == '$value',
                onTap:
                    _busy ? null : () => setState(() => _count.text = '$value'),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          l10n.aiCountHint(
            AppConstants.aiMinQuestionCount,
            AppConstants.aiMaxQuestionCount,
          ),
          style: TextStyle(fontSize: 12, color: palette.sub),
        ),
        const SizedBox(height: 18),
        _Label(l10n.v2Difficulty),
        const SizedBox(height: 8),
        Row(
          children: <Widget>[
            for (final QuestionDifficulty difficulty
                in const <QuestionDifficulty>[
              QuestionDifficulty.easy,
              QuestionDifficulty.medium,
              QuestionDifficulty.hard,
            ])
              Expanded(
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: _Pill(
                    label: _difficultyLabel(l10n, difficulty),
                    selected: _difficulty == difficulty,
                    onTap: _busy
                        ? null
                        : () => setState(() => _difficulty = difficulty),
                  ),
                ),
              ),
          ],
        ),
        _Label(l10n.v2BankName),
        const SizedBox(height: 8),
        AppTextField(
          l10n.v2BankName,
          key: const ValueKey<String>('subject-bank-name'),
          controller: _name,
          onChanged: (_) => setState(() {}),
        ),
        if (existingBank != null) ...<Widget>[
          const SizedBox(height: 8),
          AppCard(
            color: palette.tint(info.color),
            padding: const EdgeInsets.all(12),
            child: Row(
              children: <Widget>[
                Icon(LucideIcons.info, color: info.color, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.setupReuseExisting(existingBank.title),
                    style: TextStyle(
                      color: palette.text,
                      fontSize: 12,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 18),
        _Label(l10n.aiOutputLanguage),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            _Pill(
              label: l10n.setupOutputSameSource,
              key: const ValueKey<String>('setup-language-source'),
              selected: _outputLanguage == 'source',
              onTap: _busy
                  ? null
                  : () => setState(() => _outputLanguage = 'source'),
            ),
            _Pill(
              label: l10n.settingsLanguageArabic,
              key: const ValueKey<String>('setup-language-ar'),
              selected: _outputLanguage == 'ar',
              onTap:
                  _busy ? null : () => setState(() => _outputLanguage = 'ar'),
            ),
            _Pill(
              label: l10n.settingsLanguageEnglish,
              key: const ValueKey<String>('setup-language-en'),
              selected: _outputLanguage == 'en',
              onTap:
                  _busy ? null : () => setState(() => _outputLanguage = 'en'),
            ),
          ],
        ),
        if (_outputLanguage == 'source') ...<Widget>[
          const SizedBox(height: 6),
          Text(
            l10n.setupOutputSameSourceHint,
            style: TextStyle(fontSize: 12, color: palette.sub, height: 1.4),
          ),
        ],
        if (widget.kind == SubjectKind.translationWriting) ...<Widget>[
          const SizedBox(height: 18),
          _Label(l10n.aiTranslationDirection),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                child: _Pill(
                  label: l10n.settingsLanguageArabic,
                  selected: _sourceLanguage == 'ar',
                  onTap: _busy
                      ? null
                      : () => setState(() => _sourceLanguage = 'ar'),
                ),
              ),
              const SizedBox(width: 8),
              const Icon(LucideIcons.arrowLeft, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: _Pill(
                  label: l10n.settingsLanguageEnglish,
                  selected: _targetLanguage == 'en',
                  onTap: _busy
                      ? null
                      : () => setState(() => _targetLanguage = 'en'),
                ),
              ),
            ],
          ),
        ],
        if (_error != null) ...<Widget>[
          const SizedBox(height: 16),
          AppCard(
            color: palette.tint(palette.danger),
            padding: const EdgeInsets.all(14),
            child: Text(
              _error!,
              style: TextStyle(
                color: palette.danger,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Future<void> _changeSources() async {
    final List<SubjectSource>? picked = await showSourcePickerSheet(
      context,
      material: widget.material,
      initialSelected: _sources,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _sources = picked;
      _error = null;
    });
  }

  String _difficultyLabel(
      AppLocalizations l10n, QuestionDifficulty difficulty) {
    switch (difficulty) {
      case QuestionDifficulty.easy:
        return l10n.v2Easy;
      case QuestionDifficulty.medium:
      case QuestionDifficulty.unspecified:
        return l10n.v2Medium;
      case QuestionDifficulty.hard:
        return l10n.v2Hard;
    }
  }

  Future<void> _start() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final int? materialId = widget.material.id;
    final String name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = l10n.v2BankNameRequired);
      return;
    }
    if (materialId == null) {
      setState(() => _error = l10n.errorUnexpected);
      return;
    }
    final int? count = int.tryParse(_count.text.trim());
    if (count == null ||
        count < AppConstants.aiMinQuestionCount ||
        count > AppConstants.aiMaxQuestionCount) {
      setState(() => _error = l10n.aiCountInvalid);
      return;
    }
    if (_sources.isEmpty) {
      setState(() => _error = l10n.aiSourceMissing);
      return;
    }
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      String sourceKind = 'text';
      String sourceText = '';
      Uint8List? pdfBytes;
      String pdfFilename = '';
      final List<SubjectSource> pdfSources = _sources
          .where((SubjectSource source) => source.isPdf)
          .toList(growable: false);
      if (pdfSources.isNotEmpty) {
        if (_sources.length != 1 || pdfSources.length != 1) {
          setState(() => _error = l10n.v2SourcePdfOnlyOne);
          return;
        }
        final SubjectSource pdf = pdfSources.first;
        final File file = File(pdf.filePath);
        if (pdf.filePath.trim().isEmpty || !file.existsSync()) {
          setState(() => _error = l10n.v2SourceFileMissing);
          return;
        }
        final Uint8List loadedBytes = await file.readAsBytes();
        if (!mounted) return;
        if (loadedBytes.isEmpty) {
          setState(() => _error = l10n.v2SourceFileMissing);
          return;
        }
        pdfBytes = loadedBytes;
        pdfFilename =
            pdf.fileName.trim().isEmpty ? pdf.title : pdf.fileName.trim();
        final String fingerprint =
            await SourceTextExtractionService.fingerprintForAsync(loadedBytes);
        if (!mounted) return;
        final SourceTextDocument? ready = ref
            .read(sourceTextExtractionServiceProvider)
            .readyDocumentForFingerprint(pdf, fingerprint);
        if (ready != null) {
          sourceKind = 'text';
          sourceText = ready.renderedText;
          pdfBytes = null;
        } else {
          sourceKind = 'pdf';
          triggerSourceTextExtraction(context, pdf, loadedBytes);
        }
      } else {
        final StringBuffer buffer = StringBuffer();
        for (final SubjectSource source in _sources) {
          final String text = source.text.trim();
          if (text.isEmpty) continue;
          if (buffer.isNotEmpty) buffer.writeln();
          buffer.writeln('## ${source.title}');
          buffer.writeln(text);
        }
        sourceText = buffer.toString().trim();
        if (sourceText.isEmpty) {
          if (!mounted) return;
          setState(() => _error = l10n.aiSourceMissing);
          return;
        }
      }

      final AiConfig config = await ref.read(aiConfigProvider.future);
      final String? key = await ref
          .read(aiSettingsRepositoryProvider)
          .readApiKey(config.provider);
      if (!mounted) return;
      if (key == null || key.trim().isEmpty) {
        setState(() {
          _busy = false;
          _error = l10n.aiGenerationMissingKey;
        });
        return;
      }
      final AiGenerationOperation operation =
          await ref.read(aiGenerationServiceProvider).prepare(
                AiGenerationRequest(
                  materialId: materialId,
                  materialTitle: widget.material.title,
                  questionType: widget.kind.aiType,
                  resourceKind: widget.kind.resourceKind,
                  questionCount: count,
                  difficulty: _difficulty,
                  outputLanguage: _outputLanguage,
                  lectureTitle: name,
                  sourceKind: sourceKind,
                  sourceText: sourceKind == 'pdf' ? '' : sourceText,
                  pdfBytes: sourceKind == 'pdf' ? pdfBytes : null,
                  pdfFilename: pdfFilename,
                  sourceLanguage: _sourceLanguage,
                  targetLanguage: _targetLanguage,
                  pipelineMode: 'fast',
                ),
                config: config,
              );
      if (operation.bankId != null) {
        await ref
            .read(bankRepositoryProvider)
            .updateTargetCount(operation.bankId!, count);
        await ref.read(bankRepositoryProvider).rename(operation.bankId!, name);
        await ref
            .read(aiGenerationOperationRepositoryProvider)
            .updateBankTitle(operation.id, name);
      }
      ref.invalidate(materialsProvider);
      ref.invalidate(materialBanksProvider(materialId));
      ref.invalidate(banksControllerProvider);
      ref.invalidate(statisticsProvider);
      if (!mounted) return;
      setState(() => _busy = false);
      await Navigator.of(context).pushReplacement<void, void>(
        AppPageRoute<void>(
          builder: (_) => GenerationProgressScreen(
            operationId: operation.id,
            returnToRoot: true,
          ),
        ),
      );
    } on AiGenerationException catch (error) {
      if (!mounted) return;
      if (error.code == 'alreadyRunning' && error.detail.trim().isNotEmpty) {
        final String operationId = error.detail.trim();
        setState(() => _busy = false);
        await Navigator.of(context).pushReplacement<void, void>(
          AppPageRoute<void>(
            builder: (_) => GenerationProgressScreen(
              operationId: operationId,
              returnToRoot: true,
              autoStart: false,
            ),
          ),
        );
        return;
      }
      setState(() {
        _busy = false;
        _error = _generationError(l10n, error.code);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = l10n.errorUnexpected;
      });
    } finally {
      if (mounted && _busy) {
        setState(() => _busy = false);
      }
    }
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
        return l10n.v2BankNameRequired;
      case 'alreadyRunning':
        return l10n.aiGenerationAlreadyRunning;
      default:
        return l10n.errorUnexpected;
    }
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return Text(
      text,
      style: TextStyle(
        color: palette.text,
        fontSize: 16,
        fontWeight: FontWeight.w600,
        height: 1.5,
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    super.key,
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
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? palette.primary : palette.surface,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            label,
            maxLines: 1,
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
