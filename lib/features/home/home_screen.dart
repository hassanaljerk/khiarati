import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/theme/app_palette.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_page.dart';
import '../../core/widgets/app_section.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/progress_bar.dart';
import '../../domain/entities/ai_generation_operation.dart';
import '../../domain/entities/bank_overview.dart';
import '../../domain/entities/daily_review.dart';
import '../../domain/entities/material.dart';
import '../../domain/entities/statistics.dart';
import '../../domain/entities/study_mode.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';
import '../ai_generation/generation_progress_screen.dart';
import '../question_banks/bank_study_screen.dart';
import '../quiz/quiz_screen.dart';
import '../study_tools/error_notebook_screen.dart';
import '../study_tools/study_tools_screen.dart';
import '../subjects/choose_subject_screen.dart';
import '../subjects/new_subject_screen.dart';
import '../subjects/subject_picker_screen.dart';
import '../subjects/subject_style.dart';
import '../subjects/subject_widgets.dart';

/// Redesigned Home: only Today (two cards per row), a single Study Tools
/// container opening a dedicated tools screen, and the Last Activity section
/// at the bottom. Materials, banks and statistics live on their own screens.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    final AsyncValue<StatisticsSnapshot> statistics =
        ref.watch(statisticsProvider);
    final AsyncValue<DailyReview> review = ref.watch(dailyReviewProvider);
    final AsyncValue<List<MaterialOverview>> materials =
        ref.watch(materialsProvider);
    final AsyncValue<List<AiGenerationOperation>> incomplete =
        ref.watch(incompleteAiOperationsProvider);

    if (statistics.isLoading || materials.isLoading) {
      return Scaffold(
        backgroundColor: palette.ground,
        body: const SafeArea(bottom: false, child: AppSkeletonList(rows: 3)),
      );
    }
    if (statistics.hasError || materials.hasError) {
      return Scaffold(
        backgroundColor: palette.ground,
        body: const SafeArea(
          bottom: false,
          child: EmptyState(
            icon: LucideIcons.circleAlert,
            title: 'Error',
            body: 'Could not load your library.',
          ),
        ),
      );
    }
    final StatisticsSnapshot snapshot = statistics.requireValue;
    final DailyReview reviewValue = review.value ?? const DailyReview.empty();
    final BankOverview? lastBank =
        snapshot.banks.isEmpty ? null : snapshot.banks.first;
    final List<BankOverview> unfinishedBanks = snapshot.banks
        .where((BankOverview bank) => bank.isIncomplete)
        .toList(growable: false);
    final AiGenerationOperation? unfinished =
        incomplete.value == null || incomplete.value!.isEmpty
            ? null
            : incomplete.value!.first;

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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                l10n.appName,
                style: TextStyle(
                  color: palette.text,
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  height: 1.4,
                ),
              ),
              Text(
                l10n.homeWelcomeSubtitle,
                style: TextStyle(
                  color: palette.sub,
                  fontSize: 14,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
        AppSectionTitle(l10n.homeTodaySection),
        _todayRows(context, ref, l10n, reviewValue),
        const SizedBox(height: 6),
        StaggeredEntrance(
          index: 2,
          child: _StudyToolsContainer(
            onTap: () async {
              await Navigator.of(context).push<void>(
                AppPageRoute<void>(builder: (_) => const StudyToolsScreen()),
              );
              _refresh(ref);
            },
          ),
        ),
        AppSectionTitle(l10n.homeLastActivity),
        StaggeredEntrance(
          index: 3,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (unfinished != null)
                _UnfinishedOperationCard(
                  operation: unfinished,
                  onResume: () async {
                    await Navigator.of(context).push<void>(
                      AppPageRoute<void>(
                        builder: (_) => GenerationProgressScreen(
                          operationId: unfinished.id,
                          returnToRoot: true,
                        ),
                      ),
                    );
                    _refresh(ref);
                  },
                ),
              if (lastBank != null)
                _ContinueLearningCard(
                  bank: lastBank,
                  onContinue: () async {
                    await Navigator.of(context).push<void>(
                      AppPageRoute<void>(
                        builder: (_) => BankStudyScreen(
                          bankId: lastBank.bankId,
                          bankTitle: lastBank.title,
                        ),
                      ),
                    );
                    _refresh(ref);
                  },
                ),
              if (unfinishedBanks.isNotEmpty) ...<Widget>[
                const SizedBox(height: 4),
                AppSectionTitle(l10n.homeUnfinishedBanks),
                for (final BankOverview bank in unfinishedBanks.take(3))
                  SubjectBankTile(
                    bank: bank,
                    onTap: () async {
                      await Navigator.of(context).push<void>(
                        AppPageRoute<void>(
                          builder: (_) => BankStudyScreen(
                            bankId: bank.bankId,
                            bankTitle: bank.title,
                          ),
                        ),
                      );
                      _refresh(ref);
                    },
                  ),
              ],
              if (unfinished == null &&
                  lastBank == null &&
                  unfinishedBanks.isEmpty)
                AppCard(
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
                        l10n.homeNewMaterial,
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

  Widget _todayRows(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    DailyReview review,
  ) {
    final List<Widget> cards = <Widget>[
      _TodayCard(
        key: const ValueKey<String>('home-daily-review'),
        icon: LucideIcons.calendarCheck,
        title: l10n.homeDailyReview,
        subtitle: review.isEmpty
            ? l10n.homeNoDueTitle
            : l10n.homeDueCount(review.dueCount),
        color: const Color(0xFF0F766E),
        onTap: () => _startReview(context, ref, review),
      ),
      _TodayCard(
        key: const ValueKey<String>('home-error-notebook'),
        icon: LucideIcons.bookX,
        title: l10n.toolErrors,
        subtitle: l10n.homeErrorNotebookSubtitle,
        color: const Color(0xFFB45309),
        onTap: () => _openTool(
          context,
          ref,
          l10n.toolErrors,
          (SubjectChoice choice) => ErrorNotebookScreen(
            bankId: choice.bankId,
            bankTitle: choice.title,
          ),
        ),
      ),
      _TodayCard(
        key: const ValueKey<String>('home-import'),
        icon: LucideIcons.download,
        title: l10n.homeImportQuestions,
        subtitle: l10n.homeImportSubtitle,
        color: const Color(0xFF4F46E5),
        onTap: () async {
          await context.push<void>('/import');
          _refresh(ref);
        },
      ),
      _TodayCard(
        key: const ValueKey<String>('home-generate-questions'),
        icon: LucideIcons.sparkles,
        title: l10n.v2GenerateQuestions,
        subtitle: l10n.homeAiGenerateSubtitle,
        color: const Color(0xFF7C3AED),
        onTap: () => _startGenerationFlow(context, ref),
      ),
    ];
    if (MediaQuery.sizeOf(context).width < 320) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (int i = 0; i < cards.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Reveal(order: i, child: cards[i]),
            ),
        ],
      );
    }
    return Column(
      children: <Widget>[
        for (int i = 0; i < cards.length; i += 2)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Expanded(child: Reveal(order: i, child: cards[i])),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Reveal(
                      order: i + 1,
                      child: i + 1 < cards.length
                          ? cards[i + 1]
                          : const SizedBox.shrink(),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  void _refresh(WidgetRef ref) {
    ref.invalidateLibraryCaches();
  }

  Future<void> _startGenerationFlow(BuildContext context, WidgetRef ref) async {
    final List<MaterialOverview>? all = ref.read(materialsProvider).value;
    if (all == null || all.isEmpty) {
      await Navigator.of(context).push<void>(
        AppPageRoute<void>(builder: (_) => const NewSubjectScreen()),
      );
    } else {
      await Navigator.of(context).push<void>(
        AppPageRoute<void>(builder: (_) => const ChooseSubjectScreen()),
      );
    }
    _refresh(ref);
  }

  Future<void> _openTool(
    BuildContext context,
    WidgetRef ref,
    String featureTitle,
    Widget Function(SubjectChoice choice) builder,
  ) async {
    final SubjectChoice? choice = await showSubjectPicker(
      context,
      featureTitle: featureTitle,
    );
    if (choice == null || !context.mounted) return;
    await Navigator.of(context).push<void>(
      AppPageRoute<void>(builder: (_) => builder(choice)),
    );
    _refresh(ref);
  }

  Future<void> _startReview(
    BuildContext context,
    WidgetRef ref,
    DailyReview review,
  ) async {
    if (review.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).homeNoDueTitle)),
      );
      return;
    }
    await Navigator.of(context).push(
      AppPageRoute<void>(
        builder: (_) => QuizScreen(
          bankId: 0,
          bankTitle: AppLocalizations.of(context).homeTodayReview,
          mode: StudyMode.smartRetry,
          randomOrder: false,
          presetQuestions: review.questions,
        ),
      ),
    );
    _refresh(ref);
  }
}

