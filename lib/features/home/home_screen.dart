import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/progress_bar.dart';
import '../../core/widgets/segmented_progress_bar.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/stat_tile.dart';
import '../../domain/entities/bank_overview.dart';
import '../../domain/entities/daily_review.dart';
import '../../domain/entities/statistics.dart';
import '../../domain/entities/study_mode.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';
import '../question_banks/bank_study_screen.dart';
import '../exam/exam_setup_screen.dart';
import '../quiz/quiz_screen.dart';
import '../study_tools/bookmarks_screen.dart';
import '../study_tools/error_notebook_screen.dart';
import '../study_tools/flashcards_screen.dart';
import '../study_tools/notes_screen.dart';
import '../study_tools/terms_screen.dart';
import '../study_tools/true_false_screen.dart';
import '../subjects/subject_picker_screen.dart';

/// The dashboard: readiness, today's cross-subject Smart Review, subjects and
/// library counters.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AsyncValue<StatisticsSnapshot> statistics =
        ref.watch(statisticsProvider);
    final AsyncValue<DailyReview> review = ref.watch(dailyReviewProvider);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: statistics.when(
          loading: () => const AppSkeletonList(rows: 4),
          error: (Object error, StackTrace stack) => _HomeError(
            onRetry: () {
              ref.invalidate(banksControllerProvider);
              ref.invalidate(statisticsProvider);
              ref.invalidate(statisticsForBankProvider);
              ref.invalidate(dailyReviewProvider);
            },
          ),
          data: (StatisticsSnapshot snapshot) => RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(banksControllerProvider);
              ref.invalidate(statisticsProvider);
              ref.invalidate(statisticsForBankProvider);
              ref.invalidate(dailyReviewProvider);
              try {
                await ref.read(statisticsProvider.future);
              } catch (_) {
                // The error branch of the provider renders the failure.
              }
            },
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                AppTheme.pagePadding,
                20,
                AppTheme.pagePadding,
                28,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  StaggeredEntrance(
                    index: 0,
                    child: _Header(
                      readiness: snapshot.global.readiness.readiness,
                      onImport: () => _openImport(context, ref),
                    ),
                  ),
                  const SizedBox(height: 10),
                  StaggeredEntrance(
                    index: 1,
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        key: const ValueKey<String>('home-ai-generate'),
                        onPressed: () async {
                          await context.push<void>('/ai-generate');
                          _refresh(ref);
                        },
                        icon: const Icon(LucideIcons.sparkles, size: 18),
                        label: Text(l10n.aiGenerationTitle),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  StaggeredEntrance(
                    index: 2,
                    child: _ReviewCard(
                      review: review.value ?? const DailyReview.empty(),
                      onStart: () => _startReview(context, ref, review.value),
                    ),
                  ),
                  const SizedBox(height: 20),
                  StaggeredEntrance(
                    index: 3,
                    child: SectionHeader(title: l10n.homeToolsTitle),
                  ),
                  const SizedBox(height: 10),
                  StaggeredEntrance(
                    index: 3,
                    child: _HomeTools(onDone: () => _refresh(ref)),
                  ),
                  const SizedBox(height: 20),
                  StaggeredEntrance(
                    index: 4,
                    child: SectionHeader(
                      title: l10n.homeRecentBanks,
                      action: TextButton(
                        onPressed: () async {
                          await context.push<void>('/banks');
                          _refresh(ref);
                        },
                        child: Text(l10n.homeSeeAll),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (snapshot.banks.isEmpty)
                    StaggeredEntrance(
                      index: 4,
                      child: EmptyState(
                        icon: LucideIcons.libraryBig,
                        title: l10n.homeEmptyTitle,
                        body: l10n.homeEmptyBody,
                        action: FilledButton.icon(
                          onPressed: () => _openImport(context, ref),
                          icon: const Icon(LucideIcons.download, size: 18),
                          label: Text(l10n.homeImportQuestions),
                        ),
                      ),
                    )
                  else
                    for (int i = 0; i < snapshot.banks.take(6).length; i++)
                      StaggeredEntrance(
                        index: i,
                        child: PressScale(
                          child: _SubjectCard(
                            bank: snapshot.banks[i],
                            onTap: () =>
                                _openBank(context, ref, snapshot.banks[i]),
                          ),
                        ),
                      ),
                  const SizedBox(height: AppTheme.sectionGap),
                  StaggeredEntrance(
                    index: 5,
                    child: _Metrics(global: snapshot.global),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _refresh(WidgetRef ref) {
    ref.invalidate(banksControllerProvider);
    ref.invalidate(statisticsProvider);
    ref.invalidate(statisticsForBankProvider);
    ref.invalidate(dailyReviewProvider);
  }

  Future<void> _openImport(BuildContext context, WidgetRef ref) async {
    await context.push<void>('/import');
    _refresh(ref);
  }

  Future<void> _openBank(
    BuildContext context,
    WidgetRef ref,
    BankOverview bank,
  ) async {
    await Navigator.of(context).push<void>(
      AppPageRoute<void>(
        builder: (_) => BankStudyScreen(
          bankId: bank.bankId,
          bankTitle: bank.title,
        ),
      ),
    );
    _refresh(ref);
  }

  Future<void> _startReview(
    BuildContext context,
    WidgetRef ref,
    DailyReview? review,
  ) async {
    if (review == null || review.isEmpty) {
      showAppSnack(context, AppLocalizations.of(context).homeNoDueTitle);
      return;
    }
    final AppLocalizations l10n = AppLocalizations.of(context);
    await Navigator.of(context).push(
      AppPageRoute<void>(
        builder: (_) => QuizScreen(
          bankId: 0,
          bankTitle: l10n.homeTodayReview,
          mode: StudyMode.smartRetry,
          randomOrder: false,
          presetQuestions: review.questions,
        ),
      ),
    );
    _refresh(ref);
  }
}

class _HomeTools extends ConsumerWidget {
  const _HomeTools({required this.onDone});

  final VoidCallback onDone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final List<(IconData, String, Future<void> Function(SubjectChoice))> tools =
        <(IconData, String, Future<void> Function(SubjectChoice))>[
      (
        LucideIcons.layers,
        l10n.toolFlashcards,
        (SubjectChoice c) async => _push(
              context,
              FlashcardsScreen(bankId: c.bankId, bankTitle: c.title),
            ),
      ),
      (
        LucideIcons.notebookPen,
        l10n.toolErrors,
        (SubjectChoice c) async => _push(
              context,
              ErrorNotebookScreen(bankId: c.bankId, bankTitle: c.title),
            ),
      ),
      (
        LucideIcons.stickyNote,
        l10n.toolNotes,
        (SubjectChoice c) async => _push(
              context,
              NotesScreen(bankId: c.bankId, bankTitle: c.title),
            ),
      ),
      (
        LucideIcons.bookmark,
        l10n.toolBookmarks,
        (SubjectChoice c) async => _push(
              context,
              BookmarksScreen(bankId: c.bankId, bankTitle: c.title),
            ),
      ),
      (
        LucideIcons.circleCheck,
        l10n.toolTrueFalse,
        (SubjectChoice c) async => _push(
              context,
              TrueFalseScreen(bankId: c.bankId, bankTitle: c.title),
            ),
      ),
      (
        LucideIcons.languages,
        l10n.toolTerms,
        (SubjectChoice c) async => _push(
              context,
              TermsScreen(bankId: c.bankId, bankTitle: c.title),
            ),
      ),
      (
        LucideIcons.timer,
        l10n.toolExam,
        (SubjectChoice c) async => _push(
              context,
              ExamSetupScreen(bankId: c.bankId, bankTitle: c.title),
            ),
      ),
      (
        LucideIcons.brain,
        l10n.toolSmartReview,
        (SubjectChoice c) => _startSmartReview(context, ref, c),
      ),
    ];
    final double extent = 90 *
        MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.8).toDouble();
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: tools.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
        mainAxisExtent: extent,
      ),
      itemBuilder: (BuildContext context, int index) {
        final (
          IconData icon,
          String label,
          Future<void> Function(SubjectChoice) onTap
        ) = tools[index];
        return Padding(
          padding: const EdgeInsets.all(2),
          child: DecoratedBox(
            decoration: ShapeDecoration(
              color: Theme.of(context).colorScheme.surface,
              shape: const StadiumBorder(),
              shadows: AppTheme.floatingShadow,
            ),
            child: Material(
              color: Colors.transparent,
              shape: const StadiumBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () async {
                  final SubjectChoice? choice = await showSubjectPicker(
                    context,
                    featureTitle: label,
                  );
                  if (choice == null || !context.mounted) return;
                  await onTap(choice);
                  onDone();
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 8,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Icon(
                        icon,
                        size: 22,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                      const SizedBox(height: 6),
                      Flexible(
                        child: Text(
                          label,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _push(BuildContext context, Widget screen) async {
    await Navigator.of(context).push(
      AppPageRoute<void>(builder: (_) => screen),
    );
  }

  Future<void> _startSmartReview(
    BuildContext context,
    WidgetRef ref,
    SubjectChoice choice,
  ) async {
    if (choice.bankId != null) {
      await _push(
        context,
        QuizScreen(
          bankId: choice.bankId!,
          bankTitle: choice.title,
          mode: StudyMode.smartRetry,
          randomOrder: false,
        ),
      );
      return;
    }
    final DailyReview review = await ref.read(dailyReviewProvider.future);
    if (review.isEmpty) {
      if (context.mounted) {
        showAppSnack(context, AppLocalizations.of(context).homeNoDueTitle);
      }
      return;
    }
    if (!context.mounted) return;
    await _push(
      context,
      QuizScreen(
        bankId: 0,
        bankTitle: AppLocalizations.of(context).homeTodayReview,
        mode: StudyMode.smartRetry,
        randomOrder: false,
        presetQuestions: review.questions,
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.readiness, required this.onImport});

  final double readiness;
  final VoidCallback onImport;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final String percent = formatPercent(context, readiness);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    l10n.homeWelcomeBack,
                    style: Theme.of(context)
                        .textTheme
                        .headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    l10n.homeReadinessLabel(percent),
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: l10n.homeImportQuestions,
              onPressed: onImport,
              icon: const Icon(LucideIcons.download),
            ),
          ],
        ),
        const SizedBox(height: 6),
        AppProgressBar(value: readiness, height: 6),
      ],
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({required this.review, required this.onStart});

  final DailyReview review;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color cardColor = isDark ? const Color(0xFF22424F) : AppTheme.ink;
    final Color accentText = isDark ? const Color(0xFFE8F1F2) : AppTheme.ink;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 22),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            l10n.homeTodayReview,
            style: const TextStyle(color: Color(0xFFA7D8D0), fontSize: 14),
          ),
          const SizedBox(height: 10),
          if (review.isEmpty) ...<Widget>[
            Text(
              l10n.homeNoDueTitle,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.homeNoDueBody,
              style: const TextStyle(color: Color(0xFFCBDDE0), fontSize: 14),
            ),
          ] else ...<Widget>[
            Text(
              l10n.homeDueQuestions(review.dueCount),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 26,
                fontWeight: FontWeight.w700,
                height: 1.3,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.homeDueWrong(review.wrongCount),
              style: const TextStyle(color: Color(0xFFCBDDE0), fontSize: 14),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: const ValueKey<String>('home-start-review'),
                onPressed: onStart,
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.accent,
                  foregroundColor: accentText,
                ),
                child: Text(l10n.homeStartReview),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SubjectCard extends StatelessWidget {
  const _SubjectCard({required this.bank, required this.onTap});

  final BankOverview bank;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Color accent = _accent(context, bank.progress);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        bank.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: scheme.onSurface,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      formatPercent(context, bank.progress),
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: accent,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${l10n.subjectChaptersLectures(bank.chapterCount, bank.lectureCount)} · ${l10n.banksQuestionCount(bank.totalQuestions)}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                ),
                const SizedBox(height: 10),
                SegmentedProgressBar(
                  breakdown: bank.progressBreakdown,
                  height: 6,
                  completedColorOverride: accent,
                  initialColorOverride: Color.lerp(accent, Colors.white, 0.45),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Color _accent(BuildContext context, double progress) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    if (progress >= 0.6) return Theme.of(context).colorScheme.primary;
    if (progress >= 0.35) {
      return isDark ? const Color(0xFFF59E0B) : const Color(0xFFB45309);
    }
    return isDark ? const Color(0xFFA78BFA) : const Color(0xFF6D4AA8);
  }
}

class _Metrics extends StatelessWidget {
  const _Metrics({required this.global});

  final GlobalStatistics global;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Column(
      children: <Widget>[
        StatTileRow(
          children: <Widget>[
            StatTile(
              icon: LucideIcons.circleHelp,
              label: l10n.homeTotalQuestions,
              value: '${global.totalQuestions}',
            ),
            StatTile(
              icon: LucideIcons.library,
              label: l10n.homeTotalBanks,
              value: '${global.totalBanks}',
            ),
          ],
        ),
        const SizedBox(height: 12),
        StatTileRow(
          children: <Widget>[
            StatTile(
              icon: LucideIcons.circleCheck,
              label: l10n.homeMastered,
              value: '${global.masteredQuestions}',
              accent: AppTheme.success,
            ),
            StatTile(
              icon: LucideIcons.clock,
              label: l10n.homeRemaining,
              value: '${global.remainingQuestions}',
            ),
          ],
        ),
      ],
    );
  }
}

class _HomeError extends StatelessWidget {
  const _HomeError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return EmptyState(
      icon: LucideIcons.circleAlert,
      title: l10n.commonError,
      body: l10n.errorUnexpected,
      action: FilledButton(onPressed: onRetry, child: Text(l10n.commonRetry)),
    );
  }
}
