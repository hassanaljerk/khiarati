import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/segmented_progress_bar.dart';
import '../../core/widgets/section_header.dart';
import '../../domain/entities/study_mode.dart';
import '../../domain/entities/study_plan.dart';
import '../../l10n/app_localizations.dart';
import '../import_questions/import_screen.dart';
import '../quiz/quiz_screen.dart';
import '../quiz/study_mode_text.dart';
import 'browse_questions_screen.dart';
import 'study_groups_section.dart';

/// A bank's overview and its study-mode picker.
class BankStudyScreen extends ConsumerWidget {
  const BankStudyScreen({
    super.key,
    required this.bankId,
    required this.bankTitle,
  });

  final int bankId;
  final String bankTitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AsyncValue<StudyPlan> plan = ref.watch(studyPlanProvider(bankId));
    final settings = ref.watch(settingsControllerProvider);
    final bool randomOrder = settings.randomOrder;
    final StudyMode defaultMode = settings.defaultStudyMode;

    return Scaffold(
      appBar: AppBar(
        title: Text(bankTitle),
        actions: <Widget>[
          IconButton(
            tooltip: l10n.homeImportQuestions,
            onPressed: () => _importIntoBank(context, ref),
            icon: const Icon(Icons.download_outlined),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: plan.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (Object error, StackTrace stack) => EmptyState(
          icon: Icons.error_outline,
          title: l10n.commonError,
          body: l10n.errorUnexpected,
          action: FilledButton(
            onPressed: () => ref.invalidate(studyPlanProvider(bankId)),
            child: Text(l10n.commonRetry),
          ),
        ),
        data: (StudyPlan data) {
          if (data.total == 0) {
            return EmptyState(
              icon: Icons.inbox_outlined,
              title: l10n.banksEmptyTitle,
              body: l10n.banksEmptyBody,
              action: FilledButton.icon(
                onPressed: () => _importIntoBank(context, ref),
                icon: const Icon(Icons.download_outlined),
                label: Text(l10n.homeImportQuestions),
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(
              AppTheme.pagePadding,
              12,
              AppTheme.pagePadding,
              32,
            ),
            children: <Widget>[
              _BankHeader(plan: data),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: data.countFor(defaultMode) == 0
                      ? null
                      : () =>
                          _startQuiz(context, ref, defaultMode, randomOrder),
                  icon: Icon(studyModeIcon(defaultMode)),
                  label: Text(l10n.homeQuickStudy),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '${l10n.settingsDefaultMode}: '
                '${studyModeTitle(l10n, defaultMode)}',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => _browse(context, ref),
                  icon: const Icon(Icons.menu_book_outlined),
                  label: Text(l10n.browseEntry),
                ),
              ),
              const SizedBox(height: AppTheme.sectionGap),
              SectionHeader(title: l10n.modeTitle),
              const SizedBox(height: 12),
              for (final StudyMode mode in StudyMode.values)
                _ModeCard(
                  mode: mode,
                  count: data.countFor(mode),
                  onTap: data.countFor(mode) == 0
                      ? null
                      : () => _startQuiz(context, ref, mode, randomOrder),
                ),
              const SizedBox(height: AppTheme.sectionGap),
              StudyGroupsSection(bankId: bankId, bankTitle: bankTitle),
            ],
          );
        },
      ),
    );
  }

  Future<void> _startQuiz(
    BuildContext context,
    WidgetRef ref,
    StudyMode mode,
    bool randomOrder,
  ) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => QuizScreen(
          bankId: bankId,
          bankTitle: bankTitle,
          mode: mode,
          randomOrder: randomOrder,
        ),
      ),
    );
    ref.invalidateLearningProgressProviders(bankId);
  }

  Future<void> _browse(BuildContext context, WidgetRef ref) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BrowseQuestionsScreen(
          bankId: bankId,
          bankTitle: bankTitle,
        ),
      ),
    );
    ref.invalidate(studyPlanProvider(bankId));
  }

  Future<void> _importIntoBank(BuildContext context, WidgetRef ref) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            ImportScreen(existingBankId: bankId, existingBankTitle: bankTitle),
      ),
    );
    ref.invalidateBankContentProviders(bankId);
  }
}

class _BankHeader extends StatelessWidget {
  const _BankHeader({required this.plan});

  final StudyPlan plan;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      color: scheme.primaryContainer.withValues(alpha: 0.45),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            LearningProgressSummary(
              breakdown: plan.progressBreakdown,
              title: l10n.homeOverallProgress,
              height: 10,
            ),
            const SizedBox(height: 12),
            Text(
              l10n.banksStatsLine(plan.mastered, plan.total),
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 2),
            Text(
              l10n.banksQuestionCount(plan.total),
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModeCard extends StatelessWidget {
  const _ModeCard({
    required this.mode,
    required this.count,
    required this.onTap,
  });

  final StudyMode mode;
  final int count;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool enabled = onTap != null;
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      color: scheme.surfaceContainerHighest.withValues(
        alpha: enabled ? 0.35 : 0.18,
      ),
      child: ListTile(
        enabled: enabled,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: CircleAvatar(
          backgroundColor: enabled
              ? scheme.primaryContainer
              : scheme.surfaceContainerHighest,
          child: Icon(
            studyModeIcon(mode),
            color: enabled ? scheme.primary : scheme.onSurfaceVariant,
          ),
        ),
        title: Text(
          studyModeTitle(l10n, mode),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Text(studyModeDescription(l10n, mode)),
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            Text(
              '$count',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: enabled ? scheme.primary : scheme.onSurfaceVariant,
                  ),
            ),
            const Icon(Icons.chevron_right, size: 18),
          ],
        ),
        onTap: onTap,
      ),
    );
  }
}
