import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bidi_text.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/explanation_card.dart';
import '../../domain/entities/question.dart';
import '../../domain/entities/question_difficulty.dart';
import '../../domain/entities/question_stats.dart';
import '../../domain/entities/study_plan.dart';
import '../../l10n/app_localizations.dart';
import '../ai/ai_explain_button.dart';
import '../quiz/study_mode_text.dart';
import '../../ui/motion/motion.dart';

/// A read-only list of every question in a bank, with the correct answer,
/// explanations and the student's current status. Useful for revision before
/// starting a session.
class BrowseQuestionsScreen extends ConsumerStatefulWidget {
  const BrowseQuestionsScreen({
    super.key,
    required this.bankId,
    required this.bankTitle,
    this.restrictToQuestionIds,
    this.title,
  });

  final int bankId;
  final String bankTitle;

  /// When set, only these question ids are listed (used to browse a single
  /// study group). Null means the whole bank.
  final List<int>? restrictToQuestionIds;

  /// Optional header override (e.g. the group name).
  final String? title;

  @override
  ConsumerState<BrowseQuestionsScreen> createState() =>
      _BrowseQuestionsScreenState();
}

class _BrowseQuestionsScreenState extends ConsumerState<BrowseQuestionsScreen> {
  final TextEditingController _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AsyncValue<StudyPlan> plan =
        ref.watch(studyPlanProvider(widget.bankId));
    final Set<int> bookmarked =
        ref.watch(bookmarkedIdsProvider(widget.bankId)).value ?? const <int>{};

    return Scaffold(
      appBar: AppBar(title: Text(widget.title ?? l10n.browseTitle)),
      body: plan.when(
        loading: () => const AppSkeletonList(),
        error: (Object error, StackTrace stack) => EmptyState(
          icon: Icons.error_outline,
          title: l10n.commonError,
          body: l10n.errorUnexpected,
          action: FilledButton(
            onPressed: () => ref.invalidate(studyPlanProvider(widget.bankId)),
            child: Text(l10n.commonRetry),
          ),
        ),
        data: (StudyPlan data) {
          final List<int>? restrict = widget.restrictToQuestionIds;
          final List<Question> source = restrict == null
              ? data.questions
              : data.questions
                  .where(
                    (Question q) => q.id != null && restrict.contains(q.id),
                  )
                  .toList(growable: false);
          final List<Question> visible = _filter(source);
          return Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppTheme.pagePadding,
                  12,
                  AppTheme.pagePadding,
                  8,
                ),
                child: TextField(
                  controller: _search,
                  onChanged: (String value) =>
                      setState(() => _query = value.trim().toLowerCase()),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    hintText: l10n.browseSearchHint,
                    filled: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: visible.isEmpty
                    ? EmptyState(
                        icon: Icons.search_off,
                        title: l10n.browseNoResults,
                        body: l10n.browseSearchHint,
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(
                          AppTheme.pagePadding,
                          4,
                          AppTheme.pagePadding,
                          32,
                        ),
                        itemCount: visible.length,
                        itemBuilder: (BuildContext context, int index) {
                          final Question question = visible[index];
                          return Reveal(
                            order: index,
                            child: _QuestionCard(
                              number: source.indexOf(question) + 1,
                              question: question,
                              stats: question.id == null
                                  ? null
                                  : data.statsByQuestionId[question.id],
                              bookmarked: question.id != null &&
                                  bookmarked.contains(question.id),
                              onToggleBookmark: question.id == null
                                  ? null
                                  : () => _toggleBookmark(question.id!),
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _toggleBookmark(int questionId) async {
    await ref.read(studyToolsRepositoryProvider).toggleBookmark(questionId);
    ref.invalidate(bookmarkedIdsProvider(widget.bankId));
  }

  List<Question> _filter(List<Question> questions) {
    if (_query.isEmpty) return questions;
    return questions.where((Question q) {
      if (q.text.toLowerCase().contains(_query)) return true;
      if (q.topic.toLowerCase().contains(_query)) return true;
      return q.options
          .any((QuestionOption o) => o.text.toLowerCase().contains(_query));
    }).toList(growable: false);
  }
}

class _QuestionCard extends StatelessWidget {
  const _QuestionCard({
    required this.number,
    required this.question,
    required this.stats,
    this.bookmarked = false,
    this.onToggleBookmark,
  });

  final int number;
  final Question question;
  final QuestionStats? stats;
  final bool bookmarked;
  final VoidCallback? onToggleBookmark;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final int? lastAnswer = stats?.lastSelectedIndex;

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      color: scheme.surfaceContainerHighest.withValues(alpha: 0.3),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    l10n.browseQuestionNumber(number),
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                  ),
                ),
                if (onToggleBookmark != null)
                  IconButton(
                    tooltip:
                        bookmarked ? l10n.bookmarkRemove : l10n.bookmarkAdd,
                    visualDensity: VisualDensity.compact,
                    onPressed: onToggleBookmark,
                    icon: Icon(
                      bookmarked
                          ? LucideIcons.bookmarkCheck
                          : LucideIcons.bookmark,
                      size: 20,
                      color: bookmarked
                          ? AppTheme.accent
                          : scheme.onSurfaceVariant,
                    ),
                  ),
                _StatusChip(stats: stats),
              ],
            ),
            if (stats != null && stats!.totalAttempts > 0) ...<Widget>[
              const SizedBox(height: 4),
              Text(
                l10n.browseAttempts(stats!.totalAttempts),
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
              ),
            ],
            const SizedBox(height: 10),
            if (question.topic.isNotEmpty ||
                question.difficulty != QuestionDifficulty.unspecified)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    if (question.topic.isNotEmpty)
                      _MetaChip(label: question.topic),
                    if (question.difficulty != QuestionDifficulty.unspecified)
                      _MetaChip(
                        label: difficultyLabel(l10n, question.difficulty),
                      ),
                  ],
                ),
              ),
            BidiText(
              question.text,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    height: 1.4,
                  ),
            ),
            const SizedBox(height: 12),
            for (int i = 0; i < question.options.length; i++)
              _OptionRow(
                index: i,
                text: question.options[i].text,
                isCorrect: i == question.correctAnswerIndex,
                isLastAnswer: lastAnswer == i,
              ),
            if (question.options.isEmpty && question.answerText.isNotEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.success.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      l10n.browseCorrect,
                      style: const TextStyle(
                        color: AppTheme.success,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    BidiText(
                      question.answerText,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    if (question.acceptedAnswers.isNotEmpty)
                      Text(
                        question.acceptedAnswers.join(' · '),
                        style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
            if (question.explanation.isNotEmpty)
              ExplanationCard(
                text: question.explanation,
                margin: const EdgeInsets.only(top: 10),
              ),
            AiExplainButton(
              question: question,
              selectedIndex: stats?.lastSelectedIndex,
            ),
          ],
        ),
      ),
    );
  }
}

