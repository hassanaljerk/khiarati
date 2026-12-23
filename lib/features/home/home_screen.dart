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
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/progress_bar.dart';
import '../../core/widgets/segmented_progress_bar.dart';
import '../../core/widgets/app_tile.dart';
import '../../core/widgets/stat_tile.dart';
import '../../domain/entities/ai_generation_operation.dart';
import '../../domain/entities/bank_overview.dart';
import '../../domain/entities/daily_review.dart';
import '../../domain/entities/material.dart';
import '../../domain/entities/statistics.dart';
import '../../domain/entities/study_mode.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';
import '../ai_generation/generation_progress_screen.dart';
import '../exam/exam_setup_screen.dart';
import '../question_banks/bank_study_screen.dart';
import '../quiz/quiz_screen.dart';
import '../study_tools/bookmarks_screen.dart';
import '../study_tools/error_notebook_screen.dart';
import '../study_tools/flashcards_screen.dart';
import '../study_tools/notes_screen.dart';
import '../study_tools/terms_screen.dart';
import '../study_tools/true_false_screen.dart';
import '../subjects/choose_subject_screen.dart';
import '../subjects/new_subject_screen.dart';
import '../subjects/subject_picker_screen.dart';
import '../subjects/subject_widgets.dart';
import '../workspace/workspace_screen.dart';

