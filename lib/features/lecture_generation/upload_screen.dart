import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bidi_text.dart';
import '../../data/services/ai_service.dart';
import '../../domain/entities/ai_config.dart';
import '../../domain/entities/curriculum.dart';
import '../../domain/entities/question_difficulty.dart';
import '../../domain/services/import_models.dart';
import '../../domain/services/lecture_generation_prompt.dart';
import '../../l10n/app_localizations.dart';
import '../quiz/study_mode_text.dart';
import '../settings/ai_settings_section.dart';
import 'generation_review_screen.dart';

/// Generate a new lecture from a PDF using the student's own secure AI key.
/// Nothing is written until the generated questions pass KQ2 validation and the
/// student reviews, edits and accepts them on the next screen.
class UploadScreen extends ConsumerStatefulWidget {
  const UploadScreen({
    super.key,
    required this.bankId,
    required this.bankTitle,
  });

  final int bankId;
  final String bankTitle;

  @override
  ConsumerState<UploadScreen> createState() => _UploadScreenState();
}

class _UploadScreenState extends ConsumerState<UploadScreen> {
  // Gemini inlineData must fit the request-size limit after base64 inflation,
  // so keep the raw PDF safely below ~14 MB (10 MB raw ≈ 13.3 MB base64).
  static const int _maxPdfBytes = 10 * 1024 * 1024;

  final TextEditingController _lectureTitle = TextEditingController();
  final List<int> _counts = const <int>[10, 20, 30];

  Uint8List? _pdfBytes;
  String? _pdfName;
  int _questionCount = 20;
  QuestionDifficulty _difficulty = QuestionDifficulty.medium;
  List<Chapter> _chapters = const <Chapter>[];
  int? _chapterId;
  bool _loadingChapters = true;
  bool _reading = false;
  bool _generating = false;
  String? _error;
  bool _needsKey = false;

  @override
  void initState() {
    super.initState();
    _loadChapters();
  }

  @override
  void dispose() {
    _lectureTitle.dispose();
    super.dispose();
  }

