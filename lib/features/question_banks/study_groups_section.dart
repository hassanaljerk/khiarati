import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/theme/app_palette.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_section.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/segmented_progress_bar.dart';
import '../../domain/entities/group_summary.dart';
import '../../domain/entities/study_mode.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';
import '../quiz/quiz_screen.dart';
import 'group_editor_screen.dart';
import 'group_style.dart';

/// The "Study Groups" block shown inside a bank's study screen in the approved
/// design: create / edit / reorder / delete / study using shared history.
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
    final AppPalette palette = AppPalette.of(context);
    final AsyncValue<List<GroupSummary>> summaries =
        ref.watch(groupSummariesProvider(bankId));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppSectionTitle(
          l10n.groupSectionTitle,
          action: TextButton(
            onPressed: () => _openEditor(context, ref),
            child: Text(l10n.groupNew),
          ),
        ),
        Text(
          l10n.groupSectionSubtitle,
          style: TextStyle(color: palette.sub, fontSize: 13, height: 1.5),
        ),
        const SizedBox(height: 12),
        summaries.when(
          loading: () => const SizedBox(height: 24),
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
                  Reveal(
                    order: i,
                    child: _GroupCard(
                      summary: groups[i],
                      canMoveUp: i > 0,
                      canMoveDown: i < groups.length - 1,
                      onStudy: () => _study(context, ref, groups[i]),
                      onEdit: () => _openEditor(context, ref, groups[i]),
                      onDelete: () => _delete(context, ref, groups[i]),
                      onMoveUp: () => _move(ref, groups, i, -1),
                      onMoveDown: () => _move(ref, groups, i, 1),
                    ),
                  ),
                const SizedBox(height: 4),
                Text(
                  l10n.groupRemoveNote,
                  style: TextStyle(color: palette.sub, fontSize: 12),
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
    await Navigator.of(context).push<void>(
      AppPageRoute<void>(
        builder: (_) => GroupEditorScreen(
          bankId: bankId,
          bankTitle: bankTitle,
          group: summary?.group,
        ),
      ),
    );
    ref.invalidateLibraryCaches();
  }

  Future<void> _study(
    BuildContext context,
    WidgetRef ref,
    GroupSummary summary,
  ) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final int? groupId = summary.group.id;
    if (groupId == null) return;
    final settings = ref.read(settingsControllerProvider);
    final bool randomOrder = settings.randomOrder;
    final StudyMode mode = settings.defaultStudyMode;
    final repository = ref.read(studyGroupRepositoryProvider);
    try {
      final group = await repository.byId(groupId);
      if (!context.mounted) return;
      if (group == null || group.bankId != bankId) {
        ref.invalidate(groupSummariesProvider(bankId));
        showAppSnack(context, l10n.errorUnexpected);
        return;
      }
      final List<int> memberIds = await repository.questionIds(groupId);
      if (!context.mounted) return;
      if (memberIds.isEmpty) {
        ref.invalidate(groupSummariesProvider(bankId));
        showAppSnack(context, l10n.groupQuestionsEmpty);
        return;
      }
      await Navigator.of(context).push<void>(
        AppPageRoute<void>(
          builder: (_) => QuizScreen(
            bankId: bankId,
            bankTitle: summary.group.name,
            mode: mode,
            randomOrder: randomOrder,
            restrictToQuestionIds: memberIds,
            onSessionStarted: () => repository.recordSessionStart(groupId),
          ),
        ),
      );
      ref.invalidateLibraryCaches();
    } catch (_) {
      if (!context.mounted) return;
      ref.invalidate(groupSummariesProvider(bankId));
      showAppSnack(context, l10n.errorUnexpected);
    }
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
    ref.invalidateLibraryCaches();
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
    ref.invalidateLibraryCaches();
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
    final AppPalette palette = AppPalette.of(context);
    final Color color = groupColor(summary.group);
    final bool hasQuestions = summary.total > 0;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        onTap: onEdit,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(groupIcon(summary.group), color: color),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        summary.group.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: palette.text,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          height: 1.5,
                        ),
                      ),
                      Text(
                        l10n.groupQuestions(summary.total),
                        style: TextStyle(color: palette.sub, fontSize: 13),
                      ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  icon: Icon(LucideIcons.moreVertical, color: palette.sub),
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
                style: TextStyle(color: palette.sub, fontSize: 13),
              ),
            ],
            const SizedBox(height: 10),
            Text(
              '${l10n.groupAttemptedShort(summary.attempted)} · ${_lastStudied(context, l10n)}',
              style: TextStyle(color: palette.sub, fontSize: 12),
            ),
            const SizedBox(height: 12),
            LearningProgressSummary(
              breakdown: summary.progressBreakdown,
              height: 7,
            ),
            const SizedBox(height: 12),
            AppButton(
              l10n.groupStart,
              onPressed: hasQuestions ? onStudy : null,
            ),
          ],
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
    final AppPalette palette = AppPalette.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Icon(LucideIcons.folderOpen, color: palette.primary, size: 32),
          const SizedBox(height: 10),
          Text(
            l10n.groupEmptyTitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: palette.text,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            l10n.groupEmptyBody,
            textAlign: TextAlign.center,
            style: TextStyle(color: palette.sub, fontSize: 13),
          ),
          const SizedBox(height: 14),
          AppButton(l10n.groupNew, onPressed: onCreate),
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
    return Row(
      children: <Widget>[
        Expanded(child: Text(l10n.errorUnexpected)),
        TextButton(onPressed: onRetry, child: Text(l10n.commonRetry)),
      ],
    );
  }
}
