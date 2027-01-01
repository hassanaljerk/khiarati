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
import '../../domain/entities/ai_question_type.dart';
import '../../domain/entities/question.dart';
import '../../domain/entities/question_difficulty.dart';
import '../../domain/entities/question_type.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';
import '../ai/ai_explain_button.dart';
import 'answer_practice_screen.dart';

/// Collection manager + practice entry for answer-based generated banks in the
/// approved design.
class AnswerBankScreen extends ConsumerStatefulWidget {
  const AnswerBankScreen({
    super.key,
    required this.bankId,
    required this.bankTitle,
    this.initialType,
  });

  final int bankId;
  final String bankTitle;
  final AiQuestionType? initialType;

  @override
  ConsumerState<AnswerBankScreen> createState() => _AnswerBankScreenState();
}

class _AnswerBankScreenState extends ConsumerState<AnswerBankScreen> {
  bool _loading = true;
  List<Question> _questions = const <Question>[];
  AiQuestionType _type = AiQuestionType.fillBlank;

  @override
  void initState() {
    super.initState();
    if (widget.initialType != null) _type = widget.initialType!;
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final List<Question> rows =
        await ref.read(questionRepositoryProvider).getByBank(widget.bankId);
    if (!mounted) return;
    setState(() {
      _questions = rows;
      _loading = false;
      if (rows.isNotEmpty) _type = _aiTypeOf(rows.first.type, _type);
    });
  }

  AiQuestionType _aiTypeOf(QuestionType type, AiQuestionType fallback) {
    for (final AiQuestionType t in AiQuestionType.values) {
      if (t.storedType == type) return t;
    }
    return fallback;
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    if (_loading) {
      return Scaffold(
        backgroundColor: palette.ground,
        body: const SafeArea(child: AppSkeletonList()),
      );
    }
    return AppPage(
      bottom: AppButton(
        l10n.answerAddQuestion,
        onPressed: () => _edit(context, null),
      ),
      children: <Widget>[
        AppHeader(title: widget.bankTitle),
        const SizedBox(height: 12),
        if (_questions.isEmpty)
          EmptyState(
            icon: LucideIcons.fileQuestion,
            title: l10n.answerEmptyTitle,
            body: l10n.answerEmptyBody,
            action: AppButton(
              l10n.answerAddQuestion,
              onPressed: () => _edit(context, null),
            ),
          )
        else ...<Widget>[
          AppButton(
            l10n.answerPracticeTitle,
            onPressed: () => _practice(context),
          ),
          const SizedBox(height: 16),
          for (int i = 0; i < _questions.length; i++)
            _questionCard(context, _questions[i], i, l10n, palette),
        ],
      ],
    );
  }

  Widget _questionCard(
    BuildContext context,
    Question q,
    int index,
    AppLocalizations l10n,
    AppPalette palette,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    l10n.browseQuestionNumber(index + 1),
                    style: TextStyle(fontSize: 12, color: palette.sub),
                  ),
                ),
                IconButton(
                  tooltip: l10n.answerEditQuestion,
                  onPressed: () => _edit(context, q),
                  icon: Icon(LucideIcons.pencil, size: 18, color: palette.sub),
                ),
                IconButton(
                  tooltip: l10n.commonDelete,
                  onPressed: () => _delete(context, q),
                  icon: Icon(
                    LucideIcons.trash2,
                    size: 18,
                    color: palette.danger,
                  ),
                ),
              ],
            ),
            BidiText(
              q.text,
              style: TextStyle(
                color: palette.text,
                fontWeight: FontWeight.w700,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              q.answerText,
              style: TextStyle(
                color: palette.success,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (q.acceptedAnswers.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  q.acceptedAnswers.join(' · '),
                  style: TextStyle(fontSize: 12, color: palette.sub),
                ),
              ),
            if (q.explanation.isNotEmpty)
              ExplanationCard(
                text: q.explanation,
                margin: const EdgeInsets.only(top: 8),
              ),
            AiExplainButton(question: q),
          ],
        ),
      ),
    );
  }

  void _practice(BuildContext context) {
    Navigator.of(context).push<void>(
      AppPageRoute<void>(
        builder: (_) => AnswerPracticeScreen(
          bankId: widget.bankId,
          bankTitle: widget.bankTitle,
        ),
      ),
    );
  }

  Future<void> _delete(BuildContext context, Question q) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool confirmed = await showConfirmDialog(
      context,
      title: l10n.answerDeleteTitle,
      message: l10n.answerDeleteBody,
      confirmLabel: l10n.commonDelete,
    );
    if (!confirmed || q.id == null) return;
    await ref
        .read(questionRepositoryProvider)
        .softDeleteInBank(widget.bankId, <int>[q.id!]);
    await _load();
  }

  Future<void> _edit(BuildContext context, Question? existing) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextEditingController text =
        TextEditingController(text: existing?.text ?? '');
    final TextEditingController answer =
        TextEditingController(text: existing?.answerText ?? '');
    final TextEditingController accepted = TextEditingController(
      text: existing?.acceptedAnswers.join(', ') ?? '',
    );
    final TextEditingController explanation =
        TextEditingController(text: existing?.explanation ?? '');
    final Question? result = await showDialog<Question>(
      context: context,
      builder: (BuildContext dialogContext) {
        String? error;
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setDialogState) {
            return AlertDialog(
              title: Text(
                existing == null
                    ? l10n.answerAddQuestion
                    : l10n.answerEditQuestion,
              ),
              content: SizedBox(
                width: 480,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      TextField(
                        controller: text,
                        minLines: 2,
                        maxLines: 4,
                        decoration: InputDecoration(
                          labelText: l10n.answerQuestionLabel,
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: answer,
                        minLines: 1,
                        maxLines: 3,
                        decoration: InputDecoration(
                          labelText: l10n.answerCorrectLabel,
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: accepted,
                        decoration: InputDecoration(
                          labelText: l10n.answerAcceptedLabel,
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: explanation,
                        minLines: 2,
                        maxLines: 4,
                        decoration: InputDecoration(
                          labelText: l10n.answerExplanationLabel,
                        ),
                      ),
                      if (error != null) ...<Widget>[
                        const SizedBox(height: 8),
                        Text(
                          error!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: Text(l10n.commonCancel),
                ),
                FilledButton(
                  onPressed: () {
                    if (text.text.trim().isEmpty ||
                        answer.text.trim().isEmpty) {
                      setDialogState(() => error = l10n.answerRequiredError);
                      return;
                    }
                    final List<String> alternatives = accepted.text
                        .split(',')
                        .map((String s) => s.trim())
                        .where((String s) => s.isNotEmpty)
                        .toList(growable: false);
                    Navigator.of(dialogContext).pop(
                      Question(
                        id: existing?.id,
                        bankId: widget.bankId,
                        externalId: existing?.externalId ??
                            'manual-${DateTime.now().microsecondsSinceEpoch}',
                        text: text.text.trim(),
                        answerText: answer.text.trim(),
                        acceptedAnswers: alternatives,
                        explanation: explanation.text.trim(),
                        type: _type.storedType,
                        difficulty: QuestionDifficulty.unspecified,
                      ),
                    );
                  },
                  child: Text(l10n.commonSave),
                ),
              ],
            );
          },
        );
      },
    );
    if (result == null) return;
    final repo = ref.read(questionRepositoryProvider);
    if (existing?.id == null) {
      await repo.insert(result);
    } else {
      await repo.updateContent(result);
    }
    await _load();
  }
}