  Future<void> _loadChapters() async {
    try {
      final List<Chapter> chapters = await ref
          .read(curriculumRepositoryProvider)
          .chaptersForBank(widget.bankId);
      if (!mounted) return;
      setState(() {
        _chapters = chapters;
        _chapterId = chapters.isEmpty ? null : chapters.first.id;
        _loadingChapters = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingChapters = false);
    }
  }

  Future<void> _pickPdf() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (_reading || _generating) return;
    setState(() {
      _reading = true;
      _error = null;
      _needsKey = false;
    });
    try {
      const XTypeGroup pdfGroup = XTypeGroup(
        label: 'PDF',
        extensions: <String>['pdf'],
        mimeTypes: <String>['application/pdf'],
      );
      final XFile? file = await openFile(
        acceptedTypeGroups: const <XTypeGroup>[pdfGroup],
      );
      if (file == null) {
        if (mounted) setState(() => _reading = false);
        return;
      }
      final Uint8List bytes = await file.readAsBytes();
      if (!mounted) return;
      if (bytes.isEmpty) {
        setState(() {
          _reading = false;
          _error = l10n.uploadPickFailed;
        });
        return;
      }
      if (bytes.length > _maxPdfBytes) {
        setState(() {
          _reading = false;
          _error = l10n.uploadPdfTooLarge;
        });
        return;
      }
      setState(() {
        _pdfBytes = bytes;
        _pdfName = file.name;
        _reading = false;
        if (_lectureTitle.text.trim().isEmpty) {
          _lectureTitle.text = _titleFromFileName(file.name);
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _reading = false;
        _error = l10n.uploadPickFailed;
      });
    }
  }

  String _titleFromFileName(String name) {
    String title = name;
    if (title.toLowerCase().endsWith('.pdf')) {
      title = title.substring(0, title.length - 4);
    }
    title = title.replaceAll(RegExp(r'[_-]+'), ' ').trim();
    return title.isEmpty ? name : title;
  }

  Future<void> _generate() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (_generating || _reading) return;
    if (_pdfBytes == null) {
      setState(() {
        _error = l10n.uploadPdfMissing;
        _needsKey = false;
      });
      return;
    }
    final String title = _lectureTitle.text.trim();
    if (title.isEmpty) {
      setState(() {
        _error = l10n.uploadLectureTitleRequired;
        _needsKey = false;
      });
      return;
    }
    setState(() {
      _generating = true;
      _error = null;
      _needsKey = false;
    });
    try {
      final AiConfig config = await ref.read(aiConfigProvider.future);
      final String? key = await ref
          .read(aiSettingsRepositoryProvider)
          .readApiKey(config.provider);
      if (key == null || key.trim().isEmpty) {
        if (!mounted) return;
        setState(() {
          _generating = false;
          _needsKey = true;
          _error = '${l10n.uploadNeedsKeyTitle}: ${l10n.uploadNeedsKeyBody}';
        });
        return;
      }
      final String prompt = LectureGenerationPrompt.build(
        questionCount: _questionCount,
        difficulty: _difficulty.name,
      );
      final String raw = await ref.read(aiServiceProvider).generateQuestions(
            config: config,
            apiKey: key,
            prompt: prompt,
            pdfBytes: _pdfBytes,
            pdfFilename: _pdfName,
          );
      final ImportPreview preview =
          ref.read(generatedQuestionsParserProvider).parse(raw);
      if (!preview.canImport) {
        throw AiException(
          'invalidJson',
          detail: l10n.aiErrorInvalidJsonSummary(
            preview.validCount,
            preview.invalidCount,
          ),
        );
      }
      if (!mounted) return;
      setState(() => _generating = false);
      final bool? saved = await Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(
          builder: (_) => GenerationReviewScreen(
            bankId: widget.bankId,
            bankTitle: widget.bankTitle,
            chapterId: _chapterId,
            lectureTitle: title,
            providerLabel: aiProviderLabel(l10n, config.provider),
            difficultyLabel: difficultyLabel(l10n, _difficulty),
            preview: preview,
          ),
        ),
      );
      if (!mounted) return;
      if (saved == true) Navigator.of(context).pop(true);
    } on AiException catch (error) {
      if (!mounted) return;
      setState(() {
        _generating = false;
        _needsKey = error.code == 'missingKey';
        _error = l10n.uploadGenerationFailed(
          aiFailureText(l10n, error),
        );
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _generating = false;
        _error = l10n.uploadGenerationFailed(l10n.aiErrorRequest);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool busy = _reading || _generating;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.uploadTitle)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppTheme.pagePadding,
          8,
          AppTheme.pagePadding,
          24,
        ),
        children: <Widget>[
          Text(
            l10n.uploadSubtitle,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 12),
          Material(
            color: scheme.surface,
            borderRadius: BorderRadius.circular(20),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: busy ? null : _pickPdf,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 30,
                ),
                child: Column(
                  children: <Widget>[
                    Icon(
                      _pdfBytes == null
                          ? LucideIcons.fileUp
                          : LucideIcons.fileText,
                      size: 32,
                      color: scheme.primary,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _reading
                          ? l10n.uploadReadingPdf
                          : (_pdfBytes == null
                              ? l10n.uploadPickPdf
                              : l10n.uploadChangePdf),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: scheme.primary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _pdfName ?? l10n.uploadNoPdf,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            l10n.uploadLectureTitle,
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 14),
          ),
          const SizedBox(height: 8),
          TextField(
            key: const ValueKey<String>('upload-lecture-title'),
            controller: _lectureTitle,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
              hintText: l10n.uploadLectureTitle,
              filled: true,
              fillColor: scheme.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(20),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            l10n.uploadChapter,
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 14),
          ),
          const SizedBox(height: 8),
          if (_loadingChapters)
            const LinearProgressIndicator(minHeight: 2)
          else if (_chapters.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: BoxDecoration(
                color: scheme.surface,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(l10n.uploadChapterDefault),
            )
          else
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: scheme.surface,
                borderRadius: BorderRadius.circular(20),
              ),
              child: DropdownButton<int>(
                isExpanded: true,
                value: _chapterId,
                underline: const SizedBox.shrink(),
                onChanged: busy
                    ? null
                    : (int? value) => setState(() => _chapterId = value),
                items: <DropdownMenuItem<int>>[
                  for (final Chapter chapter in _chapters)
                    if (chapter.id != null)
                      DropdownMenuItem<int>(
                        value: chapter.id,
                        child: Text(chapter.title),
                      ),
                ],
              ),
            ),
          const SizedBox(height: 18),
          Text(
            l10n.uploadQuestionCount,
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 14),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final int count in _counts)
                _PillChoice(
                  label: '$count',
                  selected: _questionCount == count,
                  onTap: busy
                      ? null
                      : () => setState(() => _questionCount = count),
                ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            l10n.uploadDifficulty,
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 14),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final QuestionDifficulty difficulty
                  in const <QuestionDifficulty>[
                QuestionDifficulty.easy,
                QuestionDifficulty.medium,
                QuestionDifficulty.hard,
              ])
                _PillChoice(
                  label: difficultyLabel(l10n, difficulty),
                  selected: _difficulty == difficulty,
                  onTap: busy
                      ? null
                      : () => setState(() => _difficulty = difficulty),
                ),
            ],
          ),
          if (_error != null) ...<Widget>[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: scheme.error.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  BidiText(
                    _error!,
                    style: TextStyle(
                      color: scheme.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (_needsKey) ...<Widget>[
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: () => context.push<void>('/settings'),
                      child: Text(l10n.uploadOpenSettings),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppTheme.pagePadding,
            8,
            AppTheme.pagePadding,
            12,
          ),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton(
              key: const ValueKey<String>('upload-generate'),
              onPressed: busy ? null : _generate,
              child: _generating
                  ? Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        const SizedBox(width: 10),
                        Flexible(child: Text(l10n.uploadGenerating)),
                      ],
                    )
                  : Text(l10n.uploadGenerate),
            ),
          ),
        ),
      ),
    );
  }
}

class _PillChoice extends StatelessWidget {
  const _PillChoice({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: selected ? AppTheme.ink : scheme.surface,
        shape: const StadiumBorder(),
        shadows: AppTheme.floatingShadow,
      ),
      child: Material(
        color: Colors.transparent,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 15,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                color: selected ? Colors.white : scheme.onSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
