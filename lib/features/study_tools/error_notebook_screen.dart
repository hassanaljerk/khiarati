import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bidi_text.dart';
import '../../core/widgets/empty_state.dart';
import '../../domain/entities/question.dart';
import '../../domain/entities/question_stats.dart';
import '../../domain/entities/study_mode.dart';
import '../../domain/entities/study_plan.dart';
import '../../l10n/app_localizations.dart';
import '../quiz/quiz_screen.dart';
import '../../ui/motion/motion.dart';

/// Every question the student has missed at least once, ordered by mistakes.
/// Works for one subject or All Subjects; practice opens the shared quiz and
/// records answers through the learning engine.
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
    final AsyncValue<StudyPlan> plan = bankId == null
        ? ref.watch(allStudyPlanProvider)
        : ref.watch(studyPlanProvider(bankId!));
    final Map<int, String> titles =
        ref.watch(bankTitlesProvider).value ?? const <int, String>{};
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.errorsTitle)),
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
          final List<MapEntry<Question, QuestionStats>> wrong =
              <MapEntry<Question, QuestionStats>>[];
          for (final Question question in data.questions) {
            final QuestionStats? stats = question.id == null
                ? null
                : data.statsByQuestionId[question.id];
            if (stats != null && stats.incorrectAttempts > 0) {
              wrong.add(MapEntry<Question, QuestionStats>(question, stats));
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
            return EmptyState(
              icon: LucideIcons.checkCheck,
              title: l10n.errorsEmptyTitle,
              body: l10n.errorsEmptyBody,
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
                    if (bankId == null && bankTitle.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(
                          bankTitle,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: scheme.primary,
                          ),
                        ),
                      ),
                    Text(
                      l10n.errorsSubtitle(wrong.length),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                    ),
                    const SizedBox(height: 12),
                    for (final entry in wrong)
                      Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(
                          color: scheme.surface,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(20),
                          onTap: () => _startQuiz(
                            context,
                            ref,
                            questions: <Question>[entry.key],
                            title: l10n.errorsTitle,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                if (bankId == null)
                                  Text(
                                    titles[entry.key.bankId] ?? '',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: scheme.primary,
                                    ),
                                  ),
                                BidiText(
                                  entry.key.text,
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    height: 1.4,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  l10n.errorsMissedTimes(
                                    entry.value.incorrectAttempts,
                                  ),
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(
                                        color: scheme.onSurfaceVariant,
                                      ),
                                ),
                              ],
                            ),
                          ),
                        ),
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
                      onPressed: () => _startQuiz(
                        context,
                        ref,
                        questions: <Question>[
                          for (final entry in wrong) entry.key,
                        ],
                        title: bankTitle,
                      ),
                      child: Text(l10n.errorsReviewAll),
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
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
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
