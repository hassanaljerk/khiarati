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

/// Every question the student has missed at least once, ordered by number of
/// mistakes. "Review my mistakes" starts a normal wrong-only quiz so every
/// answer is recorded through the same learning engine.
class ErrorNotebookScreen extends ConsumerWidget {
  const ErrorNotebookScreen({
    super.key,
    required this.bankId,
    required this.bankTitle,
  });

  final int bankId;
  final String bankTitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AsyncValue<StudyPlan> plan = ref.watch(studyPlanProvider(bankId));
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.errorsTitle)),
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

          final List<int> ids = <int>[
            for (final entry in wrong)
              if (entry.key.id != null) entry.key.id!,
          ];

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
                          onTap: entry.key.id == null
                              ? null
                              : () => _startQuiz(
                                    context,
                                    ref,
                                    mode: StudyMode.wrongOnly,
                                    ids: <int>[entry.key.id!],
                                    title: l10n.errorsTitle,
                                  ),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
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
                        mode: StudyMode.wrongOnly,
                        ids: ids,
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

  Future<void> _startQuiz(
    BuildContext context,
    WidgetRef ref, {
    required StudyMode mode,
    required List<int> ids,
    required String title,
  }) async {
    if (ids.isEmpty || !context.mounted) return;
    final bool randomOrder = ref.read(settingsControllerProvider).randomOrder;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => QuizScreen(
          bankId: bankId,
          bankTitle: title,
          mode: mode,
          randomOrder: randomOrder,
          restrictToQuestionIds: ids,
        ),
      ),
    );
    ref.invalidate(studyPlanProvider(bankId));
    ref.invalidate(curriculumProvider(bankId));
    ref.invalidate(banksControllerProvider);
    ref.invalidate(statisticsProvider);
  }
}
