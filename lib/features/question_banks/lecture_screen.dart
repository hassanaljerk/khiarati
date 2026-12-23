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
import '../../core/widgets/segmented_progress_bar.dart';
import '../../domain/entities/curriculum.dart';
import '../../domain/entities/progress_breakdown.dart';
import '../../domain/entities/question.dart';
import '../../domain/entities/question_stats.dart';
import '../../domain/entities/study_mode.dart';
import '../../domain/entities/study_plan.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';
import '../quiz/quiz_screen.dart';
import 'question_picker_screen.dart';

/// One lecture in the approved design: linked questions, progress and study.
class LectureScreen extends ConsumerWidget {
  const LectureScreen({
    super.key,
    required this.bankId,
    required this.bankTitle,
    required this.lecture,
  });

  final int bankId;
  final String bankTitle;
  final Lecture lecture;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    final AsyncValue<StudyPlan> plan = ref.watch(studyPlanProvider(bankId));
    final int? lectureId = lecture.id;

    return plan.when(
      loading: () => Scaffold(
        backgroundColor: palette.ground,
        body: const SafeArea(child: AppSkeletonList()),
      ),
      error: (Object error, StackTrace stack) => AppPage(
        children: <Widget>[
          AppHeader(title: lecture.title),
          EmptyState(
            icon: LucideIcons.circleAlert,
            title: l10n.commonError,
            body: l10n.errorUnexpected,
            action: AppButton(
              l10n.commonRetry,
              onPressed: () => ref.invalidate(studyPlanProvider(bankId)),
            ),
          ),
        ],
      ),
      data: (StudyPlan data) {
        final List<Question> questions = data.questions
            .where((Question q) => q.lectureId == lectureId)
            .toList(growable: false);
        int mastered = 0;
        int initial = 0;
        for (final Question q in questions) {
          final QuestionStats? stats =
              q.id == null ? null : data.statsByQuestionId[q.id];
          if (stats == null) continue;
          if (stats.isMastered) mastered++;
          if (stats.correctAttempts > 0) initial++;
        }
        final ProgressBreakdown breakdown = ProgressBreakdown.fromCounts(
          total: questions.length,
          mastered: mastered,
          initialMastery: initial,
        );
        return AppPage(
          bottom: AppButton(
            l10n.groupStart,
            onPressed: questions.isEmpty
                ? null
                : () => _study(context, ref, questions),
          ),
          children: <Widget>[
            AppHeader(title: lecture.title),
            const SizedBox(height: 4),
            Text(
              bankTitle,
              style: TextStyle(color: palette.sub, fontSize: 13),
            ),
            const SizedBox(height: 16),
            AppCard(
              child: LearningProgressSummary(
                breakdown: breakdown,
                title: l10n.groupStatsTitle,
                height: 8,
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: AppButton(
                l10n.lectureAddQuestions,
                color: palette.soft,
                foregroundColor: palette.primary,
                onPressed: lectureId == null
                    ? null
                    : () => _addQuestions(context, ref, lectureId, data),
              ),
            ),
            AppSectionTitle(l10n.lectureQuestionsTitle),
            if (questions.isEmpty)
              AppCard(
                child: Text(
                  l10n.lectureQuestionsEmpty,
                  style: TextStyle(color: palette.sub, fontSize: 13),
                ),
              )
            else
              for (final Question question in questions)
                _LectureQuestionTile(
                  question: question,
                  stats: question.id == null
                      ? null
                      : data.statsByQuestionId[question.id],
                  onRemove: lectureId == null || question.id == null
                      ? null
                      : () => _removeQuestion(context, ref, question.id!),
                ),
          ],
        );
      },
    );
  }

  Future<void> _addQuestions(
    BuildContext context,
    WidgetRef ref,
    int lectureId,
    StudyPlan? plan,
  ) async {
    final List<int> already = <int>[
      for (final Question q in plan?.questions ?? const <Question>[])
        if (q.lectureId == lectureId && q.id != null) q.id!,
    ];
    final List<int>? picked = await Navigator.of(context).push<List<int>>(
      AppPageRoute<List<int>>(
        builder: (_) => QuestionPickerScreen(
          bankId: bankId,
          groupId: lectureId,
          alreadyInGroup: already,
        ),
      ),
    );
    if (picked == null || picked.isEmpty) return;
    await ref
        .read(curriculumRepositoryProvider)
        .assignQuestionsToLecture(picked, lectureId);
    ref.invalidate(studyPlanProvider(bankId));
    ref.invalidate(curriculumProvider(bankId));
    if (!context.mounted) return;
    showAppSnack(
        context, AppLocalizations.of(context).lectureQuestionsAssigned);
  }

  Future<void> _removeQuestion(
    BuildContext context,
    WidgetRef ref,
    int questionId,
  ) async {
    await ref
        .read(curriculumRepositoryProvider)
        .assignQuestionsToLecture(<int>[questionId], null);
    ref.invalidate(studyPlanProvider(bankId));
    ref.invalidate(curriculumProvider(bankId));
    if (!context.mounted) return;
    showAppSnack(context, AppLocalizations.of(context).lectureQuestionsRemoved);
  }

  Future<void> _study(
    BuildContext context,
    WidgetRef ref,
    List<Question> questions,
  ) async {
    final List<int> ids = <int>[
      for (final Question q in questions)
        if (q.id != null) q.id!,
    ];
    if (ids.isEmpty) return;
    final bool randomOrder = ref.read(settingsControllerProvider).randomOrder;
    await Navigator.of(context).push<void>(
      AppPageRoute<void>(
        builder: (_) => QuizScreen(
          bankId: bankId,
          bankTitle: lecture.title,
          mode: StudyMode.allQuestions,
          randomOrder: randomOrder,
          restrictToQuestionIds: ids,
        ),
      ),
    );
    ref.invalidate(studyPlanProvider(bankId));
    ref.invalidate(curriculumProvider(bankId));
    ref.invalidate(banksControllerProvider);
    ref.invalidate(statisticsProvider);
    ref.invalidate(statisticsForBankProvider);
  }
}

class _LectureQuestionTile extends StatelessWidget {
  const _LectureQuestionTile({
    required this.question,
    required this.stats,
    required this.onRemove,
  });

  final Question question;
  final QuestionStats? stats;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    final String status;
    if (stats == null || stats!.totalAttempts == 0) {
      status = l10n.browseNotAttempted;
    } else if (stats!.isMastered) {
      status = l10n.browseStatusMastered;
    } else {
      status = l10n.browseStatusLearning;
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  BidiText(
                    question.text,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.text,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    status,
                    style: TextStyle(color: palette.sub, fontSize: 12),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: l10n.groupRemoveQuestion,
              onPressed: onRemove,
              icon: Icon(LucideIcons.x, size: 20, color: palette.sub),
            ),
          ],
        ),
      ),
    );
  }
}
