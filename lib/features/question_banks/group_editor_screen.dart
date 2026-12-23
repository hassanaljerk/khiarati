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
import '../../data/repositories/study_group_repository.dart';
import '../../domain/entities/group_summary.dart';
import '../../domain/entities/question.dart';
import '../../domain/entities/study_group.dart';
import '../../domain/entities/study_plan.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';
import 'browse_questions_screen.dart';
import 'group_style.dart';
import 'question_picker_screen.dart';

/// Creates or edits a study group and manages the questions it contains in the
/// approved design.
class GroupEditorScreen extends ConsumerStatefulWidget {
  const GroupEditorScreen({
    super.key,
    required this.bankId,
    required this.bankTitle,
    this.group,
  });

  final int bankId;
  final String bankTitle;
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
    final AppPalette palette = AppPalette.of(context);
    return AppPage(
      bottom: AppButton(
        l10n.groupSave,
        onPressed: _saving ? null : _save,
      ),
      children: <Widget>[
        AppHeader(
          title: _editing ? l10n.groupEditTitle : l10n.groupCreateTitle,
          actions: <Widget>[
            if (_editing)
              IconButton(
                tooltip: l10n.groupDelete,
                onPressed: _saving ? null : _delete,
                icon: Icon(LucideIcons.trash2, color: palette.danger),
              ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _name,
          textInputAction: TextInputAction.next,
          style: TextStyle(color: palette.text, fontSize: 15),
          decoration: InputDecoration(
            labelText: l10n.groupNameLabel,
            errorText: _nameError,
            filled: true,
            fillColor: palette.surface,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _description,
          minLines: 2,
          maxLines: 4,
          style: TextStyle(color: palette.text, fontSize: 15),
          decoration: InputDecoration(
            labelText: l10n.groupDescriptionLabel,
            filled: true,
            fillColor: palette.surface,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none,
            ),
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
          const SizedBox(height: 8),
          _GroupQuestions(
            bankId: widget.bankId,
            groupId: widget.group!.id!,
          ),
        ],
      ],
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
        if (!mounted) return;
        final List<int>? picked = await Navigator.of(context).push<List<int>>(
          AppPageRoute<List<int>>(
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
    final AppPalette palette = AppPalette.of(context);
    final AsyncValue<StudyPlan> plan = ref.watch(studyPlanProvider(bankId));
    final AsyncValue<List<int>> ids =
        ref.watch(groupQuestionIdsProvider(groupId));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppSectionTitle(
          l10n.groupQuestionsTitle,
          action: TextButton(
            onPressed: () => _addQuestions(context, ref),
            child: Text(l10n.groupAddQuestions),
          ),
        ),
        AppActionRow(
          icon: LucideIcons.bookOpen,
          title: l10n.groupBrowseGroup,
          subtitle: l10n.groupQuestionsTitle,
          onTap: () => _browse(context, ref, ids.value ?? const <int>[]),
        ),
        plan.when(
          loading: () => const SizedBox(height: 24),
          error: (Object error, StackTrace stack) => Text(
            l10n.errorUnexpected,
            style: TextStyle(color: palette.danger),
          ),
          data: (StudyPlan data) => ids.when(
            loading: () => const SizedBox(height: 24),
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
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    l10n.groupQuestionsEmpty,
                    style: TextStyle(color: palette.sub, fontSize: 13),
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
        ref.read(groupQuestionIdsProvider(groupId)).value ?? const <int>[];
    final List<int>? added = await Navigator.of(context).push<List<int>>(
      AppPageRoute<List<int>>(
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
    await Navigator.of(context).push<void>(
      AppPageRoute<void>(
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
    final AppPalette palette = AppPalette.of(context);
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
      showDragHandle: true,
      builder: (BuildContext sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          children: <Widget>[
            Text(
              l10n.groupMoveTo,
              style: TextStyle(
                color: palette.text,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            for (final GroupSummary other in others)
              AppActionRow(
                icon: groupIcon(other.group),
                title: other.group.name,
                subtitle: l10n.groupQuestions(other.total),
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
    final AppPalette palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(16, 10, 4, 10),
        child: Row(
          children: <Widget>[
            Expanded(
              child: BidiText(
                question.text,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: palette.text),
              ),
            ),
            PopupMenuButton<String>(
              icon: Icon(LucideIcons.moreVertical, color: palette.sub),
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
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return Text(
      text,
      style: TextStyle(
        color: palette.sub,
        fontWeight: FontWeight.w600,
        fontSize: 13,
      ),
    );
  }
}

class _ColorPicker extends StatelessWidget {
  const _ColorPicker({required this.selected, required this.onSelected});

  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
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
                  color: selected == value ? palette.text : Colors.transparent,
                  width: 3,
                ),
              ),
              child: selected == value
                  ? const Icon(LucideIcons.check, color: Colors.white, size: 20)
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
    final AppPalette palette = AppPalette.of(context);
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
                    : palette.soft,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: selected == entry.key ? color : Colors.transparent,
                  width: 2,
                ),
              ),
              child: Icon(
                entry.value,
                color: selected == entry.key ? color : palette.sub,
              ),
            ),
          ),
      ],
    );
  }
}
