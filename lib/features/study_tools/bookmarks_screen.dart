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
import '../../core/widgets/empty_state.dart';
import '../../domain/entities/question.dart';
import '../../domain/entities/study_mode.dart';
import '../../domain/entities/study_plan.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';
import '../quiz/quiz_screen.dart';

/// Bookmarked questions of one subject or All Subjects in the approved design.
class BookmarksScreen extends ConsumerWidget {
  const BookmarksScreen({
    super.key,
    required this.bankId,
    required this.bankTitle,
  });

  final int? bankId;
  final String bankTitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    final AsyncValue<StudyPlan> plan = bankId == null
        ? ref.watch(allStudyPlanProvider)
        : ref.watch(studyPlanProvider(bankId!));
    final Set<int> bookmarked =
        ref.watch(activeBookmarkedIdsProvider(bankId)).value ?? const <int>{};
    final Map<int, String> titles =
        ref.watch(bankTitlesProvider).value ?? const <int, String>{};

    if (plan.isLoading) {
      return Scaffold(
        backgroundColor: palette.ground,
        body: const SafeArea(child: AppSkeletonList()),
      );
    }
    if (plan.hasError) {
      return AppPage(
        children: <Widget>[
          AppHeader(title: l10n.bookmarksTitle),
          EmptyState(
            icon: LucideIcons.circleAlert,
            title: l10n.commonError,
            body: l10n.errorUnexpected,
            action: AppButton(
              l10n.commonRetry,
              onPressed: () => _invalidate(ref),
            ),
          ),
        ],
      );
    }
    final StudyPlan data = plan.requireValue;
    final List<Question> questions = data.questions
        .where((Question q) => q.id != null && bookmarked.contains(q.id))
        .toList(growable: false);
    if (questions.isEmpty) {
      return AppPage(
        children: <Widget>[
          AppHeader(title: l10n.bookmarksTitle),
          const SizedBox(height: 80),
          EmptyState(
            icon: LucideIcons.bookmark,
            title: l10n.bookmarksEmptyTitle,
            body: l10n.bookmarksEmptyBody,
          ),
        ],
      );
    }
    return AppPage(
      bottom: AppButton(
        l10n.bookmarksStudy,
        onPressed: () => _study(context, ref, questions),
      ),
      children: <Widget>[
        AppHeader(title: l10n.bookmarksTitle),
        const SizedBox(height: 8),
        Text(
          l10n.bookmarksSubtitle(questions.length),
          style: TextStyle(color: palette.sub, fontSize: 13),
        ),
        const SizedBox(height: 12),
        for (final Question question in questions)
          _BookmarkCard(
            question: question,
            sourceTitle: bankId == null ? (titles[question.bankId] ?? '') : '',
            onRemove: () => _remove(context, ref, question.id!),
          ),
      ],
    );
  }

  void _invalidate(WidgetRef ref) {
    final int? id = bankId;
    ref.invalidate(activeBookmarkedIdsProvider(id));
    ref.invalidate(activeBookmarkedIdsProvider(null));
    if (id != null) {
      ref.invalidate(studyPlanProvider(id));
      ref.invalidate(curriculumProvider(id));
    } else {
      ref.invalidate(allStudyPlanProvider);
    }
    ref.invalidate(banksControllerProvider);
    ref.invalidate(statisticsProvider);
    ref.invalidate(statisticsForBankProvider);
    ref.invalidate(dailyReviewProvider);
  }

  Future<void> _remove(
    BuildContext context,
    WidgetRef ref,
    int questionId,
  ) async {
    await ref.read(studyToolsRepositoryProvider).toggleBookmark(questionId);
    _invalidate(ref);
    if (!context.mounted) return;
    showAppSnack(context, AppLocalizations.of(context).bookmarkRemoved);
  }

  Future<void> _study(
    BuildContext context,
    WidgetRef ref,
    List<Question> questions,
  ) async {
    if (questions.isEmpty) return;
    final bool randomOrder = ref.read(settingsControllerProvider).randomOrder;
    await Navigator.of(context).push<void>(
      AppPageRoute<void>(
        builder: (_) => QuizScreen(
          bankId: bankId ?? 0,
          bankTitle: bankTitle,
          mode: StudyMode.allQuestions,
          randomOrder: randomOrder,
          presetQuestions: questions,
        ),
      ),
    );
    _invalidate(ref);
  }
}

class _BookmarkCard extends StatelessWidget {
  const _BookmarkCard({
    required this.question,
    required this.sourceTitle,
    required this.onRemove,
  });

  final Question question;
  final String sourceTitle;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  if (sourceTitle.isNotEmpty)
                    Text(
                      sourceTitle,
                      style: TextStyle(
                        color: palette.primary,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  BidiText(
                    question.text,
                    style: TextStyle(
                      color: palette.text,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      height: 1.4,
                    ),
                  ),
                  if (question.correctAnswerText != null) ...<Widget>[
                    const SizedBox(height: 6),
                    BidiText(
                      l10n.quizCorrectAnswer(question.correctAnswerText!),
                      style: TextStyle(color: palette.sub, fontSize: 12),
                    ),
                  ],
                ],
              ),
            ),
            IconButton(
              tooltip: l10n.bookmarkRemove,
              onPressed: onRemove,
              icon: Icon(
                LucideIcons.bookmarkMinus,
                size: 20,
                color: palette.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
