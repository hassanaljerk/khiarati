import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bidi_text.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/empty_state.dart';
import '../../domain/entities/question_bank.dart';
import '../../domain/entities/term.dart';
import '../../l10n/app_localizations.dart';
import 'terms_practice_screen.dart';
import '../../ui/motion/motion.dart';

/// Bilingual terminology of one subject: add, edit, delete and launch the
/// writing practice (per-letter green/red by position).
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
    final AsyncValue<List<TermView>> termViews = bankId == null
        ? ref.watch(allTermsProvider)
        : ref.watch(termsProvider(bankId!)).whenData(
              (List<Term> list) => <TermView>[
                for (final Term term in list)
                  TermView(term: term, bankTitle: bankTitle),
              ],
            );
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              l10n.termsTitle,
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            Text(
              bankTitle,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
          ],
        ),
        actions: <Widget>[
          IconButton(
            tooltip: l10n.termNew,
            onPressed: () => _create(context, ref),
            icon: const Icon(LucideIcons.plus),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: termViews.when(
        loading: () => const AppSkeletonList(),
        error: (Object error, StackTrace stack) => EmptyState(
          icon: LucideIcons.circleAlert,
          title: l10n.commonError,
          body: l10n.errorUnexpected,
          action: FilledButton(
            onPressed: () {
              if (bankId != null) ref.invalidate(termsProvider(bankId!));
              ref.invalidate(allTermsProvider);
            },
            child: Text(l10n.commonRetry),
          ),
        ),
        data: (List<TermView> views) {
          if (views.isEmpty) {
            return EmptyState(
              icon: LucideIcons.languages,
              title: l10n.termsEmptyTitle,
              body: l10n.termsEmptyBody,
              action: FilledButton.icon(
                onPressed: () => _create(context, ref),
                icon: const Icon(LucideIcons.plus, size: 18),
                label: Text(l10n.termNew),
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(
              AppTheme.pagePadding,
              12,
              AppTheme.pagePadding,
              20,
            ),
            children: <Widget>[
              Text(
                l10n.termsCount(views.length),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
              ),
              const SizedBox(height: 10),
              for (final TermView view in views)
                _TermCard(
                  term: view.term,
                  sourceTitle: bankId == null ? view.bankTitle : '',
                  onEdit: () => _edit(context, ref, view.term),
                  onDelete: () => _delete(context, ref, view.term),
                ),
            ],
          );
        },
      ),
      bottomNavigationBar: termViews.value == null || termViews.value!.isEmpty
          ? null
          : SafeArea(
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
                    onPressed: () => _practice(
                      context,
                      <Term>[
                        for (final TermView view in termViews.value!) view.term,
                      ],
                    ),
                    child: Text(l10n.termsPractice),
                  ),
                ),
              ),
            ),
    );
  }

  Future<void> _practice(BuildContext context, List<Term> terms) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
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
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(20, 12, 8, 12),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(20),
      ),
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
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: scheme.primary,
                    ),
                  ),
                BidiText(
                  term.termAr,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                BidiText(
                  term.termEn,
                  style: TextStyle(
                    fontSize: 14,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                if (term.note.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 4),
                  BidiText(
                    term.note,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            tooltip: l10n.commonSave,
            onPressed: onEdit,
            icon: Icon(
              LucideIcons.squarePen,
              size: 18,
              color: scheme.onSurfaceVariant,
            ),
          ),
          IconButton(
            tooltip: l10n.commonDelete,
            onPressed: onDelete,
            icon: Icon(
              LucideIcons.trash2,
              size: 18,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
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
              autofocus: true,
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
