import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/progress_bar.dart';
import '../../core/widgets/section_header.dart';
import '../../domain/entities/group_summary.dart';
import '../../domain/entities/study_mode.dart';
import '../../l10n/app_localizations.dart';
import '../quiz/quiz_screen.dart';
import 'group_editor_screen.dart';
import 'group_style.dart';

/// The "Study Groups" block shown inside a bank's study screen. Lists the
/// bank's groups as cards and offers create / edit / reorder / delete / study.
class StudyGroupsSection extends ConsumerWidget {
  const StudyGroupsSection({
    super.key,
    required this.bankId,
    required this.bankTitle,
  });

  final int bankId;
  final String bankTitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AsyncValue<List<GroupSummary>> summaries =
        ref.watch(groupSummariesProvider(bankId));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SectionHeader(
          title: l10n.groupSectionTitle,
          action: TextButton.icon(
            onPressed: () => _openEditor(context, ref),
            icon: const Icon(Icons.add),
            label: Text(l10n.groupNew),
          ),
        ),
        Text(
          l10n.groupSectionSubtitle,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
        const SizedBox(height: 12),
        summaries.when(
          loading: () => const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (Object error, StackTrace stack) => _SectionError(
            onRetry: () => ref.invalidate(groupSummariesProvider(bankId)),
          ),
          data: (List<GroupSummary> groups) {
            if (groups.isEmpty) {
              return _EmptyGroups(
                onCreate: () => _openEditor(context, ref),
              );
            }
            return Column(
              children: <Widget>[
                for (int i = 0; i < groups.length; i++)
                  _GroupCard(
                    summary: groups[i],
                    canMoveUp: i > 0,
                    canMoveDown: i < groups.length - 1,
                    onStudy: () => _study(context, ref, groups[i]),
                    onEdit: () => _openEditor(context, ref, groups[i]),
                    onDelete: () => _delete(context, ref, groups[i]),
                    onMoveUp: () => _move(ref, groups, i, -1),
                    onMoveDown: () => _move(ref, groups, i, 1),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  Future<void> _openEditor(
    BuildContext context,
    WidgetRef ref, [
    GroupSummary? summary,
  ]) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GroupEditorScreen(
          bankId: bankId,
          bankTitle: bankTitle,
          group: summary?.group,
        ),
      ),
    );
    ref.invalidate(groupSummariesProvider(bankId));
  }

  Future<void> _study(
    BuildContext context,
    WidgetRef ref,
    GroupSummary summary,
  ) async {
    if (summary.questionIds.isEmpty || summary.group.id == null) return;
    final bool randomOrder = ref.read(settingsControllerProvider).randomOrder;
    await ref
        .read(studyGroupRepositoryProvider)
        .recordSessionStart(summary.group.id!);
    if (!context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => QuizScreen(
          bankId: bankId,
          bankTitle: summary.group.name,
          mode: StudyMode.allQuestions,
          randomOrder: randomOrder,
          restrictToQuestionIds: summary.questionIds,
        ),
      ),
    );
    ref.invalidate(groupSummariesProvider(bankId));
    ref.invalidate(banksControllerProvider);
    ref.invalidate(statisticsProvider);
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    GroupSummary summary,
  ) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool confirmed = await showConfirmDialog(
      context,
      title: l10n.groupDeleteTitle,
      message: l10n.groupDeleteBody(summary.group.name),
      confirmLabel: l10n.groupDelete,
    );
    if (!confirmed || summary.group.id == null) return;
    await ref.read(studyGroupRepositoryProvider).delete(summary.group.id!);
    ref.invalidate(groupSummariesProvider(bankId));
    if (!context.mounted) return;
    showAppSnack(context, l10n.groupDeleted);
  }

  Future<void> _move(
    WidgetRef ref,
    List<GroupSummary> groups,
    int index,
    int delta,
  ) async {
    final List<int> ids =
        groups.map((GroupSummary s) => s.group.id).whereType<int>().toList();
    final int target = index + delta;
    if (target < 0 || target >= ids.length) return;
    final int temp = ids[index];
    ids[index] = ids[target];
    ids[target] = temp;
    await ref.read(studyGroupRepositoryProvider).reorder(ids);
    ref.invalidate(groupSummariesProvider(bankId));
  }
}

class _GroupCard extends StatelessWidget {
  const _GroupCard({
    required this.summary,
    required this.canMoveUp,
    required this.canMoveDown,
    required this.onStudy,
    required this.onEdit,
    required this.onDelete,
    required this.onMoveUp,
    required this.onMoveDown,
  });

