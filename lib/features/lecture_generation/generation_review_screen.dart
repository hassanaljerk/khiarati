import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bidi_text.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/explanation_card.dart';
import '../../domain/services/import_models.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';

/// Review-before-saving for AI-generated questions: the student walks through
/// each question, edits or deletes it, and only accepted questions are saved
/// as a new lecture inside the subject.
class GenerationReviewScreen extends ConsumerStatefulWidget {
  const GenerationReviewScreen({
    super.key,
    required this.bankId,
    required this.bankTitle,
    required this.chapterId,
    required this.lectureTitle,
    required this.providerLabel,
    required this.difficultyLabel,
    required this.preview,
  });

  final int bankId;
  final String bankTitle;
  final int? chapterId;
  final String lectureTitle;
  final String providerLabel;
  final String difficultyLabel;
  final ImportPreview preview;

  @override
  ConsumerState<GenerationReviewScreen> createState() =>
      _GenerationReviewScreenState();
}

class _GenerationReviewScreenState
    extends ConsumerState<GenerationReviewScreen> {
  late final List<ParsedQuestion> _questions =
      List<ParsedQuestion>.of(widget.preview.validQuestions);
  int _index = 0;
  bool _saving = false;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (_questions.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.reviewTitle)),
        body: EmptyState(
          icon: LucideIcons.listX,
          title: l10n.reviewNoQuestionsTitle,
          body: l10n.reviewNoQuestionsBody,
          action: OutlinedButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.commonBack),
          ),
        ),
      );
    }
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final ParsedQuestion question = _questions[_index];
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 74,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Text(
              l10n.reviewTitle,
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            Text(
              l10n.reviewLectureSubtitle(widget.lectureTitle),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
          ],
        ),
      ),
      body: Column(
        children: <Widget>[
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppTheme.pagePadding,
                8,
                AppTheme.pagePadding,
                16,
              ),
              children: <Widget>[
                Text(
                  l10n.reviewProviderLine(
                    widget.providerLabel,
                    _questions.length,
                    widget.difficultyLabel,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: scheme.primary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.reviewQuestionOf(_index + 1, _questions.length),
                  style: TextStyle(
                    fontSize: 14,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  constraints: const BoxConstraints(minHeight: 150),
                  padding: const EdgeInsets.all(20),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF22424F) : AppTheme.ink,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: BidiText(
                    question.text,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      height: 1.4,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                for (int i = 0; i < question.options.length; i++)
                  _ReviewOption(
                    text: question.options[i],
                    correct: i == question.correctAnswerIndex,
                    correctTag: l10n.reviewCorrectTag,
                  ),
                if (question.explanation.isNotEmpty)
                  Reveal(
                    child: ExplanationCard(
                      text: question.explanation,
                      margin: const EdgeInsets.only(top: 4),
                    ),
                  ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppTheme.pagePadding,
                8,
                AppTheme.pagePadding,
                12,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  FilledButton(
                    key: const ValueKey<String>('review-accept'),
                    onPressed: _saving ? null : _acceptOrSave,
                    child: _saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(
                            _index >= _questions.length - 1
                                ? l10n.reviewSave
                                : l10n.reviewAccept,
                          ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: TextButton(
                          onPressed: _saving ? null : _edit,
                          style: TextButton.styleFrom(
                            backgroundColor: scheme.surface,
                            foregroundColor: scheme.onSurface,
                            minimumSize: const Size(64, 52),
                          ),
                          child: Text(l10n.reviewEdit),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextButton(
                          onPressed: _saving ? null : _delete,
                          style: TextButton.styleFrom(
                            backgroundColor: scheme.surface,
                            foregroundColor: AppTheme.danger,
                            minimumSize: const Size(64, 52),
                          ),
                          child: Text(l10n.reviewDelete),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _acceptOrSave() {
    if (_index < _questions.length - 1) {
      setState(() => _index++);
      return;
    }
    _save();
  }

  void _delete() {
    setState(() {
      _questions.removeAt(_index);
      if (_index >= _questions.length && _questions.isNotEmpty) {
        _index = _questions.length - 1;
      }
    });
  }

  Future<void> _edit() async {
    final ParsedQuestion? edited = await showDialog<ParsedQuestion>(
      context: context,
      builder: (_) => _QuestionEditDialog(question: _questions[_index]),
    );
    if (edited == null) return;
    setState(() => _questions[_index] = edited);
  }

  Future<void> _save() async {
    if (_saving || _questions.isEmpty) return;
    final AppLocalizations l10n = AppLocalizations.of(context);
    setState(() => _saving = true);
    try {
      await ref.read(importServiceProvider).saveGeneratedLecture(
            bankId: widget.bankId,
            chapterId: widget.chapterId,
            defaultChapterTitle: l10n.chapterDefault,
            lectureTitle: widget.lectureTitle,
            questions: _questions,
          );
      ref.invalidate(curriculumProvider(widget.bankId));
      ref.invalidate(studyPlanProvider(widget.bankId));
      ref.invalidate(bankByIdProvider(widget.bankId));
      ref.invalidate(banksControllerProvider);
      ref.invalidate(statisticsProvider);
      ref.invalidate(statisticsForBankProvider);
      ref.invalidate(dailyReviewProvider);
      if (!mounted) return;
      showAppSnack(context, l10n.reviewSaved(_questions.length));
      Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      showAppSnack(context, l10n.reviewSaveFailed);
    }
  }
}

class _ReviewOption extends StatelessWidget {
  const _ReviewOption({
    required this.text,
    required this.correct,
    required this.correctTag,
  });

  final String text;
  final bool correct;
  final String correctTag;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        decoration: ShapeDecoration(
          color: correct
              ? Color.alphaBlend(
                  AppTheme.success.withValues(alpha: 0.18),
                  scheme.surface,
                )
              : scheme.surface,
          shape: const StadiumBorder(),
          shadows: AppTheme.floatingShadow,
        ),
        child: Row(
          children: <Widget>[
            Expanded(
              child: BidiText(
                text,
                style: TextStyle(
                  fontSize: 15,
                  color: scheme.onSurface,
                  fontWeight: correct ? FontWeight.w700 : FontWeight.w400,
                ),
              ),
            ),
            if (correct) ...<Widget>[
              const SizedBox(width: 8),
              const Icon(
                LucideIcons.check,
                size: 16,
                color: AppTheme.success,
              ),
              const SizedBox(width: 4),
              Text(
                correctTag,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.success,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _QuestionEditDialog extends StatefulWidget {
  const _QuestionEditDialog({required this.question});

  final ParsedQuestion question;

  @override
  State<_QuestionEditDialog> createState() => _QuestionEditDialogState();
}

class _QuestionEditDialogState extends State<_QuestionEditDialog> {
  late final TextEditingController _text =
      TextEditingController(text: widget.question.text);
  late final TextEditingController _explanation =
      TextEditingController(text: widget.question.explanation);
  late final List<TextEditingController> _options = <TextEditingController>[
    for (final String option in widget.question.options)
      TextEditingController(text: option),
  ];
  late int _correct = widget.question.correctAnswerIndex;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    _explanation.dispose();
    for (final TextEditingController controller in _options) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: Text(l10n.reviewEditTitle),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              TextField(
                key: const ValueKey<String>('review-edit-text'),
                controller: _text,
                minLines: 2,
                maxLines: 4,
                decoration: InputDecoration(
                  labelText: l10n.reviewQuestionTextLabel,
                ),
              ),
              const SizedBox(height: 12),
              for (int i = 0; i < _options.length; i++) ...<Widget>[
                TextField(
                  key: ValueKey<String>('review-edit-option-$i'),
                  controller: _options[i],
                  decoration: InputDecoration(
                    labelText: l10n.reviewOptionLabel(i + 1),
                  ),
                ),
                const SizedBox(height: 8),
              ],
              Text(
                l10n.reviewCorrectLabel,
                style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
              ),
              const SizedBox(height: 4),
              DropdownButton<int>(
                isExpanded: true,
                value: _correct < _options.length ? _correct : 0,
                underline: const SizedBox.shrink(),
                items: <DropdownMenuItem<int>>[
                  for (int i = 0; i < _options.length; i++)
                    DropdownMenuItem<int>(
                      value: i,
                      child: Text(
                        l10n.reviewOptionLabel(i + 1),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (int? value) {
                  if (value != null) setState(() => _correct = value);
                },
              ),
              const SizedBox(height: 12),
              TextField(
                key: const ValueKey<String>('review-edit-explanation'),
                controller: _explanation,
                minLines: 2,
                maxLines: 5,
                decoration: InputDecoration(
                  labelText: l10n.reviewExplanationLabel,
                ),
              ),
              if (_error != null) ...<Widget>[
                const SizedBox(height: 10),
                Text(
                  _error!,
                  style: TextStyle(color: scheme.error),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          onPressed: () {
            final String text = _text.text.trim();
            if (text.isEmpty) {
              setState(() => _error = l10n.reviewTextRequired);
              return;
            }
            final List<String> options = <String>[
              for (final TextEditingController c in _options) c.text.trim(),
            ];
            if (options.length < 2 || options.any((String o) => o.isEmpty)) {
              setState(() => _error = l10n.reviewOptionsRequired);
              return;
            }
            final String explanation = _explanation.text.trim();
            if (explanation.isEmpty) {
              setState(() => _error = l10n.reviewExplanationRequired);
              return;
            }
            Navigator.of(context).pop(
              ParsedQuestion(
                externalId: widget.question.externalId,
                text: text,
                options: options,
                correctAnswerIndex: _correct.clamp(0, options.length - 1),
                explanation: explanation,
                topic: widget.question.topic,
                difficulty: widget.question.difficulty,
                sourceIndex: widget.question.sourceIndex,
              ),
            );
          },
          child: Text(l10n.commonSave),
        ),
      ],
    );
  }
}
