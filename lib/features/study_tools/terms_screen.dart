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
import '../../domain/entities/question_bank.dart';
import '../../domain/entities/term.dart';
import '../../l10n/app_localizations.dart';
import '../ai/ai_explain_button.dart';
import '../../ui/motion/motion.dart';
import 'terms_practice_screen.dart';

/// Bilingual terminology of one subject in the approved design.
class TermsScreen extends ConsumerWidget {
  const TermsScreen({
    super.key,
    required this.bankId,
    required this.bankTitle,
  });

  final int? bankId;
  final String bankTitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    final AsyncValue<List<TermView>> termViews = bankId == null
        ? ref.watch(allTermsProvider)
        : ref.watch(termsProvider(bankId!)).whenData(
              (List<Term> list) => <TermView>[
                for (final Term term in list)
                  TermView(term: term, bankTitle: bankTitle),
              ],
            );

    if (termViews.isLoading) {
      return Scaffold(
        backgroundColor: palette.ground,
        body: const SafeArea(child: AppSkeletonList()),
      );
    }
    if (termViews.hasError) {
      return AppPage(
        children: <Widget>[
          AppHeader(title: l10n.termsTitle),
          EmptyState(
            icon: LucideIcons.circleAlert,
            title: l10n.commonError,
            body: l10n.errorUnexpected,
            action: AppButton(
              l10n.commonRetry,
              onPressed: () {
                if (bankId != null) ref.invalidate(termsProvider(bankId!));
                ref.invalidate(allTermsProvider);
              },
            ),
          ),
        ],
      );
    }
    final List<TermView> views = termViews.requireValue;
    if (views.isEmpty) {
      return AppPage(
        children: <Widget>[
          AppHeader(
            title: l10n.termsTitle,
            actions: <Widget>[
              IconButton(
                tooltip: l10n.termNew,
                onPressed: () => _create(context, ref),
                icon: Icon(LucideIcons.plus, color: palette.text),
              ),
            ],
          ),
          const SizedBox(height: 60),
          EmptyState(
            icon: LucideIcons.languages,
            title: l10n.termsEmptyTitle,
            body: l10n.termsEmptyBody,
            action:
                AppButton(l10n.termNew, onPressed: () => _create(context, ref)),
          ),
        ],
      );
    }
    return AppPage(
      bottom: AppButton(
        l10n.termsPractice,
        onPressed: () => _practice(
          context,
          <Term>[for (final TermView view in views) view.term],
        ),
      ),
      children: <Widget>[
        AppHeader(
          title: l10n.termsTitle,
          actions: <Widget>[
            IconButton(
              tooltip: l10n.termNew,
              onPressed: () => _create(context, ref),
              icon: Icon(LucideIcons.plus, color: palette.text),
            ),
          ],
        ),
        if (bankTitle.isNotEmpty)
          Text(
            bankTitle,
            style: TextStyle(color: palette.sub, fontSize: 13),
          ),
        const SizedBox(height: 8),
        Text(
          l10n.termsCount(views.length),
          style: TextStyle(color: palette.sub, fontSize: 13),
        ),
        const SizedBox(height: 12),
        for (final TermView view in views)
          _TermCard(
            term: view.term,
            sourceTitle: bankId == null ? view.bankTitle : '',
            onEdit: () => _edit(context, ref, view.term),
            onDelete: () => _delete(context, ref, view.term),
          ),
      ],
    );
  }

  Future<void> _practice(BuildContext context, List<Term> terms) async {
    await Navigator.of(context).push<void>(
      AppPageRoute<void>(
        builder: (_) => TermsPracticeScreen(
          terms: terms,
          bankTitle: bankTitle,
        ),
      ),
    );
  }

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    int? targetBankId = bankId;
    if (targetBankId == null) {
      final List<QuestionBank> banks =
          await ref.read(bankRepositoryProvider).getAll();
      if (!context.mounted) return;
      final QuestionBank? chosen = await showDialog<QuestionBank>(
        context: context,
        builder: (BuildContext dialogContext) => SimpleDialog(
          title: Text(l10n.flashcardSourceSubject),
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
      targetBankId = chosen.id;
    }
    if (targetBankId == null || !context.mounted) return;
    final int resolvedBankId = targetBankId;
    final _TermDraft? draft = await showDialog<_TermDraft>(
      context: context,
      builder: (_) => _TermEditorDialog(
        title: l10n.termNewTitle,
        requiredMessage: l10n.termRequired,
      ),
    );
    if (draft == null) return;
    await ref.read(termRepositoryProvider).createTerm(
          Term(
            bankId: resolvedBankId,
            termAr: draft.termAr,
            termEn: draft.termEn,
            note: draft.note,
          ),
        );
    _invalidate(ref, resolvedBankId);
    if (context.mounted) showAppSnack(context, l10n.termSaved);
  }

  Future<void> _edit(BuildContext context, WidgetRef ref, Term term) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final _TermDraft? draft = await showDialog<_TermDraft>(
      context: context,
      builder: (_) => _TermEditorDialog(
        title: l10n.termEditTitle,
        requiredMessage: l10n.termRequired,
        initialAr: term.termAr,
        initialEn: term.termEn,
        initialNote: term.note,
      ),
    );
    if (draft == null || term.id == null) return;
    await ref.read(termRepositoryProvider).updateTerm(
          term.id!,
          termAr: draft.termAr,
          termEn: draft.termEn,
          note: draft.note,
        );
    _invalidate(ref, term.bankId);
    if (context.mounted) showAppSnack(context, l10n.termSaved);
  }

  void _invalidate(WidgetRef ref, int targetBankId) {
    ref.invalidate(termsProvider(targetBankId));
    ref.invalidate(allTermsProvider);
    ref.invalidate(curriculumProvider(targetBankId));
    ref.invalidate(statisticsProvider);
    ref.invalidate(statisticsForBankProvider);
    ref.invalidate(dailyReviewProvider);
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, Term term) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (term.id == null) return;
    final bool ok = await showConfirmDialog(
      context,
      title: l10n.termDeleteTitle,
      message: l10n.termDeleteBody(term.termEn),
      confirmLabel: l10n.commonDelete,
    );
    if (!ok) return;
    await ref.read(termRepositoryProvider).deleteTerm(term.id!);
    _invalidate(ref, term.bankId);
    if (context.mounted) showAppSnack(context, l10n.termDeleted);
  }
}

