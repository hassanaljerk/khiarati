import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_page.dart';
import '../../core/widgets/app_section.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/bidi_text.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/explanation_card.dart';
import '../../domain/entities/question.dart';
import '../../domain/entities/question_difficulty.dart';
import '../../domain/entities/question_stats.dart';
import '../../domain/entities/study_plan.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';
import '../ai/ai_explain_button.dart';
import '../quiz/study_mode_text.dart';

/// A read-only list of every question in a bank in the approved design.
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
  final List<int>? restrictToQuestionIds;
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
    final AppPalette palette = AppPalette.of(context);
    final AsyncValue<StudyPlan> plan =
        ref.watch(studyPlanProvider(widget.bankId));
    final Set<int> bookmarked =
        ref.watch(bookmarkedIdsProvider(widget.bankId)).value ?? const <int>{};

    return plan.when(
      loading: () => Scaffold(
        backgroundColor: palette.ground,
        body: const SafeArea(child: AppSkeletonList()),
      ),
      error: (Object error, StackTrace stack) => AppPage(
        children: <Widget>[
          AppHeader(title: widget.title ?? l10n.browseTitle),
          EmptyState(
            icon: LucideIcons.circleAlert,
            title: l10n.commonError,
            body: l10n.errorUnexpected,
            action: AppButton(
              l10n.commonRetry,
              onPressed: () => ref.invalidate(studyPlanProvider(widget.bankId)),
            ),
          ),
        ],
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
        return AppPage(
          children: <Widget>[
            AppHeader(title: widget.title ?? l10n.browseTitle),
            const SizedBox(height: 12),
            AppTextField(
              l10n.browseSearchHint,
              controller: _search,
              onChanged: (String value) =>
                  setState(() => _query = value.trim().toLowerCase()),
            ),
            const SizedBox(height: 12),
            if (visible.isEmpty)
              EmptyState(
                icon: LucideIcons.searchX,
                title: l10n.browseNoResults,
                body: l10n.browseSearchHint,
              )
            else
              for (int i = 0; i < visible.length; i++)
                Reveal(
                  order: i,
                  child: _QuestionCard(
                    number: source.indexOf(visible[i]) + 1,
                    question: visible[i],
                    stats: visible[i].id == null
                        ? null
                        : data.statsByQuestionId[visible[i].id],
                    bookmarked: visible[i].id != null &&
                        bookmarked.contains(visible[i].id),
                    onToggleBookmark: visible[i].id == null
                        ? null
                        : () => _toggleBookmark(visible[i].id!),
                  ),
                ),
          ],
        );
      },
    );
  }

  Future<void> _toggleBookmark(int questionId) async {
    await ref.read(studyToolsRepositoryProvider).toggleBookmark(questionId);
    if (!mounted) return;
    ref.invalidate(bookmarkedIdsProvider(widget.bankId));
    ref.invalidate(activeBookmarkedIdsProvider(widget.bankId));
    ref.invalidate(activeBookmarkedIdsProvider(null));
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
    final AppPalette palette = AppPalette.of(context);
    final int? lastAnswer = stats?.lastSelectedIndex;

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    l10n.browseQuestionNumber(number),
                    style: TextStyle(color: palette.sub, fontSize: 13),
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
                      color: bookmarked ? palette.primary : palette.sub,
                    ),
                  ),
                _StatusChip(stats: stats),
              ],
            ),
            if (stats != null && stats!.totalAttempts > 0) ...<Widget>[
              const SizedBox(height: 4),
              Text(
                l10n.browseAttempts(stats!.totalAttempts),
                style: TextStyle(color: palette.sub, fontSize: 12),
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
              style: TextStyle(
                color: palette.text,
                fontSize: 16,
                fontWeight: FontWeight.w600,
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
                  color: palette.tint(palette.success),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      l10n.browseCorrect,
                      style: TextStyle(
                        color: palette.success,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    BidiText(
                      question.answerText,
                      style: TextStyle(
                        color: palette.text,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (question.acceptedAnswers.isNotEmpty)
                      Text(
                        question.acceptedAnswers.join(' · '),
                        style: TextStyle(fontSize: 12, color: palette.sub),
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
    final AppPalette palette = AppPalette.of(context);

    Color background = Colors.transparent;
    Color border = palette.soft;
    Color foreground = palette.text;
    Widget? trailing;

    if (isCorrect) {
      background = palette.tint(palette.success);
      border = palette.success;
      trailing =
          Icon(LucideIcons.circleCheck, color: palette.success, size: 20);
    } else if (isLastAnswer) {
      background = palette.tint(palette.danger);
      border = palette.danger;
      trailing = Icon(LucideIcons.circleX, color: palette.danger, size: 20);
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
              color: palette.sub,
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
                    style: TextStyle(
                      color: palette.success,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  )
                else if (isLastAnswer)
                  Text(
                    l10n.quizYourAnswer,
                    style: TextStyle(
                      color: palette.danger,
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
    final AppPalette palette = AppPalette.of(context);

    final Color color;
    final String label;
    if (stats == null) {
      color = palette.sub;
      label = l10n.browseNotAttempted;
    } else if (stats!.isMastered) {
      color = palette.success;
      label = l10n.browseStatusMastered;
    } else {
      color = palette.primary;
      label = l10n.browseStatusLearning;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: palette.tint(color),
        borderRadius: BorderRadius.circular(999),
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
    final AppPalette palette = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: palette.soft,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(color: palette.sub, fontSize: 12),
      ),
    );
  }
}
