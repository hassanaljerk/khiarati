import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_page.dart';
import '../../core/widgets/app_section.dart';
import '../../core/widgets/bidi_text.dart';
import '../../data/services/ai_service.dart';
import '../../domain/entities/ai_config.dart';
import '../../domain/entities/curriculum.dart';
import '../../domain/entities/question_difficulty.dart';
import '../../domain/services/import_models.dart';
import '../../domain/services/lecture_generation_prompt.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';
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
        AppPageRoute<bool>(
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
    final AppPalette palette = AppPalette.of(context);
    final bool busy = _reading || _generating;
    return AppPage(
      bottom: SizedBox(
        width: double.infinity,
        child: AppButton(
          _generating ? l10n.uploadGenerating : l10n.uploadGenerate,
          key: const ValueKey<String>('upload-generate'),
          onPressed: busy ? null : _generate,
        ),
      ),
      children: <Widget>[
        AppHeader(title: l10n.uploadTitle),
        const SizedBox(height: 8),
        Text(
          l10n.uploadSubtitle,
          style: TextStyle(color: palette.sub, fontSize: 14, height: 1.5),
        ),
        const SizedBox(height: 12),
        AppCard(
          onTap: busy ? null : _pickPdf,
          child: Column(
            children: <Widget>[
              Icon(
                _pdfBytes == null ? LucideIcons.fileUp : LucideIcons.fileText,
                size: 32,
                color: palette.primary,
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
                  color: palette.primary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _pdfName ?? l10n.uploadNoPdf,
                textAlign: TextAlign.center,
                style: TextStyle(color: palette.sub, fontSize: 13),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Text(
          l10n.uploadLectureTitle,
          style: TextStyle(color: palette.sub, fontSize: 14),
        ),
        const SizedBox(height: 8),
        TextField(
          key: const ValueKey<String>('upload-lecture-title'),
          controller: _lectureTitle,
          textInputAction: TextInputAction.done,
          style: TextStyle(color: palette.text, fontSize: 15),
          decoration: InputDecoration(
            hintText: l10n.uploadLectureTitle,
            filled: true,
            fillColor: palette.surface,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        const SizedBox(height: 18),
        Text(
          l10n.uploadChapter,
          style: TextStyle(color: palette.sub, fontSize: 14),
        ),
        const SizedBox(height: 8),
        if (_loadingChapters)
          const AppSkeleton(height: 48)
        else if (_chapters.isEmpty)
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Text(
              l10n.uploadChapterDefault,
              style: TextStyle(color: palette.text),
            ),
          )
        else
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
            child: DropdownButton<int>(
              isExpanded: true,
              value: _chapterId,
              underline: const SizedBox.shrink(),
              dropdownColor: palette.surface,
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
          style: TextStyle(color: palette.sub, fontSize: 14),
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
                onTap:
                    busy ? null : () => setState(() => _questionCount = count),
              ),
          ],
        ),
        const SizedBox(height: 18),
        Text(
          l10n.uploadDifficulty,
          style: TextStyle(color: palette.sub, fontSize: 14),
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
          AppCard(
            color: palette.tint(palette.danger),
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                BidiText(
                  _error!,
                  style: TextStyle(
                    color: palette.danger,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (_needsKey) ...<Widget>[
                  const SizedBox(height: 8),
                  AppButton(
                    l10n.uploadOpenSettings,
                    color: palette.soft,
                    foregroundColor: palette.primary,
                    onPressed: () => context.push<void>('/settings'),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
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
    final AppPalette palette = AppPalette.of(context);
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: selected ? palette.primary : palette.surface,
        shape: const StadiumBorder(),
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
                color: selected ? palette.onPrimary : palette.text,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
