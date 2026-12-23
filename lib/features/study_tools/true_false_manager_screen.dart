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
import '../../domain/entities/question.dart';
import '../../domain/entities/question_bank.dart';
import '../../domain/entities/question_type.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';
import 'true_false_screen.dart';

/// Manage the distinct True/False question type of a subject in the approved
/// design: create, edit, soft-delete and start practice.
class TrueFalseManagerScreen extends ConsumerStatefulWidget {
  const TrueFalseManagerScreen({
    super.key,
    required this.bankId,
    required this.bankTitle,
  });

  final int? bankId;
  final String bankTitle;

  @override
  ConsumerState<TrueFalseManagerScreen> createState() =>
      _TrueFalseManagerScreenState();
}

class _TrueFalseManagerScreenState
    extends ConsumerState<TrueFalseManagerScreen> {
  bool _loading = true;
  List<Question> _items = const <Question>[];
  Map<int, String> _bankTitles = const <int, String>{};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final List<Question> items =
          await loadTrueFalseQuestions(ref, widget.bankId);
      final List<QuestionBank> banks =
          await ref.read(bankRepositoryProvider).getAll();
      if (!mounted) return;
      setState(() {
        _items = items;
        _bankTitles = <int, String>{
          for (final QuestionBank bank in banks)
            if (bank.id != null) bank.id!: bank.title,
        };
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
      });
      showAppSnack(context, AppLocalizations.of(context).errorUnexpected);
    }
  }

  void _invalidateAll() {
    final int? bankId = widget.bankId;
    if (bankId != null) {
      ref.invalidate(studyPlanProvider(bankId));
      ref.invalidate(curriculumProvider(bankId));
    }
    ref.invalidate(banksControllerProvider);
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
        body: const SafeArea(child: AppSkeletonList()),
      );
    }
    return AppPage(
      bottom: _items.isEmpty
          ? null
          : AppButton(
              l10n.tfStart,
              onPressed: () async {
                await Navigator.of(context).push<void>(
                  AppPageRoute<void>(
                    builder: (_) => TrueFalseScreen(
                      bankId: widget.bankId,
                      bankTitle: widget.bankTitle,
                    ),
                  ),
                );
                _load();
                _invalidateAll();
              },
            ),
      children: <Widget>[
        AppHeader(
          title: l10n.tfManagerTitle,
          actions: <Widget>[
            IconButton(
              tooltip: l10n.tfAdd,
              onPressed: _add,
              icon: Icon(LucideIcons.plus, color: palette.text),
            ),
          ],
        ),
        if (widget.bankTitle.isNotEmpty)
          Text(
            widget.bankTitle,
            style: TextStyle(color: palette.sub, fontSize: 13),
          ),
        const SizedBox(height: 16),
        if (_items.isEmpty)
          SizedBox(
            height: 240,
            child: EmptyState(
              icon: LucideIcons.circleCheck,
              title: l10n.tfEmptyTitle,
              body: l10n.tfEmptyBody,
              action: AppButton(l10n.tfAdd, onPressed: _add),
            ),
          )
        else
          for (final Question question in _items)
            _TrueFalseCard(
              question: question,
              sourceTitle: widget.bankId == null
                  ? (_bankTitles[question.bankId] ?? '')
                  : '',
              onEdit: () => _edit(question),
              onDelete: () => _delete(question),
            ),
      ],
    );
  }

  Future<void> _add() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    int? bankId = widget.bankId;
    if (bankId == null) {
      final List<QuestionBank> banks =
          await ref.read(bankRepositoryProvider).getAll();
      if (!mounted) return;
      final QuestionBank? chosen = await showDialog<QuestionBank>(
        context: context,
        builder: (BuildContext dialogContext) => SimpleDialog(
          title: Text(l10n.tfSourceSubject),
          children: <Widget>[
            for (final QuestionBank bank in banks)
              if (bank.id != null)
                SimpleDialogOption(
                  onPressed: () => Navigator.of(dialogContext).pop(bank),
                  child: Text(bank.title),
                ),
          ],
        ),
      );
      if (chosen == null) return;
      bankId = chosen.id;
    }
    if (bankId == null || !mounted) return;
    final int resolvedBankId = bankId;
    final _TfDraft? draft = await showDialog<_TfDraft>(
      context: context,
      builder: (_) => _TrueFalseEditorDialog(
        title: l10n.tfNew,
        requiredMessage: l10n.tfStatementRequired,
        explanationRequired: l10n.reviewExplanationRequired,
      ),
    );
    if (draft == null) return;
    await ref.read(questionRepositoryProvider).insert(
          _buildTrueFalseQuestion(
            bankId: resolvedBankId,
            externalId: 'tf-${DateTime.now().microsecondsSinceEpoch}',
            draft: draft,
          ),
        );
    _invalidateAll();
    if (!mounted) return;
    showAppSnack(context, l10n.tfSaved);
    await _load();
  }

  Future<void> _edit(Question question) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (question.id == null) return;
    final _TfDraft? draft = await showDialog<_TfDraft>(
      context: context,
      builder: (_) => _TrueFalseEditorDialog(
        title: l10n.tfEditTitle,
        requiredMessage: l10n.tfStatementRequired,
        explanationRequired: l10n.reviewExplanationRequired,
        initial: _TfDraft(
          question.text,
          question.correctAnswerIndex == 0,
          question.explanation,
        ),
      ),
    );
    if (draft == null) return;
    final Question updated = _buildTrueFalseQuestion(
      bankId: question.bankId,
      externalId: question.externalId,
      draft: draft,
    ).copyWith(id: question.id);
    await ref.read(questionRepositoryProvider).updateContent(updated);
    _invalidateAll();
    if (!mounted) return;
    showAppSnack(context, l10n.tfSaved);
    await _load();
  }

  Future<void> _delete(Question question) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final int? id = question.id;
    if (id == null) return;
    final bool ok = await showConfirmDialog(
      context,
      title: l10n.tfDeleteTitle,
      message: l10n.tfDeleteBody,
      confirmLabel: l10n.commonDelete,
    );
    if (!ok) return;
    await ref
        .read(questionRepositoryProvider)
        .softDeleteInBank(question.bankId, <int>[id]);
    _invalidateAll();
    if (!mounted) return;
    showAppSnack(context, l10n.tfDeleted);
    await _load();
  }
}