/// The dashboard: the continue card, today's review and tools, materials,
/// recent banks and library counters.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AsyncValue<StatisticsSnapshot> statistics =
        ref.watch(statisticsProvider);
    final AsyncValue<DailyReview> review = ref.watch(dailyReviewProvider);
    final AsyncValue<List<MaterialOverview>> materials =
        ref.watch(materialsProvider);

    if (statistics.isLoading || materials.isLoading) {
      return Scaffold(
        backgroundColor: AppPalette.of(context).ground,
        body: const SafeArea(bottom: false, child: AppSkeletonList(rows: 4)),
      );
    }
    if (statistics.hasError || materials.hasError) {
      return Scaffold(
        backgroundColor: AppPalette.of(context).ground,
        body: SafeArea(
          bottom: false,
          child: _HomeError(
            onRetry: () {
              _refresh(ref);
            },
          ),
        ),
      );
    }

    final AppPalette palette = AppPalette.of(context);
    final StatisticsSnapshot snapshot = statistics.requireValue;
    final List<MaterialOverview> allMaterials = materials.requireValue;
    final DailyReview reviewValue = review.value ?? const DailyReview.empty();
    final MaterialOverview? continueMaterial =
        allMaterials.isEmpty ? null : allMaterials.first;
    final BankOverview? continueBank =
        continueMaterial == null && snapshot.banks.isNotEmpty
            ? snapshot.banks.first
            : null;

    final BankOverview? lastBank =
        snapshot.banks.isEmpty ? null : snapshot.banks.first;
    final List<BankOverview> incompleteBanks = snapshot.banks
        .where((BankOverview bank) => bank.isIncomplete)
        .toList(growable: false)
        .reversed
        .toList(growable: false);
    return AppPage(
      bottomSafe: false,
      bottom: AppButton(
        l10n.v2GenerateQuestions,
        key: const ValueKey<String>('home-generate-questions'),
        onPressed: () => _startGenerationFlow(context, ref),
      ),
      onRefresh: () async {
        _refresh(ref);
        try {
          await ref.read(statisticsProvider.future);
        } catch (_) {
          // The error branch of the provider renders the failure.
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
                  height: 1.5,
                ),
              ),
              Text(
                l10n.homeWelcomeSubtitle,
                style: TextStyle(
                  color: palette.sub,
                  fontSize: 15,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Icon(LucideIcons.target, size: 18, color: palette.primary),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      l10n.homeReadinessLabel(
                        formatPercent(
                          context,
                          snapshot.global.readiness.readiness,
                        ),
                      ),
                      style: TextStyle(
                        color: palette.sub,
                        fontSize: 13,
                        height: 1.5,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              AppProgressBar(
                value: snapshot.global.readiness.readiness,
                height: 6,
                color: palette.primary,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (lastBank == null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: AppTile(
              icon: LucideIcons.sparkles,
              title: l10n.v2HomeStartTitle,
              info: l10n.v2HomeStartBody,
              color: const Color(0xFF0F766E),
              onTap: () => _startGenerationFlow(context, ref),
            ),
          )
        else ...<Widget>[
          AppSectionTitle(l10n.v2HomeLastWorked),
          SubjectBankTile(
            bank: lastBank,
            onTap: () => _openV2Bank(context, ref, lastBank),
          ),
          if (incompleteBanks.isNotEmpty) ...<Widget>[
            AppSectionTitle(l10n.v2HomeIncomplete),
            for (final BankOverview bank in incompleteBanks)
              SubjectBankTile(
                bank: bank,
                onTap: () => _openV2Bank(context, ref, bank),
              ),
          ],
        ],
        const SizedBox(height: 12),
        StaggeredEntrance(
          index: 1,
          child: _HeroCard(
            material: continueMaterial,
            bank: continueBank,
            onContinue: () {
              if (continueMaterial != null) {
                _openMaterial(context, ref, continueMaterial);
              } else if (continueBank != null) {
                _openBank(context, ref, continueBank);
              }
            },
            onImport: () => _openImport(context, ref),
          ),
        ),
        AppSectionTitle(l10n.homeTodaySection),
        StaggeredEntrance(
          index: 2,
          child: Column(
            children: <Widget>[
              AppActionRow(
                key: const ValueKey<String>('home-daily-review'),
                icon: LucideIcons.calendarCheck,
                title: l10n.homeDailyReview,
                subtitle: reviewValue.isEmpty
                    ? l10n.homeNoDueTitle
                    : l10n.homeDueCount(reviewValue.dueCount),
                onTap: () => _startReview(context, ref, review.value),
              ),
              AppActionRow(
                key: const ValueKey<String>('home-error-notebook'),
                icon: LucideIcons.bookX,
                title: l10n.toolErrors,
                subtitle: l10n.homeErrorNotebookSubtitle,
                onTap: () => _openSubjectTool(
                  context,
                  ref,
                  l10n.toolErrors,
                  (SubjectChoice choice) => ErrorNotebookScreen(
                    bankId: choice.bankId,
                    bankTitle: choice.title,
                  ),
                ),
              ),
              AppActionRow(
                key: const ValueKey<String>('home-ai-generate'),
                icon: LucideIcons.sparkles,
                title: l10n.aiGenerationTitle,
                subtitle: l10n.homeAiGenerateSubtitle,
                onTap: () async {
                  await context.push<void>('/ai-generate');
                  _refresh(ref);
                },
              ),
              AppActionRow(
                key: const ValueKey<String>('home-import'),
                icon: LucideIcons.download,
                title: l10n.homeImportQuestions,
                subtitle: l10n.homeImportSubtitle,
                onTap: () => _openImport(context, ref),
              ),
            ],
          ),
        ),
        AppSectionTitle(l10n.homeMySubjectsSection),
        if (allMaterials.isEmpty)
          AppCard(
            child: Text(
              l10n.materialsEmptyBody,
              style: TextStyle(
                color: palette.sub,
                fontSize: 13,
                height: 1.5,
              ),
            ),
          )
        else
          for (int i = 0; i < allMaterials.length; i++)
            StaggeredEntrance(
              index: i + 2,
              child: AppActionRow(
                icon: LucideIcons.flaskConical,
                title: allMaterials[i].material.title,
                subtitle:
                    '${l10n.materialsBankCount(allMaterials[i].bankCount)} · '
                    '${l10n.banksQuestionCount(allMaterials[i].totalQuestions)}',
                onTap: () => _openMaterial(context, ref, allMaterials[i]),
              ),
            ),
        AppSectionTitle(l10n.homeToolsTitle),
        StaggeredEntrance(
          index: 3,
          child: _HomeTools(onDone: () => _refresh(ref)),
        ),
        AppSectionTitle(
          l10n.homeRecentBanksSection,
          action: TextButton(
            onPressed: () async {
              await context.push<void>('/banks');
              _refresh(ref);
            },
            child: Text(l10n.homeSeeAll),
          ),
        ),
        if (snapshot.banks.isEmpty)
          StaggeredEntrance(
            index: 4,
            child: EmptyState(
              icon: LucideIcons.libraryBig,
              title: l10n.homeEmptyTitle,
              body: l10n.homeEmptyBody,
              action: AppButton(
                l10n.homeImportQuestions,
                onPressed: () => _openImport(context, ref),
              ),
            ),
          )
        else
          for (int i = 0; i < snapshot.banks.take(6).length; i++)
            StaggeredEntrance(
              index: i,
              child: _SubjectCard(
                bank: snapshot.banks[i],
                onTap: () => _openBank(context, ref, snapshot.banks[i]),
              ),
            ),
        AppSectionTitle(l10n.homeOverallProgress),
        StaggeredEntrance(
          index: 5,
          child: _Metrics(global: snapshot.global),
        ),
      ],
    );
  }

  void _refresh(WidgetRef ref) {
    ref.invalidate(banksControllerProvider);
    ref.invalidate(statisticsProvider);
    ref.invalidate(statisticsForBankProvider);
    ref.invalidate(dailyReviewProvider);
    ref.invalidate(materialsProvider);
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

  Future<void> _openV2Bank(
    BuildContext context,
    WidgetRef ref,
    BankOverview bank,
  ) async {
    if (bank.isIncomplete) {
      final AiGenerationOperation? operation = await ref
          .read(aiGenerationOperationRepositoryProvider)
          .latestForBank(bank.bankId);
      if (operation != null && context.mounted) {
        await Navigator.of(context).push<void>(
          AppPageRoute<void>(
            builder: (_) => GenerationProgressScreen(
              operationId: operation.id,
              returnToRoot: true,
            ),
          ),
        );
        _refresh(ref);
        return;
      }
    }
    if (!context.mounted) return;
    await _openBank(context, ref, bank);
  }

  Future<void> _openImport(BuildContext context, WidgetRef ref) async {
    await context.push<void>('/import');
    _refresh(ref);
  }

  Future<void> _openMaterial(
    BuildContext context,
    WidgetRef ref,
    MaterialOverview overview,
  ) async {
    final int? id = overview.material.id;
    if (id == null) return;
    await Navigator.of(context).push<void>(
      AppPageRoute<void>(
        builder: (_) => WorkspaceScreen(
          materialId: id,
          initialTitle: overview.material.title,
        ),
      ),
    );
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

  Future<void> _openSubjectTool(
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

class _HeroCard extends StatelessWidget {
  const _HeroCard({
    required this.material,
    required this.bank,
    required this.onContinue,
    required this.onImport,
  });

  final MaterialOverview? material;
  final BankOverview? bank;
  final VoidCallback onContinue;
  final VoidCallback onImport;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool hasContent = material != null || bank != null;
    final String title =
        material?.material.title ?? bank?.title ?? l10n.homeEmptyTitle;
    final String subtitle;
    if (material != null) {
      subtitle = '${l10n.materialsBankCount(material!.bankCount)} · '
          '${l10n.banksQuestionCount(material!.totalQuestions)}';
    } else if (bank != null) {
      subtitle =
          '${l10n.subjectChaptersLectures(bank!.chapterCount, bank!.lectureCount)} · '
          '${l10n.banksQuestionCount(bank!.totalQuestions)}';
    } else {
      subtitle = l10n.homeEmptyBody;
    }
    return AppCard(
      color: AppPalette.subjectColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w700,
              height: 1.5,
            ),
          ),
          Text(
            subtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 16),
          AppButton(
            hasContent ? l10n.homeContinueStudy : l10n.homeImportQuestions,
            key: const ValueKey<String>('home-hero-action'),
            onPressed: hasContent ? onContinue : onImport,
          ),
        ],
      ),
    );
  }
}

