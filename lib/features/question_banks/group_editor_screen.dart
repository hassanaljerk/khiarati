import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bidi_text.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/section_header.dart';
import '../../data/repositories/study_group_repository.dart';
import '../../domain/entities/group_summary.dart';
import '../../domain/entities/question.dart';
import '../../domain/entities/study_group.dart';
import '../../domain/entities/study_plan.dart';
import '../../l10n/app_localizations.dart';
import 'browse_questions_screen.dart';
import 'group_style.dart';
import 'question_picker_screen.dart';

/// Creates or edits a study group and manages the questions it contains.
class GroupEditorScreen extends ConsumerStatefulWidget {
  const GroupEditorScreen({
    super.key,
    required this.bankId,
    required this.bankTitle,
    this.group,
  });

  final int bankId;
  final String bankTitle;

  /// Null when creating a new group.
  final StudyGroup? group;

  @override
  ConsumerState<GroupEditorScreen> createState() => _GroupEditorScreenState();
}

class _GroupEditorScreenState extends ConsumerState<GroupEditorScreen> {
  late final TextEditingController _name;
  late final TextEditingController _description;
  late int _color;
  late String _icon;
  String? _nameError;
  bool _saving = false;

  bool get _editing => widget.group != null;

  @override
  void initState() {
    super.initState();
    final StudyGroup? group = widget.group;
    _name = TextEditingController(text: group?.name ?? '');
    _description = TextEditingController(text: group?.description ?? '');
    _color = group?.color ?? kGroupColorValues.first;
    _icon = group?.icon ?? kGroupIcons.keys.first;
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(_editing ? l10n.groupEditTitle : l10n.groupCreateTitle),
        actions: <Widget>[
          if (_editing)
            IconButton(
              tooltip: l10n.groupDelete,
              onPressed: _saving ? null : _delete,
              icon: const Icon(Icons.delete_outline),
            ),
          IconButton(
            tooltip: l10n.groupSave,
            onPressed: _saving ? null : _save,
            icon: const Icon(Icons.check),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppTheme.pagePadding,
          16,
          AppTheme.pagePadding,
          40,
        ),
        children: <Widget>[
          TextField(
            controller: _name,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              labelText: l10n.groupNameLabel,
              errorText: _nameError,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _description,
            minLines: 2,
            maxLines: 4,
            decoration: InputDecoration(
              labelText: l10n.groupDescriptionLabel,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 20),
          _FieldLabel(text: l10n.groupColorLabel),
          const SizedBox(height: 10),
          _ColorPicker(
            selected: _color,
            onSelected: (int value) => setState(() => _color = value),
          ),
          const SizedBox(height: 20),
          _FieldLabel(text: l10n.groupIconLabel),
          const SizedBox(height: 10),
          _IconPicker(
            selected: _icon,
            color: Color(_color),
            onSelected: (String key) => setState(() => _icon = key),
          ),
          if (_editing) ...<Widget>[
            const SizedBox(height: AppTheme.sectionGap),
            _GroupQuestions(
              bankId: widget.bankId,
              groupId: widget.group!.id!,
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _save() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _nameError = l10n.groupNameRequired);
      return;
    }
    setState(() {
      _nameError = null;
      _saving = true;
    });
    try {
      final StudyGroupRepository repo = ref.read(studyGroupRepositoryProvider);
      final DateTime now = DateTime.now();
      if (_editing) {
        await repo.update(
          widget.group!.copyWith(
            name: name,
            description: _description.text.trim(),
            color: _color,
            icon: _icon,
            updatedAt: now,
          ),
          now: now,
        );
      } else {
        final int id = await repo.create(
          StudyGroup(
            bankId: widget.bankId,
            name: name,
            description: _description.text.trim(),
            color: _color,
            icon: _icon,
          ),
          now: now,
        );
        ref.invalidate(groupSummariesProvider(widget.bankId));
        ref.invalidate(importGroupTargetsProvider);
        if (!mounted) return;
        // Go straight to the question picker so the group can be filled in one
        // step. Skipping (or dismissing) creates the empty group.
        final List<int>? picked = await Navigator.of(context).push<List<int>>(
          MaterialPageRoute<List<int>>(
            builder: (_) => QuestionPickerScreen(
              bankId: widget.bankId,
              groupId: id,
              alreadyInGroup: const <int>[],
              allowSkip: true,
            ),
          ),
        );
        if (picked != null && picked.isNotEmpty) {
          await repo.addQuestions(id, picked);
          ref.invalidate(groupQuestionIdsProvider(id));
          ref.invalidate(groupSummariesProvider(widget.bankId));
        }
        if (!mounted) return;
        showAppSnack(context, l10n.groupCreated);
        Navigator.of(context).pop();
        return;
      }
      ref.invalidate(groupSummariesProvider(widget.bankId));
      ref.invalidate(importGroupTargetsProvider);
      if (!mounted) return;
      showAppSnack(context, l10n.groupSaved);
      Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      showAppSnack(context, l10n.errorUnexpected);
    }
  }

  Future<void> _delete() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool confirmed = await showConfirmDialog(
      context,
      title: l10n.groupDeleteTitle,
      message: l10n.groupDeleteBody(_name.text.trim()),
      confirmLabel: l10n.groupDelete,
    );
    if (!confirmed || !mounted) return;
    await ref.read(studyGroupRepositoryProvider).delete(widget.group!.id!);
    ref.invalidate(groupSummariesProvider(widget.bankId));
    ref.invalidate(groupQuestionIdsProvider(widget.group!.id!));
    ref.invalidate(importGroupTargetsProvider);
    if (!mounted) return;
    showAppSnack(context, l10n.groupDeleted);
    Navigator.of(context).pop();
  }
}

class _GroupQuestions extends ConsumerWidget {
  const _GroupQuestions({required this.bankId, required this.groupId});

  final int bankId;
  final int groupId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AsyncValue<StudyPlan> plan = ref.watch(studyPlanProvider(bankId));
    final AsyncValue<List<int>> ids =
        ref.watch(groupQuestionIdsProvider(groupId));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SectionHeader(
          title: l10n.groupQuestionsTitle,
          action: TextButton.icon(
            onPressed: () => _addQuestions(context, ref),
            icon: const Icon(Icons.playlist_add),
            label: Text(l10n.groupAddQuestions),
          ),
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: () =>
                _browse(context, ref, ids.valueOrNull ?? const <int>[]),
            icon: const Icon(Icons.menu_book_outlined),
            label: Text(l10n.groupBrowseGroup),
          ),
        ),
        const SizedBox(height: 4),
        plan.when(
          loading: () => const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (Object error, StackTrace stack) => Text(l10n.errorUnexpected),
          data: (StudyPlan data) => ids.when(
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (Object error, StackTrace stack) =>
                Text(l10n.errorUnexpected),
            data: (List<int> questionIds) {
              final Map<int, Question> byId = <int, Question>{
                for (final Question q in data.questions)
                  if (q.id != null) q.id!: q,
              };
              final List<int> present = questionIds
                  .where((int id) => byId.containsKey(id))
                  .toList(growable: false);
              if (present.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    l10n.groupQuestionsEmpty,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                  ),
                );
              }
              return Column(
                children: <Widget>[
                  for (final int id in present)
                    _QuestionRow(
                      question: byId[id]!,
                      onRemove: () => _removeQuestion(context, ref, id),
                      onMove: () => _moveQuestion(context, ref, id),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Future<void> _addQuestions(BuildContext context, WidgetRef ref) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final List<int> current =
        ref.read(groupQuestionIdsProvider(groupId)).valueOrNull ??
            const <int>[];
    final List<int>? added = await Navigator.of(context).push<List<int>>(
      MaterialPageRoute<List<int>>(
        builder: (_) => QuestionPickerScreen(
          bankId: bankId,
          groupId: groupId,
          alreadyInGroup: current,
        ),
      ),
    );
    if (added == null || added.isEmpty) return;
    await ref.read(studyGroupRepositoryProvider).addQuestions(groupId, added);
    ref.invalidate(groupQuestionIdsProvider(groupId));
    ref.invalidate(groupSummariesProvider(bankId));
    if (!context.mounted) return;
    showAppSnack(context, l10n.groupQuestionsAdded);
  }

  Future<void> _browse(
    BuildContext context,
    WidgetRef ref,
    List<int> questionIds,
  ) async {
    final StudyGroup? group =
        await ref.read(studyGroupRepositoryProvider).byId(groupId);
    if (!context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BrowseQuestionsScreen(
          bankId: bankId,
          bankTitle: group?.name ?? '',
          title: group?.name,
          restrictToQuestionIds: questionIds,
        ),
      ),
    );
  }

  Future<void> _removeQuestion(
    BuildContext context,
    WidgetRef ref,
    int questionId,
  ) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    await ref
        .read(studyGroupRepositoryProvider)
        .removeQuestions(groupId, <int>[questionId]);
    ref.invalidate(groupQuestionIdsProvider(groupId));
    ref.invalidate(groupSummariesProvider(bankId));
    if (!context.mounted) return;
    showAppSnack(context, l10n.groupQuestionRemoved);
  }

  Future<void> _moveQuestion(
    BuildContext context,
    WidgetRef ref,
    int questionId,
  ) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final List<GroupSummary> all =
        await ref.read(groupSummariesProvider(bankId).future);
    final List<GroupSummary> others = all
        .where((GroupSummary s) => s.group.id != groupId)
        .toList(growable: false);
    if (!context.mounted) return;
    if (others.isEmpty) {
      showAppSnack(context, l10n.groupMoveNoOther);
      return;
    }
    final int? target = await showModalBottomSheet<int>(
      context: context,
      builder: (BuildContext sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                l10n.groupMoveTo,
                style: Theme.of(sheetContext)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            for (final GroupSummary other in others)
              ListTile(
                leading: CircleAvatar(
                  backgroundColor:
                      groupColor(other.group).withValues(alpha: 0.16),
                  child: Icon(
                    groupIcon(other.group),
                    color: groupColor(other.group),
                  ),
                ),
                title: Text(other.group.name),
                onTap: () => Navigator.of(sheetContext).pop(other.group.id),
              ),
          ],
        ),
      ),
    );
    if (target == null) return;
    await ref.read(studyGroupRepositoryProvider).moveQuestions(
      <int>[questionId],
      fromGroupId: groupId,
      toGroupId: target,
    );
    ref.invalidate(groupQuestionIdsProvider(groupId));
    ref.invalidate(groupQuestionIdsProvider(target));
    ref.invalidate(groupSummariesProvider(bankId));
    if (!context.mounted) return;
    showAppSnack(context, l10n.groupMoved);
  }
}

