import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_page.dart';
import '../../core/widgets/app_section.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/bidi_text.dart';
import '../../domain/entities/question.dart';
import '../../domain/entities/study_plan.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';

/// Multi-select picker used to add questions from a bank into a study group in
/// the approved design.
class QuestionPickerScreen extends ConsumerStatefulWidget {
  const QuestionPickerScreen({
    super.key,
    required this.bankId,
    required this.groupId,
    required this.alreadyInGroup,
    this.allowSkip = false,
  });

  final int bankId;
  final int groupId;
  final List<int> alreadyInGroup;
  final bool allowSkip;

  @override
  ConsumerState<QuestionPickerScreen> createState() =>
      _QuestionPickerScreenState();
}

class _QuestionPickerScreenState extends ConsumerState<QuestionPickerScreen> {
  final Set<int> _selected = <int>{};
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    final AsyncValue<StudyPlan> plan =
        ref.watch(studyPlanProvider(widget.bankId));
    final Set<int> already = widget.alreadyInGroup.toSet();

    return AppPage(
      bottom: AppButton(
        _selected.isEmpty
            ? l10n.pickerAdd
            : '${l10n.pickerAdd} · ${l10n.pickerSelected(_selected.length)}',
        onPressed: _selected.isEmpty
            ? null
            : () => Navigator.of(context).pop(_selected.toList()),
      ),
      children: <Widget>[
        AppHeader(title: l10n.pickerAddTitle),
        const SizedBox(height: 12),
        Row(
          children: <Widget>[
            Expanded(
              child: AppButton(
                _selected.isEmpty
                    ? l10n.pickerSelectAll
                    : l10n.pickerClearSelection,
                color: palette.soft,
                foregroundColor: palette.primary,
                onPressed: () => setState(() {
                  if (_selected.isEmpty) {
                    _selectAll(plan.value, already);
                  } else {
                    _selected.clear();
                  }
                }),
              ),
            ),
            if (widget.allowSkip) ...<Widget>[
              const SizedBox(width: 10),
              Expanded(
                child: AppButton(
                  l10n.pickerSkip,
                  color: palette.soft,
                  foregroundColor: palette.text,
                  onPressed: () => Navigator.of(context).pop(const <int>[]),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        AppTextField(
          l10n.browseSearchHint,
          onChanged: (String value) =>
              setState(() => _query = value.trim().toLowerCase()),
        ),
        const SizedBox(height: 12),
        ...plan.when(
          loading: () => <Widget>[
            const AppSkeleton(height: 72),
            const SizedBox(height: 10),
            const AppSkeleton(height: 72),
          ],
          error: (Object error, StackTrace stack) => <Widget>[
            Text(l10n.errorUnexpected, style: TextStyle(color: palette.danger)),
          ],
          data: (StudyPlan data) {
            final List<Question> visible = data.questions
                .where((Question q) => _matches(q))
                .toList(growable: false);
            if (visible.isEmpty) {
              return <Widget>[
                const SizedBox(height: 20),
                Text(
                  l10n.pickerNoQuestions,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: palette.sub),
                ),
              ];
            }
            return <Widget>[
              for (final Question question in visible)
                _PickerRow(
                  question: question,
                  isIn: question.id != null && already.contains(question.id),
                  checked:
                      question.id != null && _selected.contains(question.id),
                  onToggle: question.id == null || already.contains(question.id)
                      ? null
                      : () => setState(() {
                            if (_selected.contains(question.id)) {
                              _selected.remove(question.id);
                            } else {
                              _selected.add(question.id!);
                            }
                          }),
                ),
            ];
          },
        ),
      ],
    );
  }

  bool _matches(Question question) {
    if (_query.isEmpty) return true;
    if (question.text.toLowerCase().contains(_query)) return true;
    if (question.topic.toLowerCase().contains(_query)) return true;
    return question.options
        .any((QuestionOption o) => o.text.toLowerCase().contains(_query));
  }

  void _selectAll(StudyPlan? plan, Set<int> already) {
    if (plan == null) return;
    for (final Question question in plan.questions) {
      final int? id = question.id;
      if (id != null && !already.contains(id)) _selected.add(id);
    }
  }
}

class _PickerRow extends StatelessWidget {
  const _PickerRow({
    required this.question,
    required this.isIn,
    required this.checked,
    required this.onToggle,
  });

  final Question question;
  final bool isIn;
  final bool checked;
  final VoidCallback? onToggle;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        color: checked ? palette.tint(palette.primary) : null,
        onTap: onToggle,
        child: Row(
          children: <Widget>[
            Icon(
              checked ? LucideIcons.squareCheck : LucideIcons.square,
              size: 20,
              color: isIn ? palette.sub : palette.primary,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  BidiText(
                    question.text,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: palette.text, height: 1.4),
                  ),
                  if (isIn)
                    Text(
                      l10n.pickerAlreadyIn,
                      style: TextStyle(color: palette.sub, fontSize: 12),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