class _HomeTools extends ConsumerWidget {
  const _HomeTools({required this.onDone});

  final VoidCallback onDone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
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
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final double width =
            box.maxWidth < 320 ? box.maxWidth : (box.maxWidth - 12) / 2;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: <Widget>[
            for (final tool in tools)
              SizedBox(
                width: width,
                child: AppCard(
                  onTap: () async {
                    final SubjectChoice? choice = await showSubjectPicker(
                      context,
                      featureTitle: tool.$2,
                    );
                    if (choice == null || !context.mounted) return;
                    await tool.$3(choice);
                    onDone();
                  },
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Icon(tool.$1, color: palette.primary),
                      const SizedBox(height: 16),
                      Text(
                        tool.$2,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: palette.text,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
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

class _SubjectCard extends StatelessWidget {
  const _SubjectCard({required this.bank, required this.onTap});

  final BankOverview bank;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    final Color accent = _accent(context, bank.progress);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        onTap: onTap,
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
                      color: palette.text,
                      height: 1.5,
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
                    height: 1.5,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${l10n.subjectChaptersLectures(bank.chapterCount, bank.lectureCount)} · '
              '${l10n.banksQuestionCount(bank.totalQuestions)}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                color: palette.sub,
                height: 1.5,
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
    );
  }

  Color _accent(BuildContext context, double progress) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    if (progress >= 0.6) return AppPalette.of(context).primary;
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
              accent: AppPalette.of(context).success,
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
      action: AppButton(l10n.commonRetry, onPressed: onRetry),
    );
  }
}
