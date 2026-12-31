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
import '../../domain/entities/question.dart';
import '../../domain/entities/question_stats.dart';
import '../../domain/entities/study_mode.dart';
import '../../domain/entities/study_plan.dart';
import '../../domain/services/mistake_status.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';
import '../quiz/quiz_screen.dart';

/// Active unreviewed mistakes for one bank (or across all banks).
class ErrorNotebookScreen extends ConsumerWidget {
  const ErrorNotebookScreen({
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
          AppHeader(title: l10n.errorsTitle),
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
    final List<MapEntry<Question, QuestionStats>> wrong =
        <MapEntry<Question, QuestionStats>>[];
    for (final Question question in data.questions) {
      final QuestionStats? stats =
          question.id == null ? null : data.statsByQuestionId[question.id];
      if (MistakeStatus.isUnreviewed(stats)) {
        wrong.add(MapEntry<Question, QuestionStats>(question, stats!));
      }
    }
    wrong.sort((MapEntry<Question, QuestionStats> a,
        MapEntry<Question, QuestionStats> b) {
      final int byWrong =
          b.value.incorrectAttempts.compareTo(a.value.incorrectAttempts);
      if (byWrong != 0) return byWrong;
      return (a.key.id ?? 0).compareTo(b.key.id ?? 0);
    });
    if (wrong.isEmpty) {
      return AppPage(
        children: <Widget>[
          AppHeader(title: l10n.errorsTitle),
          const SizedBox(height: 80),
          EmptyState(
            icon: LucideIcons.checkCheck,
            title: l10n.errorsEmptyTitle,
            body: l10n.errorsEmptyBody,
          ),
        ],
      );
    }
    return AppPage(
      bottom: AppButton(
        l10n.errorsReviewAll,
        onPressed: () => _startQuiz(
          context,
          ref,
          questions: <Question>[
            for (final MapEntry<Question, QuestionStats> entry in wrong)
              entry.key,
          ],
          title: bankTitle,
        ),
      ),
      children: <Widget>[
        AppHeader(title: l10n.errorsTitle),
        const SizedBox(height: 8),
        if (bankId == null && bankTitle.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              bankTitle,
              style: TextStyle(
                color: palette.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        Text(
          l10n.errorsSubtitle(wrong.length),
          style: TextStyle(color: palette.sub, fontSize: 13),
        ),
        const SizedBox(height: 12),
        for (final MapEntry<Question, QuestionStats> entry in wrong)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: AppCard(
              onTap: () => _startQuiz(
                context,
                ref,
                questions: <Question>[entry.key],
                title: l10n.errorsTitle,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  if (bankId == null)
                    Text(
                      titles[entry.key.bankId] ?? '',
                      style: TextStyle(
                        color: palette.primary,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  BidiText(
                    entry.key.text,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.text,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.errorsMissedTimes(entry.value.incorrectAttempts),
                    style: TextStyle(color: palette.sub, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  void _invalidate(WidgetRef ref) {
    final int? id = bankId;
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

  Future<void> _startQuiz(
    BuildContext context,
    WidgetRef ref, {
    required List<Question> questions,
    required String title,
  }) async {
    if (questions.isEmpty || !context.mounted) return;
    final bool randomOrder = ref.read(settingsControllerProvider).randomOrder;
    await Navigator.of(context).push<void>(
      AppPageRoute<void>(
        builder: (_) => QuizScreen(
          bankId: bankId ?? 0,
          bankTitle: title,
          mode: StudyMode.allQuestions,
          randomOrder: randomOrder,
          presetQuestions: questions,
        ),
      ),
    );
    _invalidate(ref);
  }
}