  final GroupSummary summary;
  final bool canMoveUp;
  final bool canMoveDown;
  final VoidCallback onStudy;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onMoveUp;
  final VoidCallback onMoveDown;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Color color = groupColor(summary.group);
    final bool hasQuestions = summary.total > 0;

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      color: scheme.surfaceContainerHighest.withValues(alpha: 0.35),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  CircleAvatar(
                    backgroundColor: color.withValues(alpha: 0.16),
                    child: Icon(groupIcon(summary.group), color: color),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      summary.group.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ),
                  PopupMenuButton<String>(
                    onSelected: (String value) {
                      switch (value) {
                        case 'edit':
                          onEdit();
                        case 'up':
                          onMoveUp();
                        case 'down':
                          onMoveDown();
                        case 'delete':
                          onDelete();
                      }
                    },
                    itemBuilder: (BuildContext context) =>
                        <PopupMenuEntry<String>>[
                      PopupMenuItem<String>(
                        value: 'edit',
                        child: Text(l10n.groupEdit),
                      ),
                      PopupMenuItem<String>(
                        value: 'up',
                        enabled: canMoveUp,
                        child: Text(l10n.groupMoveUp),
                      ),
                      PopupMenuItem<String>(
                        value: 'down',
                        enabled: canMoveDown,
                        child: Text(l10n.groupMoveDown),
                      ),
                      PopupMenuItem<String>(
                        value: 'delete',
                        child: Text(l10n.groupDelete),
                      ),
                    ],
                  ),
                ],
              ),
              if (summary.group.description.isNotEmpty) ...<Widget>[
                const SizedBox(height: 6),
                Text(
                  summary.group.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Icon(Icons.help_outline,
                      size: 15, color: scheme.onSurfaceVariant),
                  const SizedBox(width: 5),
                  Text(
                    l10n.groupQuestions(summary.total),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                  ),
                  const SizedBox(width: 12),
                  Icon(Icons.check_circle_outline,
                      size: 15, color: scheme.onSurfaceVariant),
                  const SizedBox(width: 5),
                  Text(
                    l10n.groupAttemptedShort(summary.attempted),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                  ),
                  const Spacer(),
                  Text(
                    formatPercent(context, summary.masteryRate),
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: color,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              AppProgressBar(
                  value: summary.masteryRate, height: 6, color: color),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      _lastStudied(context, l10n),
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: hasQuestions ? onStudy : null,
                    icon: const Icon(Icons.play_arrow_rounded, size: 18),
                    label: Text(l10n.groupStart),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _lastStudied(BuildContext context, AppLocalizations l10n) {
    final DateTime? when = summary.group.lastStudiedAt;
    final String relative = when == null
        ? l10n.groupNotStudied
        : l10n.groupLastStudied(formatRelativeTime(context, l10n, when));
    if (summary.group.sessionCount > 0) {
      return '$relative · ${l10n.groupSessions(summary.group.sessionCount)}';
    }
    return relative;
  }
}

class _EmptyGroups extends StatelessWidget {
  const _EmptyGroups({required this.onCreate});

  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: <Widget>[
          Icon(Icons.groups_2_outlined, color: scheme.primary, size: 30),
          const SizedBox(height: 10),
          Text(
            l10n.groupEmptyTitle,
            textAlign: TextAlign.center,
            style: Theme.of(context)
                .textTheme
                .titleSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            l10n.groupEmptyBody,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: onCreate,
            icon: const Icon(Icons.add),
            label: Text(l10n.groupNew),
          ),
        ],
      ),
    );
  }
}

class _SectionError extends StatelessWidget {
  const _SectionError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Row(
        children: <Widget>[
          Expanded(child: Text(l10n.errorUnexpected)),
          TextButton(onPressed: onRetry, child: Text(l10n.commonRetry)),
        ],
      ),
    );
  }
}