class _OptionRow extends StatelessWidget {
  const _OptionRow({
    required this.index,
    required this.text,
    required this.isCorrect,
    required this.isLastAnswer,
  });

  final int index;
  final String text;
  final bool isCorrect;
  final bool isLastAnswer;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;

    Color background = Colors.transparent;
    Color border = scheme.outlineVariant.withValues(alpha: 0.5);
    Color foreground = scheme.onSurface;
    Widget? trailing;

    if (isCorrect) {
      background = AppTheme.success.withValues(alpha: 0.14);
      border = AppTheme.success;
      trailing =
          const Icon(Icons.check_circle, color: AppTheme.success, size: 20);
      if (isLastAnswer) {
        foreground = scheme.onSurface;
      }
    } else if (isLastAnswer) {
      background = scheme.errorContainer.withValues(alpha: 0.45);
      border = scheme.error;
      trailing = Icon(Icons.cancel, color: scheme.error, size: 20);
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            String.fromCharCode(0x41 + index),
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                BidiText(text, style: TextStyle(color: foreground)),
                if (isCorrect)
                  Text(
                    l10n.browseCorrect,
                    style: const TextStyle(
                      color: AppTheme.success,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  )
                else if (isLastAnswer)
                  Text(
                    l10n.quizYourAnswer,
                    style: TextStyle(
                      color: scheme.error,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
              ],
            ),
          ),
          if (trailing != null) ...<Widget>[const SizedBox(width: 8), trailing],
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.stats});

  final QuestionStats? stats;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;

    final Color color;
    final String label;
    if (stats == null) {
      color = scheme.onSurfaceVariant;
      label = l10n.browseNotAttempted;
    } else if (stats!.isMastered) {
      color = AppTheme.success;
      label = l10n.browseStatusMastered;
    } else {
      color = scheme.primary;
      label = l10n.browseStatusLearning;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Text(
        label,
        style: Theme.of(context)
            .textTheme
            .labelSmall
            ?.copyWith(color: scheme.onSurfaceVariant),
      ),
    );
  }
}
