import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bidi_text.dart';
import '../../core/widgets/empty_state.dart';
import '../../domain/entities/question.dart';
import '../../domain/entities/study_mode.dart';
import '../../domain/entities/study_plan.dart';
import '../../l10n/app_localizations.dart';
import '../quiz/quiz_screen.dart';
import '../../ui/motion/motion.dart';

/// Bookmarked questions of one subject or All Subjects. Favorites reference the
/// original questions; removing a bookmark never deletes the question/history.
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
    final AsyncValue<StudyPlan> plan = bankId == null
        ? ref.watch(allStudyPlanProvider)
        : ref.watch(studyPlanProvider(bankId!));
    final Set<int> bookmarked =
        ref.watch(activeBookmarkedIdsProvider(bankId)).value ?? const <int>{};
    final Map<int, String> titles =
        ref.watch(bankTitlesProvider).value ?? const <int, String>{};
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.bookmarksTitle)),
      body: plan.when(
        loading: () => const AppSkeletonList(),
        error: (Object error, StackTrace stack) => EmptyState(
          icon: LucideIcons.circleAlert,
          title: l10n.commonError,
          body: l10n.errorUnexpected,
          action: FilledButton(
            onPressed: () => _invalidate(ref),
            child: Text(l10n.commonRetry),
          ),
        ),
        data: (StudyPlan data) {
          final List<Question> questions = data.questions
              .where((Question q) => q.id != null && bookmarked.contains(q.id))
              .toList(growable: false);
          if (questions.isEmpty) {
            return EmptyState(
              icon: LucideIcons.bookmark,
              title: l10n.bookmarksEmptyTitle,
              body: l10n.bookmarksEmptyBody,
            );
          }
          return Column(
            children: <Widget>[
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    AppTheme.pagePadding,
                    12,
                    AppTheme.pagePadding,
                    16,
                  ),
                  children: <Widget>[
                    Text(
                      l10n.bookmarksSubtitle(questions.length),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                    ),
                    const SizedBox(height: 12),
                    for (final Question question in questions)
                      _BookmarkCard(
                        question: question,
                        sourceTitle: bankId == null
                            ? (titles[question.bankId] ?? '')
                            : '',
                        onRemove: () => _remove(context, ref, question.id!),
                      ),
                  ],
                ),
              ),
              SafeArea(
                top: false,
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
                      onPressed: () => _study(context, ref, questions),
                      child: Text(l10n.bookmarksStudy),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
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
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).bookmarkRemoved)),
      );
  }

  Future<void> _study(
    BuildContext context,
    WidgetRef ref,
    List<Question> questions,
  ) async {
    if (questions.isEmpty) return;
    final bool randomOrder = ref.read(settingsControllerProvider).randomOrder;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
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
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(20, 14, 8, 14),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(20),
      ),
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
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: scheme.primary,
                    ),
                  ),
                BidiText(
                  question.text,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    height: 1.4,
                  ),
                ),
                if (question.correctAnswerText != null) ...<Widget>[
                  const SizedBox(height: 6),
                  BidiText(
                    l10n.quizCorrectAnswer(question.correctAnswerText!),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            tooltip: l10n.bookmarkRemove,
            onPressed: onRemove,
            icon: const Icon(
              LucideIcons.bookmarkMinus,
              size: 20,
              color: AppTheme.accent,
            ),
          ),
        ],
      ),
    );
  }
}
