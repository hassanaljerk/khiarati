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
import '../../domain/entities/note.dart';
import '../../domain/entities/question_bank.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';

class _NoteEntry {
  const _NoteEntry(this.note, this.bankTitle);

  final Note note;
  final String bankTitle;
}

/// The student's notes for one subject or All Subjects in the approved design.
class NotesScreen extends ConsumerWidget {
  const NotesScreen({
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
    final AsyncValue<List<NoteView>> all = bankId == null
        ? ref.watch(allNotesProvider)
        : ref.watch(notesProvider(bankId!)).whenData(
              (List<Note> notes) => <NoteView>[
                for (final Note note in notes)
                  NoteView(note: note, bankTitle: bankTitle),
              ],
            );

    if (all.isLoading) {
      return Scaffold(
        backgroundColor: palette.ground,
        body: const SafeArea(child: AppSkeletonList()),
      );
    }
    if (all.hasError) {
      return AppPage(
        children: <Widget>[
          AppHeader(title: l10n.notesTitle),
          EmptyState(
            icon: LucideIcons.circleAlert,
            title: l10n.commonError,
            body: l10n.errorUnexpected,
            action: AppButton(
              l10n.commonRetry,
              onPressed: () => _invalidateAll(ref),
            ),
          ),
        ],
      );
    }
    final List<NoteView> views = all.requireValue;
    final List<_NoteEntry> entries = <_NoteEntry>[
      for (final NoteView view in views)
        _NoteEntry(view.note, bankId == null ? view.bankTitle : ''),
    ];
    return AppPage(
      bottom: AppButton(
        l10n.notesNew,
        onPressed: () => _create(context, ref),
      ),
      children: <Widget>[
        AppHeader(title: l10n.notesTitle),
        if (bankTitle.isNotEmpty)
          Text(
            bankTitle,
            style: TextStyle(color: palette.sub, fontSize: 13),
          ),
        const SizedBox(height: 16),
        if (entries.isEmpty)
          SizedBox(
            height: 260,
            child: EmptyState(
              icon: LucideIcons.notebookPen,
              title: l10n.notesEmptyTitle,
              body: l10n.notesEmptyBody,
            ),
          )
        else
          for (final _NoteEntry entry in entries)
            _NoteCard(
              note: entry.note,
              sourceTitle: entry.bankTitle,
              onTap: () => _edit(context, ref, entry.note),
              onDelete: () => _delete(context, ref, entry.note),
            ),
      ],
    );
  }

  void _invalidateAll(WidgetRef ref) {
    final int? id = bankId;
    if (id != null) ref.invalidate(notesProvider(id));
    ref.invalidate(allNotesProvider);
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
    final _NoteDraft? draft = await showDialog<_NoteDraft>(
      context: context,
      builder: (_) => _NoteEditorDialog(
        title: l10n.notesNewTitle,
        requiredMessage: l10n.notesTitleRequired,
      ),
    );
    if (draft == null) return;
    await ref.read(studyToolsRepositoryProvider).createNote(
          Note(
            bankId: resolvedBankId,
            title: draft.title,
            body: draft.body,
          ),
        );
    _invalidateAll(ref);
    if (context.mounted) showAppSnack(context, l10n.notesSaved);
  }

  Future<void> _edit(BuildContext context, WidgetRef ref, Note note) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final _NoteDraft? draft = await showDialog<_NoteDraft>(
      context: context,
      builder: (_) => _NoteEditorDialog(
        title: l10n.notesEditTitle,
        requiredMessage: l10n.notesTitleRequired,
        initialTitle: note.title,
        initialBody: note.body,
      ),
    );
    if (draft == null || note.id == null) return;
    await ref.read(studyToolsRepositoryProvider).updateNote(
          note.id!,
          title: draft.title,
          body: draft.body,
        );
    _invalidateAll(ref);
    if (context.mounted) showAppSnack(context, l10n.notesSaved);
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, Note note) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (note.id == null) return;
    final bool ok = await showConfirmDialog(
      context,
      title: l10n.notesDeleteTitle,
      message: l10n.notesDeleteBody(note.title),
      confirmLabel: l10n.commonDelete,
    );
    if (!ok) return;
    await ref.read(studyToolsRepositoryProvider).deleteNote(note.id!);
    _invalidateAll(ref);
    if (context.mounted) showAppSnack(context, l10n.notesDeleted);
  }
}

class _NoteCard extends StatelessWidget {
  const _NoteCard({
    required this.note,
    required this.sourceTitle,
    required this.onTap,
    required this.onDelete,
  });

  final Note note;
  final String sourceTitle;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
        onTap: onTap,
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
                    note.title,
                    style: TextStyle(
                      color: palette.text,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (note.body.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 4),
                    BidiText(
                      note.body,
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        color: palette.sub,
                        height: 1.5,
                      ),
                    ),
                  ],
                ],
              ),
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

class _NoteDraft {
  const _NoteDraft(this.title, this.body);

  final String title;
  final String body;
}

class _NoteEditorDialog extends StatefulWidget {
  const _NoteEditorDialog({
    required this.title,
    required this.requiredMessage,
    this.initialTitle = '',
    this.initialBody = '',
  });

  final String title;
  final String requiredMessage;
  final String initialTitle;
  final String initialBody;

  @override
  State<_NoteEditorDialog> createState() => _NoteEditorDialogState();
}

class _NoteEditorDialogState extends State<_NoteEditorDialog> {
  late final TextEditingController _title =
      TextEditingController(text: widget.initialTitle);
  late final TextEditingController _body =
      TextEditingController(text: widget.initialBody);
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          TextField(
            controller: _title,
            autofocus: true,
            decoration: InputDecoration(
              labelText: l10n.notesTitleLabel,
              errorText: _error,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _body,
            minLines: 3,
            maxLines: 6,
            decoration: InputDecoration(labelText: l10n.notesBodyLabel),
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          onPressed: () {
            final String title = _title.text.trim();
            if (title.isEmpty) {
              setState(() => _error = widget.requiredMessage);
              return;
            }
            Navigator.of(context).pop(_NoteDraft(title, _body.text.trim()));
          },
          child: Text(l10n.commonSave),
        ),
      ],
    );
  }
}
