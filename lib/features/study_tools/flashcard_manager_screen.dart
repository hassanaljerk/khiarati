import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bidi_text.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/empty_state.dart';
import '../../domain/entities/flashcard.dart';
import '../../domain/entities/question_bank.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';

/// Manage student-created flashcards of one subject (or all subjects).
class FlashcardManagerScreen extends ConsumerStatefulWidget {
  const FlashcardManagerScreen({
    super.key,
    required this.bankId,
    required this.bankTitle,
  });

  final int? bankId;
  final String bankTitle;

  @override
  ConsumerState<FlashcardManagerScreen> createState() =>
      _FlashcardManagerScreenState();
}

class _FlashcardManagerScreenState
    extends ConsumerState<FlashcardManagerScreen> {
  bool _loading = true;
  List<FlashcardView> _cards = const <FlashcardView>[];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final List<FlashcardView> cards =
          await ref.read(customFlashcardsProvider(widget.bankId).future);
      if (!mounted) return;
      setState(() {
        _cards = cards;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
      showAppSnack(context, AppLocalizations.of(context).errorUnexpected);
    }
  }

  void _invalidate() {
    ref.invalidate(customFlashcardsProvider(widget.bankId));
    ref.invalidate(customFlashcardsProvider(null));
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.flashcardsCustomTitle),
        actions: <Widget>[
          IconButton(
            tooltip: l10n.flashcardAdd,
            onPressed: _loading ? null : _add,
            icon: const Icon(LucideIcons.plus),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _cards.isEmpty
              ? EmptyState(
                  icon: LucideIcons.layers,
                  title: l10n.flashcardsCustomEmpty,
                  body: l10n.flashcardsCustomEmptyBody,
                  action: FilledButton.icon(
                    onPressed: _add,
                    icon: const Icon(LucideIcons.plus, size: 18),
                    label: Text(l10n.flashcardAdd),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(
                    AppTheme.pagePadding,
                    12,
                    AppTheme.pagePadding,
                    24,
                  ),
                  children: <Widget>[
                    for (final FlashcardView view in _cards)
                      Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.fromLTRB(20, 12, 8, 12),
                        decoration: BoxDecoration(
                          color: scheme.surface,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  if (widget.bankId == null)
                                    Text(
                                      view.bankTitle,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: scheme.primary,
                                      ),
                                    ),
                                  BidiText(
                                    view.flashcard.front,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  BidiText(
                                    view.flashcard.back,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    l10n.flashcardStatsLine(
                                      view.stats?.knownCount ?? 0,
                                      view.stats?.unknownCount ?? 0,
                                    ),
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall
                                        ?.copyWith(
                                          color: scheme.onSurfaceVariant,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: l10n.reviewEdit,
                              onPressed: () => _edit(view.flashcard),
                              icon: Icon(
                                LucideIcons.squarePen,
                                size: 18,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                            IconButton(
                              tooltip: l10n.commonDelete,
                              onPressed: () => _delete(view.flashcard),
                              icon: Icon(
                                LucideIcons.trash2,
                                size: 18,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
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
      bankId = chosen.id;
    }
    if (bankId == null || !mounted) return;
    final int resolvedBankId = bankId;
    final _CardDraft? draft = await showDialog<_CardDraft>(
      context: context,
      builder: (_) => _FlashcardDialog(
        title: l10n.flashcardAdd,
        frontRequired: l10n.flashcardFrontRequired,
        backRequired: l10n.flashcardBackRequired,
      ),
    );
    if (draft == null) return;
    await ref.read(flashcardRepositoryProvider).createCard(
          Flashcard(
            bankId: resolvedBankId,
            front: draft.front,
            back: draft.back,
            explanation: draft.explanation,
          ),
        );
    _invalidate();
    if (!mounted) return;
    showAppSnack(context, l10n.flashcardSaved);
    await _load();
  }

  Future<void> _edit(Flashcard card) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (card.id == null) return;
    final _CardDraft? draft = await showDialog<_CardDraft>(
      context: context,
      builder: (_) => _FlashcardDialog(
        title: l10n.flashcardEditTitle,
        frontRequired: l10n.flashcardFrontRequired,
        backRequired: l10n.flashcardBackRequired,
        initial: _CardDraft(card.front, card.back, card.explanation),
      ),
    );
    if (draft == null) return;
    await ref.read(flashcardRepositoryProvider).updateCard(
          card.id!,
          front: draft.front,
          back: draft.back,
          explanation: draft.explanation,
        );
    _invalidate();
    if (!mounted) return;
    showAppSnack(context, l10n.flashcardSaved);
    await _load();
  }

  Future<void> _delete(Flashcard card) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (card.id == null) return;
    final bool ok = await showConfirmDialog(
      context,
      title: l10n.flashcardDeleteTitle,
      message: l10n.flashcardDeleteBody,
      confirmLabel: l10n.commonDelete,
    );
    if (!ok) return;
    await ref.read(flashcardRepositoryProvider).deleteCard(card.id!);
    _invalidate();
    if (!mounted) return;
    showAppSnack(context, l10n.flashcardDeleted);
    await _load();
  }
}

class _CardDraft {
  const _CardDraft(this.front, this.back, this.explanation);

  final String front;
  final String back;
  final String explanation;
}

class _FlashcardDialog extends StatefulWidget {
  const _FlashcardDialog({
    required this.title,
    required this.frontRequired,
    required this.backRequired,
    this.initial,
  });

  final String title;
  final String frontRequired;
  final String backRequired;
  final _CardDraft? initial;

  @override
  State<_FlashcardDialog> createState() => _FlashcardDialogState();
}

class _FlashcardDialogState extends State<_FlashcardDialog> {
  late final TextEditingController _front =
      TextEditingController(text: widget.initial?.front ?? '');
  late final TextEditingController _back =
      TextEditingController(text: widget.initial?.back ?? '');
  late final TextEditingController _explanation =
      TextEditingController(text: widget.initial?.explanation ?? '');
  String? _error;

  @override
  void dispose() {
    _front.dispose();
    _back.dispose();
    _explanation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TextField(
                key: const ValueKey<String>('flashcard-front'),
                controller: _front,
                autofocus: true,
                minLines: 2,
                maxLines: 4,
                decoration: InputDecoration(
                  labelText: l10n.flashcardFrontLabel,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const ValueKey<String>('flashcard-back'),
                controller: _back,
                minLines: 2,
                maxLines: 4,
                decoration: InputDecoration(
                  labelText: l10n.flashcardBackLabel,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _explanation,
                minLines: 2,
                maxLines: 4,
                decoration: InputDecoration(
                  labelText: l10n.flashcardExplanationLabel,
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
            final String front = _front.text.trim();
            if (front.isEmpty) {
              setState(() => _error = widget.frontRequired);
              return;
            }
            final String back = _back.text.trim();
            if (back.isEmpty) {
              setState(() => _error = widget.backRequired);
              return;
            }
            Navigator.of(context).pop(
              _CardDraft(front, back, _explanation.text.trim()),
            );
          },
          child: Text(l10n.commonSave),
        ),
      ],
    );
  }
}
