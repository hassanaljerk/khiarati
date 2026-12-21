import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bidi_text.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/empty_state.dart';
import '../../domain/entities/note.dart';
import '../../l10n/app_localizations.dart';

/// The student's notes for one subject. Notes are stored in SQLite, survive
/// restarts and are included in backups.
class NotesScreen extends ConsumerWidget {
  const NotesScreen({
    super.key,
    required this.bankId,
    required this.bankTitle,
  });

  final int bankId;
  final String bankTitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AsyncValue<List<Note>> notes = ref.watch(notesProvider(bankId));
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              l10n.notesTitle,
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
      ),
      body: notes.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (Object error, StackTrace stack) => EmptyState(
          icon: LucideIcons.circleAlert,
          title: l10n.commonError,
          body: l10n.errorUnexpected,
          action: FilledButton(
            onPressed: () => ref.invalidate(notesProvider(bankId)),
            child: Text(l10n.commonRetry),
          ),
        ),
        data: (List<Note> all) {
          if (all.isEmpty) {
            return EmptyState(
              icon: LucideIcons.notebookPen,
              title: l10n.notesEmptyTitle,
              body: l10n.notesEmptyBody,
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(
              AppTheme.pagePadding,
              12,
              AppTheme.pagePadding,
              24,
            ),
            children: <Widget>[
              for (final Note note in all)
                _NoteCard(
                  note: note,
                  onTap: () => _edit(context, ref, note),
                  onDelete: () => _delete(context, ref, note),
                ),
            ],
          );
        },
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
              onPressed: () => _create(context, ref),
              child: Text(l10n.notesNew),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final _NoteDraft? draft = await showDialog<_NoteDraft>(
      context: context,
      builder: (_) => _NoteEditorDialog(
        title: l10n.notesNewTitle,
        requiredMessage: l10n.notesTitleRequired,
      ),
    );
    if (draft == null) return;
    await ref.read(studyToolsRepositoryProvider).createNote(
          Note(bankId: bankId, title: draft.title, body: draft.body),
        );
    ref.invalidate(notesProvider(bankId));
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
    ref.invalidate(notesProvider(bankId));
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
    ref.invalidate(notesProvider(bankId));
    if (context.mounted) showAppSnack(context, l10n.notesDeleted);
  }
}

class _NoteCard extends StatelessWidget {
  const _NoteCard({
    required this.note,
    required this.onTap,
    required this.onDelete,
  });

  final Note note;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 8, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    BidiText(
                      note.title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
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
                          color: scheme.onSurfaceVariant,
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
                icon: Icon(
                  LucideIcons.trash2,
                  size: 18,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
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
