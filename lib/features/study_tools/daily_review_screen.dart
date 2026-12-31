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
import '../../core/widgets/empty_state.dart';
import '../../domain/entities/daily_review.dart';
import '../../domain/entities/question.dart';
import '../../domain/entities/study_mode.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';
import '../quiz/quiz_screen.dart';

/// Dedicated destination for questions that are due according to the existing
/// spaced-review schedule. It never invents a new scheduling algorithm and is
/// intentionally separate from the Mistakes Notebook.
class DailyReviewScreen extends ConsumerWidget {
  const DailyReviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    final AsyncValue<DailyReview> review = ref.watch(dailyReviewProvider);

    return AppPage(
      bottom: review.value == null || review.value!.isEmpty
          ? null
          : AppButton(
              l10n.homeStartReview,
              key: const ValueKey<String>('daily-review-start'),
              onPressed: () => _startReview(context, ref, review.value!),
            ),
      onRefresh: () async {
        ref.invalidate(dailyReviewProvider);
        try {
          await ref.read(dailyReviewProvider.future);
        } catch (_) {
          // Rendered by the error branch.
        }
      },
      children: <Widget>[
        AppHeader(title: l10n.dailyReviewTitle),
        Text(
          l10n.dailyReviewIntro,
          style: TextStyle(color: palette.sub, fontSize: 13, height: 1.5),
        ),
        const SizedBox(height: 12),
        ...review.when(
          loading: () => <Widget>[
            const AppSkeleton(height: 110),
            const SizedBox(height: 12),
            const AppSkeleton(height: 72),
          ],
          error: (Object error, StackTrace stack) => <Widget>[
            EmptyState(
              icon: LucideIcons.circleAlert,
              title: l10n.commonError,
              body: l10n.errorUnexpected,
              action: AppButton(
                l10n.commonRetry,
                onPressed: () => ref.invalidate(dailyReviewProvider),
              ),
            ),
          ],
          data: (DailyReview data) {
            if (data.isEmpty) {
              return <Widget>[
                const SizedBox(height: 40),
                EmptyState(
                  icon: LucideIcons.checkCheck,
                  title: l10n.homeNoDueTitle,
                  body: l10n.homeNoDueBody,
                ),
              ];
            }
            return <Widget>[
              AppCard(
                color: palette.tint(palette.primary),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Icon(
                          LucideIcons.calendarCheck,
                          color: palette.primary,
                          size: 22,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            l10n.dailyReviewSummary(data.dueCount),
                            style: TextStyle(
                              color: palette.text,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (data.wrongCount > 0) ...<Widget>[
                      const SizedBox(height: 6),
                      Text(
                        l10n.dailyReviewWrongCount(data.wrongCount),
                        style: TextStyle(
                          color: palette.sub,
                          fontSize: 12,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              AppSectionTitle(l10n.homeDueQuestions(data.dueCount)),
              for (int i = 0; i < data.questions.length && i < 20; i++)
                Reveal(
                  order: i,
                  child: _DueQuestionCard(question: data.questions[i]),
                ),
              if (data.questions.length > 20)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    l10n.homeDueQuestions(data.questions.length),
                    style: TextStyle(color: palette.sub, fontSize: 12),
                  ),
                ),
            ];
          },
        ),
      ],
    );
  }

  Future<void> _startReview(
    BuildContext context,
    WidgetRef ref,
    DailyReview review,
  ) async {
    if (review.isEmpty || !context.mounted) return;
    await Navigator.of(context).push<void>(
      AppPageRoute<void>(
        builder: (_) => QuizScreen(
          bankId: 0,
          bankTitle: AppLocalizations.of(context).dailyReviewTitle,
          mode: StudyMode.smartRetry,
          randomOrder: false,
          presetQuestions: review.questions,
        ),
      ),
    );
    ref.invalidateLibraryCaches();
  }
}

class _DueQuestionCard extends StatelessWidget {
  const _DueQuestionCard({required this.question});

  final Question question;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Icon(LucideIcons.circleHelp, color: palette.primary, size: 19),
            const SizedBox(width: 10),
            Expanded(
              child: BidiText(
                question.text,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: palette.text,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  height: 1.4,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