class _TermCard extends StatelessWidget {
  const _TermCard({
    required this.term,
    required this.sourceTitle,
    required this.onEdit,
    required this.onDelete,
  });

  final Term term;
  final String sourceTitle;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
        child: Row(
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
                    term.termAr,
                    style: TextStyle(
                      color: palette.text,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  BidiText(
                    term.termEn,
                    style: TextStyle(fontSize: 14, color: palette.sub),
                  ),
                  if (term.note.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 4),
                    BidiText(
                      term.note,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: palette.sub),
                    ),
                  ],
                  AiExplainButton(term: term),
                ],
              ),
            ),
            IconButton(
              tooltip: l10n.commonSave,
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

class _TermDraft {
  const _TermDraft(this.termAr, this.termEn, this.note);

  final String termAr;
  final String termEn;
  final String note;
}

class _TermEditorDialog extends StatefulWidget {
  const _TermEditorDialog({
    required this.title,
    required this.requiredMessage,
    this.initialAr = '',
    this.initialEn = '',
    this.initialNote = '',
  });

  final String title;
  final String requiredMessage;
  final String initialAr;
  final String initialEn;
  final String initialNote;

  @override
  State<_TermEditorDialog> createState() => _TermEditorDialogState();
}

class _TermEditorDialogState extends State<_TermEditorDialog> {
  late final TextEditingController _ar =
      TextEditingController(text: widget.initialAr);
  late final TextEditingController _en =
      TextEditingController(text: widget.initialEn);
  late final TextEditingController _note =
      TextEditingController(text: widget.initialNote);
  String? _error;

  @override
  void dispose() {
    _ar.dispose();
    _en.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            TextField(
              controller: _ar,
              textDirection: TextDirection.rtl,
              decoration: InputDecoration(labelText: l10n.termArLabel),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _en,
              textDirection: TextDirection.ltr,
              decoration: InputDecoration(labelText: l10n.termEnLabel),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _note,
              decoration: InputDecoration(labelText: l10n.termNoteLabel),
            ),
            if (_error != null) ...<Widget>[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          onPressed: () {
            final String ar = _ar.text.trim();
            final String en = _en.text.trim();
            if (ar.isEmpty || en.isEmpty) {
              setState(() => _error = widget.requiredMessage);
              return;
            }
            Navigator.of(context).pop(_TermDraft(ar, en, _note.text.trim()));
          },
          child: Text(l10n.commonSave),
        ),
      ],
    );
  }
}
