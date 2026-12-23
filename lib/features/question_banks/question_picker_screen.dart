import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bidi_text.dart';
import '../../domain/entities/question.dart';
import '../../domain/entities/study_plan.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';

/// Multi-select picker used to add questions from a bank into a study group.
///
/// Returns the chosen question ids (or null if dismissed). Questions already in
/// the group are shown but cannot be selected again.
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

  /// When true, a "Skip" action is offered so a group can be created empty.
  final bool allowSkip;

  @override
  ConsumerState<QuestionPickerScreen> createState() =>
      _QuestionPickerScreenState();
}

class _QuestionPickerScreenState extends ConsumerState<QuestionPickerScreen> {
  final TextEditingController _search = TextEditingController();
  final Set<int> _selected = <int>{};
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AsyncValue<StudyPlan> plan =
        ref.watch(studyPlanProvider(widget.bankId));
    final Set<int> already = widget.alreadyInGroup.toSet();

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.pickerAddTitle),
        actions: <Widget>[
          if (widget.allowSkip)
            TextButton(
              onPressed: () => Navigator.of(context).pop(const <int>[]),
              child: Text(l10n.pickerSkip),
            ),
          TextButton(
            onPressed: () => setState(() {
              if (_selected.isEmpty) {
                _selectAll(plan.value, already);
              } else {
                _selected.clear();
              }
            }),
            child: Text(
              _selected.isEmpty
                  ? l10n.pickerSelectAll
                  : l10n.pickerClearSelection,
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: plan.when(
        loading: () => const AppSkeletonList(),
        error: (Object error, StackTrace stack) =>
            Center(child: Text(l10n.errorUnexpected)),
        data: (StudyPlan data) {
          final List<Question> visible = data.questions
              .where((Question q) => _matches(q))
              .toList(growable: false);
          return Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppTheme.pagePadding,
                  12,
                  AppTheme.pagePadding,
                  8,
                ),
                child: TextField(
                  controller: _search,
                  onChanged: (String value) =>
                      setState(() => _query = value.trim().toLowerCase()),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    hintText: l10n.browseSearchHint,
                    filled: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: visible.isEmpty
                    ? Center(child: Text(l10n.pickerNoQuestions))
                    : ListView.builder(
                        itemCount: visible.length,
                        itemBuilder: (BuildContext context, int index) {
                          final Question question = visible[index];
                          final int? id = question.id;
                          final bool isIn = id != null && already.contains(id);
                          final bool checked =
                              id != null && _selected.contains(id);
                          return CheckboxListTile(
                            value: checked,
                            onChanged: (isIn || id == null)
                                ? null
                                : (bool? value) => setState(() {
                                      if (value ?? false) {
                                        _selected.add(id);
                                      } else {
                                        _selected.remove(id);
                                      }
                                    }),
                            title: BidiText(
                              question.text,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: isIn ? Text(l10n.pickerAlreadyIn) : null,
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
      bottomNavigationBar: SafeArea(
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
              onPressed: _selected.isEmpty
                  ? null
                  : () => Navigator.of(context).pop(_selected.toList()),
              child: Text(
                _selected.isEmpty
                    ? l10n.pickerAdd
                    : '${l10n.pickerAdd} · ${l10n.pickerSelected(_selected.length)}',
              ),
            ),
          ),
        ),
      ),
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
