import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bidi_text.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/segmented_progress_bar.dart';
import '../../domain/entities/curriculum.dart';
import '../../domain/entities/progress_breakdown.dart';
import '../../domain/entities/question.dart';
import '../../domain/entities/question_stats.dart';
import '../../domain/entities/study_mode.dart';
import '../../domain/entities/study_plan.dart';
import '../../l10n/app_localizations.dart';
import '../quiz/quiz_screen.dart';
import 'question_picker_screen.dart';

/// One lecture: its linked questions, progress and study action. Questions stay
/// in the subject and keep their learning history when linked/unlinked.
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
    final AsyncValue<StudyPlan> plan = ref.watch(studyPlanProvider(bankId));
    final int? lectureId = lecture.id;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              lecture.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            Text(
              bankTitle,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ],
        ),
        actions: <Widget>[
          IconButton(
            tooltip: l10n.lectureAddQuestions,
            onPressed: lectureId == null
                ? null
                : () => _addQuestions(context, ref, lectureId, plan.value),
            icon: const Icon(LucideIcons.plus),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: plan.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (Object error, StackTrace stack) => EmptyState(
          icon: LucideIcons.circleAlert,
          title: l10n.commonError,
          body: l10n.errorUnexpected,
          action: FilledButton(
            onPressed: () => ref.invalidate(studyPlanProvider(bankId)),
            child: Text(l10n.commonRetry),
          ),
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
            if (stats.isMastered) {
              mastered++;
            } else if (stats.correctAttempts > 0) {
              initial++;
            }
          }
          final ProgressBreakdown breakdown = ProgressBreakdown.fromCounts(
            total: questions.length,
            mastered: mastered,
            initialMastery: initial,
          );
          return ListView(
            padding: const EdgeInsets.fromLTRB(
              AppTheme.pagePadding,
              12,
              AppTheme.pagePadding,
              32,
            ),
            children: <Widget>[
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: LearningProgressSummary(
                  breakdown: breakdown,
                  title: l10n.groupStatsTitle,
                  height: 8,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: <Widget>[
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: questions.isEmpty
                          ? null
                          : () => _study(context, ref, questions),
                      icon: const Icon(LucideIcons.play, size: 18),
                      label: Text(l10n.groupStart),
                    ),
                  ),
                  const SizedBox(width: 10),
                  OutlinedButton.icon(
                    onPressed: lectureId == null
                        ? null
                        : () => _addQuestions(
                              context,
                              ref,
                              lectureId,
                              data,
                            ),
                    icon: const Icon(LucideIcons.plus, size: 18),
                    label: Text(l10n.lectureAddQuestions),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Text(
                l10n.lectureQuestionsTitle,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              if (questions.isEmpty)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    l10n.lectureQuestionsEmpty,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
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
                        : () => _removeQuestion(
                              context,
                              ref,
                              question.id!,
                            ),
                  ),
            ],
          );
        },
      ),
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
      MaterialPageRoute<List<int>>(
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
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
            content:
                Text(AppLocalizations.of(context).lectureQuestionsAssigned)),
      );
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
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
            content:
                Text(AppLocalizations.of(context).lectureQuestionsRemoved)),
      );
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
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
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
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final String status;
    if (stats == null || stats!.totalAttempts == 0) {
      status = l10n.browseNotAttempted;
    } else if (stats!.isMastered) {
      status = l10n.browseStatusMastered;
    } else {
      status = l10n.browseStatusLearning;
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(18, 14, 8, 14),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(20),
      ),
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
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(
                  status,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: l10n.groupRemoveQuestion,
            onPressed: onRemove,
            icon: Icon(
              LucideIcons.x,
              size: 20,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
