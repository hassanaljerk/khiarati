import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/theme/app_palette.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_page.dart';
import '../../core/widgets/app_section.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/segmented_progress_bar.dart';
import '../../domain/entities/ai_generation_operation.dart';
import '../../domain/entities/bank_overview.dart';
import '../../domain/entities/daily_review.dart';
import '../../domain/entities/statistics.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';
import '../generation/generate_questions_screen.dart';
import '../question_banks/bank_routing.dart';
import '../study_tools/daily_review_screen.dart';
import '../study_tools/mistakes_notebook_screen.dart';
import '../study_tools/study_tools_screen.dart';
import '../subjects/new_subject_screen.dart';
import '../subjects/subject_style.dart';
import 'unfinished_work_screen.dart';

/// Concise Home navigation hub:
/// 1. overall study progress (real aggregate data),
/// 2. exactly four primary entries in a 2×2 grid,
/// 3. Last Activity with direct resume into the last studied bank.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    final AsyncValue<StatisticsSnapshot> statistics =
        ref.watch(statisticsProvider);
    final AsyncValue<DailyReview> review = ref.watch(dailyReviewProvider);
    final AsyncValue<List<AiGenerationOperation>> incomplete =
        ref.watch(incompleteAiOperationsProvider);

    if (statistics.isLoading) {
      return Scaffold(
        backgroundColor: palette.ground,
        body: const SafeArea(bottom: false, child: AppSkeletonList(rows: 3)),
      );
    }
    if (statistics.hasError) {
      return Scaffold(
        backgroundColor: palette.ground,
        body: SafeArea(
          bottom: false,
          child: EmptyState(
            icon: LucideIcons.circleAlert,
            title: l10n.commonError,
            body: l10n.errorUnexpected,
            action: AppButton(
              l10n.commonRetry,
              onPressed: () => ref.invalidate(statisticsProvider),
            ),
          ),
        ),
      );
    }

    final StatisticsSnapshot snapshot = statistics.requireValue;
    final DailyReview reviewValue = review.value ?? const DailyReview.empty();
    final BankOverview? lastBank =
        snapshot.banks.isEmpty ? null : snapshot.banks.first;
    final List<AiGenerationOperation> unfinishedOperations =
        incomplete.value ?? const <AiGenerationOperation>[];
    final List<BankOverview> unfinishedBanks = snapshot.banks
        .where((BankOverview bank) => bank.isIncomplete)
        .toList(growable: false);
    final bool hasUnfinishedWork =
        unfinishedBanks.isNotEmpty || unfinishedOperations.isNotEmpty;

    return AppPage(
      bottomSafe: false,
      onRefresh: () async {
        _refresh(ref);
        try {
          await ref.read(statisticsProvider.future);
        } catch (_) {
          // The error branch renders the failure.
        }
      },
      children: <Widget>[
        StaggeredEntrance(
          index: 0,
          child: AppCard(
            key: const ValueKey<String>('home-progress-card'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  l10n.homeProgressSubtitle,
                  style: TextStyle(
                    color: palette.sub,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 6),
                LearningProgressSummary(
                  breakdown: snapshot.global.progressBreakdown,
                  title: l10n.homeOverallProgress,
                  height: 8,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        StaggeredEntrance(
          index: 1,
          child: _HomeEntryGrid(
            cards: <Widget>[
              _HomeEntryCard(
                key: const ValueKey<String>('home-study-tools'),
                icon: LucideIcons.layers,
                title: l10n.homeStudyToolsEntry,
                subtitle: l10n.homeStudyToolsSubtitle,
                color: const Color(0xFF0F766E),
                onTap: () async {
                  await Navigator.of(context).push<void>(
                    AppPageRoute<void>(
                      builder: (_) => const StudyToolsScreen(),
                    ),
                  );
                  _refresh(ref);
                },
              ),
              _HomeEntryCard(
                key: const ValueKey<String>('home-generate-questions'),
                icon: LucideIcons.sparkles,
                title: l10n.generateQuestionsTitle,
                subtitle: l10n.homeAiGenerateSubtitle,
                color: const Color(0xFF7C3AED),
                onTap: () async {
                  await Navigator.of(context).push<void>(
                    AppPageRoute<void>(
                      builder: (_) => const GenerateQuestionsScreen(),
                    ),
                  );
                  _refresh(ref);
                },
              ),
              _HomeEntryCard(
                key: const ValueKey<String>('home-mistakes'),
                icon: LucideIcons.notebookPen,
                title: l10n.homeMistakesEntry,
                subtitle: l10n.homeMistakesSubtitle,
                color: const Color(0xFFB45309),
                onTap: () async {
                  await Navigator.of(context).push<void>(
                    AppPageRoute<void>(
                      builder: (_) => const MistakesNotebookScreen(),
                    ),
                  );
                  _refresh(ref);
                },
              ),
              _HomeEntryCard(
                key: const ValueKey<String>('home-daily-review'),
                icon: LucideIcons.calendarCheck,
                title: l10n.homeDailyReviewEntry,
                subtitle: reviewValue.isEmpty
                    ? l10n.homeDailyReviewSubtitle
                    : l10n.homeDueCount(reviewValue.dueCount),
                color: const Color(0xFF0369A1),
                onTap: () async {
                  await Navigator.of(context).push<void>(
                    AppPageRoute<void>(
                      builder: (_) => const DailyReviewScreen(),
                    ),
                  );
                  _refresh(ref);
                },
              ),
            ],
          ),
        ),
        AppSectionTitle(l10n.homeLastActivity),
        StaggeredEntrance(
          index: 2,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (hasUnfinishedWork)
                _UnfinishedWorkCard(
                  bankCount: unfinishedBanks.length,
                  operationCount: unfinishedOperations.length,
                  onOpen: () async {
                    await Navigator.of(context).push<void>(
                      AppPageRoute<void>(
                        builder: (_) => const UnfinishedWorkScreen(),
                      ),
                    );
                    _refresh(ref);
                  },
                ),
              if (lastBank != null)
                _LastActivityCard(
                  bank: lastBank,
                  onContinue: () async {
                    await Navigator.of(context).push<void>(
                      AppPageRoute<void>(
                        builder: (_) => bankDestinationFor(lastBank),
                      ),
                    );
                    _refresh(ref);
                  },
                ),
              if (!hasUnfinishedWork && lastBank == null)
                AppCard(
                  key: const ValueKey<String>('home-empty-activity'),
                  child: Column(
                    children: <Widget>[
                      Icon(
                        LucideIcons.lightbulb,
                        color: palette.primary,
                        size: 28,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        l10n.homeNoBankTitle,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: palette.text,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        l10n.homeNoBankBody,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: palette.sub,
                          fontSize: 13,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 12),
                      AppButton(
                        l10n.v2NewSubject,
                        key: const ValueKey<String>('home-new-material'),
                        onPressed: () async {
                          await Navigator.of(context).push<void>(
                            AppPageRoute<void>(
                              builder: (_) => const NewSubjectScreen(),
                            ),
                          );
                          _refresh(ref);
                        },
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  void _refresh(WidgetRef ref) {
    ref.invalidateLibraryCaches();
  }
}

class _HomeEntryGrid extends StatelessWidget {
  const _HomeEntryGrid({required this.cards});

  final List<Widget> cards;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        for (int i = 0; i < cards.length; i += 2)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Expanded(child: cards[i]),
                  const SizedBox(width: 10),
                  Expanded(
                    child: i + 1 < cards.length
                        ? cards[i + 1]
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _HomeEntryCard extends StatelessWidget {
  const _HomeEntryCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return AppCard(
      onTap: onTap,
      color: palette.tint(color),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: palette.tint(color),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(height: 10),
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: palette.text,
              fontSize: 14,
              fontWeight: FontWeight.w700,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: palette.sub,
              fontSize: 11,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}

class _UnfinishedWorkCard extends StatelessWidget {
  const _UnfinishedWorkCard({
    required this.bankCount,
    required this.operationCount,
    required this.onOpen,
  });

  final int bankCount;
  final int operationCount;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    final bool rtl = Directionality.of(context) == TextDirection.rtl;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        key: const ValueKey<String>('home-unfinished-work'),
        color: palette.tint(const Color(0xFFB45309)),
        onTap: onOpen,
        child: Row(
          children: <Widget>[
            const Icon(
              LucideIcons.rotateCcw,
              color: Color(0xFFB45309),
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    l10n.homeUnfinishedWorkTitle,
                    style: TextStyle(
                      color: palette.text,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    l10n.homeUnfinishedWorkSummary(
                      bankCount,
                      operationCount,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: palette.sub, fontSize: 12),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              rtl ? LucideIcons.chevronLeft : LucideIcons.chevronRight,
              color: palette.sub,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}

class _LastActivityCard extends StatelessWidget {
  const _LastActivityCard({
    required this.bank,
    required this.onContinue,
  });

  final BankOverview bank;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    final SubjectKind kind = SubjectKind.fromBank(bank);
    final SubjectKindInfo info = subjectKindInfo(kind);
    final bool rtl = Directionality.of(context) == TextDirection.rtl;
    return AppCard(
      key: const ValueKey<String>('home-last-activity-card'),
      onTap: onContinue,
      child: Row(
        children: <Widget>[
          Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: palette.tint(info.color),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(info.icon, color: info.color, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  bank.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: palette.text,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${bank.materialTitle} · ${subjectKindLabelFor(context, l10n, kind)}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: palette.sub, fontSize: 12),
                ),
                const SizedBox(height: 2),
                Text(
                  '${l10n.banksQuestionCount(bank.totalQuestions)} · '
                  '${formatRelativeTime(context, l10n, bank.updatedAt)}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: palette.sub, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(
            rtl ? LucideIcons.chevronLeft : LucideIcons.chevronRight,
            color: palette.sub,
            size: 20,
          ),
        ],
      ),
    );
  }
}
