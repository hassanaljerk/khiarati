import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_page.dart';
import '../../core/widgets/app_section.dart';
import '../../core/widgets/bidi_text.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/explanation_card.dart';
import '../../domain/services/import_models.dart';
import '../../domain/services/import_validation.dart';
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
    final AppPalette palette = AppPalette.of(context);
    if (_questions.isEmpty) {
      return AppPage(
        children: <Widget>[
          AppHeader(title: l10n.reviewTitle),
          EmptyState(
            icon: LucideIcons.listX,
            title: l10n.reviewNoQuestionsTitle,
            body: l10n.reviewNoQuestionsBody,
            action: AppButton(
              l10n.commonBack,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
        ],
      );
    }
    final ParsedQuestion question = _questions[_index];

    return AppPage(
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          AppButton(
            _saving
                ? l10n.aiGenerating
                : (_index >= _questions.length - 1
                    ? l10n.reviewSave
                    : l10n.reviewAccept),
            key: const ValueKey<String>('review-accept'),
            onPressed: _saving ? null : _acceptOrSave,
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: AppButton(
                  l10n.reviewEdit,
                  color: palette.soft,
                  foregroundColor: palette.text,
                  onPressed: _saving ? null : _edit,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: AppButton(
                  l10n.reviewDelete,
                  color: palette.soft,
                  foregroundColor: palette.danger,
                  onPressed: _saving ? null : _delete,
                ),
              ),
            ],
          ),
        ],
      ),
      children: <Widget>[
        AppHeader(title: l10n.reviewTitle),
        const SizedBox(height: 4),
        Text(
          l10n.reviewLectureSubtitle(widget.lectureTitle),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: palette.sub, fontSize: 13),
        ),
        const SizedBox(height: 12),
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
            color: palette.primary,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          l10n.reviewQuestionOf(_index + 1, _questions.length),
          style: TextStyle(fontSize: 13, color: palette.sub),
        ),
        const SizedBox(height: 12),
        Container(
          constraints: const BoxConstraints(minHeight: 160),
          padding: const EdgeInsets.all(20),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: palette.qBox,
            borderRadius: BorderRadius.circular(8),
          ),
          child: BidiText(
            question.text,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w600,
              height: 1.5,
            ),
          ),
        ),
        const SizedBox(height: 16),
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
    if (!mounted || edited == null) return;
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
    final AppPalette palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        color: correct ? palette.tint(palette.success) : null,
        child: Row(
          children: <Widget>[
            Expanded(
              child: BidiText(
                text,
                style: TextStyle(
                  fontSize: 16,
                  color: palette.text,
                  fontWeight: correct ? FontWeight.w600 : FontWeight.w400,
                  height: 1.5,
                ),
              ),
            ),
            if (correct) ...<Widget>[
              const SizedBox(width: 8),
              Icon(LucideIcons.check, size: 18, color: palette.success),
              const SizedBox(width: 4),
              Text(
                correctTag,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: palette.success,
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
            final Set<String> seenOptions = <String>{};
            for (final String option in options) {
              if (!seenOptions.add(option)) {
                setState(
                  () => _error = l10n.importIssueDuplicateOption(option),
                );
                return;
              }
            }
            final String explanation = _explanation.text.trim();
            if (explanation.isEmpty) {
              setState(() => _error = l10n.reviewExplanationRequired);
              return;
            }
            final ParsedQuestion candidate = ParsedQuestion(
              externalId: widget.question.externalId,
              text: text,
              options: options,
              correctAnswerIndex: _correct.clamp(0, options.length - 1),
              explanation: explanation,
              topic: widget.question.topic,
              difficulty: widget.question.difficulty,
              sourceIndex: widget.question.sourceIndex,
            );
            final List<String> issues = ParsedQuestionValidator.errors(
              candidate,
              requireExplanation: true,
            );
            if (issues.isNotEmpty) {
              setState(
                () => _error = l10n.importIssueLimitExceeded(issues.first),
              );
              return;
            }
            Navigator.of(context).pop(candidate);
          },
          child: Text(l10n.commonSave),
        ),
      ],
    );
  }
}