class _QuestionRow extends StatelessWidget {
  const _QuestionRow({
    required this.question,
    required this.onRemove,
    required this.onMove,
  });

  final Question question;
  final VoidCallback onRemove;
  final VoidCallback onMove;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: BidiText(
              question.text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          PopupMenuButton<String>(
            onSelected: (String value) {
              if (value == 'remove') onRemove();
              if (value == 'move') onMove();
            },
            itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
              PopupMenuItem<String>(
                value: 'move',
                child: Text(l10n.groupMoveTo),
              ),
              PopupMenuItem<String>(
                value: 'remove',
                child: Text(l10n.groupRemoveQuestion),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: Theme.of(context)
          .textTheme
          .labelLarge
          ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
    );
  }
}

class _ColorPicker extends StatelessWidget {
  const _ColorPicker({required this.selected, required this.onSelected});

  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: <Widget>[
        for (final int value in kGroupColorValues)
          GestureDetector(
            onTap: () => onSelected(value),
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: Color(value),
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected == value
                      ? Theme.of(context).colorScheme.onSurface
                      : Colors.transparent,
                  width: 3,
                ),
              ),
              child: selected == value
                  ? const Icon(Icons.check, color: Colors.white, size: 20)
                  : null,
            ),
          ),
      ],
    );
  }
}

class _IconPicker extends StatelessWidget {
  const _IconPicker({
    required this.selected,
    required this.color,
    required this.onSelected,
  });

  final String selected;
  final Color color;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: <Widget>[
        for (final MapEntry<String, IconData> entry in kGroupIcons.entries)
          GestureDetector(
            onTap: () => onSelected(entry.key),
            child: Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: selected == entry.key
                    ? color.withValues(alpha: 0.16)
                    : scheme.surfaceContainerHighest.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: selected == entry.key ? color : Colors.transparent,
                  width: 2,
                ),
              ),
              child: Icon(
                entry.value,
                color: selected == entry.key ? color : scheme.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
  }
}