class _TodayCard extends StatelessWidget {
  const _TodayCard({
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

class _StudyToolsContainer extends StatelessWidget {
  const _StudyToolsContainer({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    return AppCard(
      key: const ValueKey<String>('home-study-tools'),
      onTap: onTap,
      color: palette.primary,
      padding: const EdgeInsets.all(16),
      child: Row(
        children: <Widget>[
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              LucideIcons.layers,
              color: palette.onPrimary,
              size: 24,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  l10n.homeToolsTitle,
                  style: TextStyle(
                    color: palette.onPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  l10n.homeStudyToolsSubtitle,
                  style: TextStyle(
                    color: palette.onPrimary.withValues(alpha: 0.8),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          Icon(
            Directionality.of(context) == TextDirection.rtl
                ? LucideIcons.chevronLeft
                : LucideIcons.chevronRight,
            color: palette.onPrimary,
            size: 20,
          ),
        ],
      ),
    );
  }
}

class _UnfinishedOperationCard extends StatelessWidget {
  const _UnfinishedOperationCard({
    required this.operation,
    required this.onResume,
  });

  final AiGenerationOperation operation;
  final VoidCallback onResume;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    final double progress = operation.requestedCount <= 0
        ? 0
        : (operation.generatedCount / operation.requestedCount)
            .clamp(0.0, 1.0)
            .toDouble();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        color: palette.tint(const Color(0xFFB45309)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Icon(
                  LucideIcons.rotateCcw,
                  color: Color(0xFFB45309),
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.homeUnfinishedTitle,
                    style: TextStyle(
                      color: palette.text,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              operation.bankTitle.isEmpty
                  ? operation.materialTitle
                  : operation.bankTitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: palette.text,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              l10n.homeUnfinishedBody(
                operation.generatedCount,
                operation.requestedCount,
              ),
              style: TextStyle(color: palette.sub, fontSize: 12),
            ),
            const SizedBox(height: 8),
            AppProgressBar(
              value: progress,
              height: 6,
              color: const Color(0xFFB45309),
            ),
            const SizedBox(height: 10),
            AppButton(l10n.homeResume, onPressed: onResume),
          ],
        ),
      ),
    );
  }
}

class _ContinueLearningCard extends StatelessWidget {
  const _ContinueLearningCard({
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
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: palette.tint(info.color),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(info.icon, color: info.color, size: 21),
              ),
              const SizedBox(width: 10),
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
                      ),
                    ),
                    Text(
                      '${bank.materialTitle} · ${subjectKindLabelFor(context, l10n, kind)}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: palette.sub, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '${l10n.banksQuestionCount(bank.totalQuestions)} · '
            '${formatRelativeTime(context, l10n, bank.updatedAt)}',
            style: TextStyle(color: palette.sub, fontSize: 12),
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  l10n.banksStatsLine(
                    bank.masteredQuestions,
                    bank.totalQuestions,
                  ),
                  style: TextStyle(color: palette.sub, fontSize: 12),
                ),
              ),
              Text(
                formatPercent(context, bank.progress),
                style: TextStyle(
                  color: masteryColor(
                    bank.attemptedQuestions == 0 ? null : bank.progress,
                  ),
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          AppProgressBar(
            value: bank.progress,
            height: 6,
            color: masteryColor(
              bank.attemptedQuestions == 0 ? null : bank.progress,
            ),
          ),
          const SizedBox(height: 10),
          AppButton(l10n.homeContinue, onPressed: onContinue),
        ],
      ),
    );
  }
}