class _TrueFalseCard extends StatelessWidget {
  const _TrueFalseCard({
    required this.question,
    required this.sourceTitle,
    required this.onEdit,
    required this.onDelete,
  });

  final Question question;
  final String sourceTitle;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    final bool isTrue = question.correctAnswerIndex == 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  if (sourceTitle.isNotEmpty)
                    Text(
                      sourceTitle,
                      style: TextStyle(
                        color: palette.primary,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  BidiText(
                    question.text,
                    style: TextStyle(
                      color: palette.text,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    isTrue ? l10n.tfTrue : l10n.tfFalse,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: isTrue ? palette.success : palette.danger,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: l10n.reviewEdit,
              onPressed: onEdit,
              icon: Icon(LucideIcons.squarePen, size: 18, color: palette.sub),
            ),
            IconButton(
              tooltip: l10n.commonDelete,
              onPressed: onDelete,
              icon: Icon(LucideIcons.trash2, size: 18, color: palette.sub),
            ),
          ],
        ),
      ),
    );
  }
}

/// Builds a canonical True/False question row.
Question _buildTrueFalseQuestion({
  required int bankId,
  required String externalId,
  required _TfDraft draft,
}) {
  return Question(
    bankId: bankId,
    externalId: externalId,
    text: draft.statement.trim(),
    options: const <QuestionOption>[
      QuestionOption(position: 0, text: 'True'),
      QuestionOption(position: 1, text: 'False'),
    ],
    correctAnswerIndex: draft.isTrue ? 0 : 1,
    explanation: draft.explanation.trim(),
    type: QuestionType.trueFalse,
  );
}

class _TfDraft {
  const _TfDraft(this.statement, this.isTrue, this.explanation);

  final String statement;
  final bool isTrue;
  final String explanation;
}

class _TrueFalseEditorDialog extends StatefulWidget {
  const _TrueFalseEditorDialog({
    required this.title,
    required this.requiredMessage,
    required this.explanationRequired,
    this.initial,
  });

  final String title;
  final String requiredMessage;
  final String explanationRequired;
  final _TfDraft? initial;

  @override
  State<_TrueFalseEditorDialog> createState() => _TrueFalseEditorDialogState();
}

class _TrueFalseEditorDialogState extends State<_TrueFalseEditorDialog> {
  late final TextEditingController _statement =
      TextEditingController(text: widget.initial?.statement ?? '');
  late final TextEditingController _explanation =
      TextEditingController(text: widget.initial?.explanation ?? '');
  late bool _isTrue = widget.initial?.isTrue ?? true;
  String? _error;

  @override
  void dispose() {
    _statement.dispose();
    _explanation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              TextField(
                key: const ValueKey<String>('tf-edit-statement'),
                controller: _statement,
                autofocus: true,
                minLines: 2,
                maxLines: 4,
                decoration: InputDecoration(
                  labelText: l10n.tfStatementLabel,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                l10n.tfCorrectAnswerLabel,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: <Widget>[
                  Expanded(
                    child: ChoiceChip(
                      label: Text(l10n.tfTrue),
                      selected: _isTrue,
                      onSelected: (_) => setState(() => _isTrue = true),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ChoiceChip(
                      label: Text(l10n.tfFalse),
                      selected: !_isTrue,
                      onSelected: (_) => setState(() => _isTrue = false),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                key: const ValueKey<String>('tf-edit-explanation'),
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
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          onPressed: () {
            final String statement = _statement.text.trim();
            if (statement.isEmpty) {
              setState(() => _error = widget.requiredMessage);
              return;
            }
            final String explanation = _explanation.text.trim();
            if (explanation.isEmpty) {
              setState(() => _error = widget.explanationRequired);
              return;
            }
            Navigator.of(context).pop(
              _TfDraft(statement, _isTrue, explanation),
            );
          },
          child: Text(l10n.commonSave),
        ),
      ],
    );
  }
}
