import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/bidi_text.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/explanation_card.dart';
import '../../core/widgets/progress_bar.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/stat_tile.dart';
import '../../domain/entities/question.dart';
import '../../domain/entities/question_difficulty.dart';
import '../../domain/entities/study_mode.dart';
import '../../domain/services/option_shuffler.dart';
import '../../l10n/app_localizations.dart';
import 'quiz_controller.dart';
import '../ai/ai_explain_button.dart';
import 'study_mode_text.dart';
import '../../ui/motion/motion.dart';
import '../../ui/motion/quiz_motion.dart';

/// A distraction-free question-solving session.
class QuizScreen extends ConsumerStatefulWidget {
  const QuizScreen({
    super.key,
    required this.bankId,
    required this.bankTitle,
    required this.mode,
    required this.randomOrder,
    this.restrictToQuestionIds,
    this.presetQuestions,
  });

  final int bankId;
  final String bankTitle;
  final StudyMode mode;
  final bool randomOrder;

  /// When set, only these question ids are studied (used to study a single
  /// study group). Null means the whole bank.
  final List<int>? restrictToQuestionIds;

  /// When set, the session uses these questions exactly as provided (already
  /// selected and ordered, e.g. the cross-subject daily Smart Review).
  final List<Question>? presetQuestions;

  @override
  ConsumerState<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends ConsumerState<QuizScreen> {
  bool _loading = true;
  Object? _error;
  QuizController? _controller;

  /// Display -> canonical option indexes for the current session, keyed by
  /// question id. Kept so "retry missed" reuses the same shuffled view.
  Map<int, List<int>> _canonicalOptions = const <int, List<int>>{};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final List<Question>? preset = widget.presetQuestions;
      if (preset != null) {
        final List<ShuffledQuestion> shuffled =
            ref.read(optionShufflerProvider).shuffleAll(preset);
        final Map<int, List<int>> canonical = <int, List<int>>{
          for (final ShuffledQuestion item in shuffled)
            if (item.question.id != null)
              item.question.id!: item.canonicalIndexes,
        };
        if (!mounted) return;
        setState(() {
          _canonicalOptions = canonical;
          _controller = _makeController(
            <Question>[
              for (final ShuffledQuestion item in shuffled) item.question
            ],
            canonical,
          );
          _loading = false;
          _error = null;
        });
        return;
      }
      final List<Question> all =
          await ref.read(questionRepositoryProvider).getByBank(widget.bankId);
      final List<int>? restrict = widget.restrictToQuestionIds;
      final List<Question> scoped = restrict == null
          ? all
          : all
              .where((Question q) => q.id != null && restrict.contains(q.id))
              .toList(growable: false);
      final stats = await ref
          .read(learningRepositoryProvider)
          .statsForBank(widget.bankId);
      final selected = ref.read(questionSelectorProvider).select(
            questions: scoped,
            statsByQuestionId: stats,
            mode: widget.mode,
            randomOrder: widget.randomOrder,
          );
      // Shuffle each question's options for this session only. The bank keeps
      // its canonical order; the mapping lets the controller store the answer
      // against the canonical option, so history survives the next shuffle.
      final List<ShuffledQuestion> shuffled =
          ref.read(optionShufflerProvider).shuffleAll(selected);
      final Map<int, List<int>> canonical = <int, List<int>>{
        for (final ShuffledQuestion item in shuffled)
          if (item.question.id != null)
            item.question.id!: item.canonicalIndexes,
      };
      if (!mounted) return;
      setState(() {
        _canonicalOptions = canonical;
        _controller = _makeController(
          <Question>[
            for (final ShuffledQuestion item in shuffled) item.question
          ],
          canonical,
        );
        _loading = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  void _retry() {
    setState(() {
      _loading = true;
      _error = null;
    });
    _load();
  }

  QuizController _makeController(
    List<Question> questions,
    Map<int, List<int>> canonicalOptions,
  ) {
    return QuizController(
      bankTitle: widget.bankTitle,
      questions: questions,
      canonicalOptionIndexes: canonicalOptions,
      learningRepository: ref.read(learningRepositoryProvider),
      masteryThreshold: ref.read(settingsControllerProvider).masteryThreshold,
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final QuizController? controller = _controller;

    if (_loading) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.bankTitle)),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_error != null) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.bankTitle)),
        body: EmptyState(
          icon: Icons.error_outline,
          title: l10n.commonError,
          body: l10n.errorUnexpected,
          action: FilledButton(
            onPressed: _retry,
            child: Text(l10n.commonRetry),
          ),
        ),
      );
    }

    if (controller == null || controller.length == 0) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.bankTitle)),
        body: EmptyState(
          icon: Icons.done_all_rounded,
          title: l10n.modeEmpty,
          body: l10n.modeEmptyHint,
          action: FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.commonBack),
          ),
        ),
      );
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) async {
        if (didPop) return;
        await _requestExit();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.close),
            onPressed: _requestExit,
          ),
          title: Text(
            widget.bankTitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        body: ListenableBuilder(
          listenable: controller,
          builder: (BuildContext context, Widget? child) {
            if (controller.finished) {
              return _ResultsView(
                controller: controller,
                onRetryMissed: controller.missedQuestions.isEmpty
                    ? null
                    : () => _retryMissed(controller),
                onDone: () => Navigator.of(context).pop(),
              );
            }
            return _QuizBody(controller: controller);
          },
        ),
      ),
    );
  }

  void _retryMissed(QuizController controller) {
    final List<Question> missed = controller.missedQuestions;
    if (missed.isEmpty) return;
    setState(() {
      _controller?.dispose();
      _controller = _makeController(missed, _canonicalOptions);
    });
  }

  Future<void> _requestExit() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final QuizController? controller = _controller;
    if (controller == null || controller.finished || controller.length == 0) {
      if (mounted) Navigator.of(context).pop();
      return;
    }
    final bool leave = await showConfirmDialog(
      context,
      title: l10n.quizExitTitle,
      message: l10n.quizExitBody,
      confirmLabel: l10n.quizExit,
      cancelLabel: l10n.quizContinue,
    );
    if (leave && mounted) Navigator.of(context).pop();
  }
}

class _QuizBody extends StatelessWidget {
  const _QuizBody({required this.controller});

  final QuizController controller;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final Question question = controller.current;
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppTheme.pagePadding,
            8,
            AppTheme.pagePadding,
            0,
          ),
          child: Column(
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      l10n.quizQuestionOf(
                        controller.index + 1,
                        controller.length,
                      ),
                      style: Theme.of(context)
                          .textTheme
                          .labelLarge
                          ?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ),
                  Text(
                    l10n.quizAnswered(controller.answeredCount),
                    style: Theme.of(context)
                        .textTheme
                        .labelSmall
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TweenAnimationBuilder<double>(
                tween: Tween<double>(end: controller.progress),
                duration: motionEnabled(context)
                    ? MotionDurations.slow
                    : Duration.zero,
                curve: MotionCurves.move,
                builder: (BuildContext context, double value, Widget? child) =>
                    AppProgressBar(value: value, height: 6),
              ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppTheme.pagePadding,
              20,
              AppTheme.pagePadding,
              16,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (question.topic.isNotEmpty ||
                    question.difficulty != QuestionDifficulty.unspecified)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        if (question.topic.isNotEmpty)
                          _MetaChip(
                            icon: Icons.sell_outlined,
                            label: question.topic,
                          ),
                        if (question.difficulty !=
                            QuestionDifficulty.unspecified)
                          _MetaChip(
                            icon: Icons.speed_outlined,
                            label: difficultyLabel(l10n, question.difficulty),
                          ),
                      ],
                    ),
                  ),
                // The question box is square-cornered and dark, unlike options.
                Container(
                  constraints: const BoxConstraints(minHeight: 150),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Theme.of(context).brightness == Brightness.dark
                        ? const Color(0xFF22424F)
                        : AppTheme.ink,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: BidiText(
                    question.text,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          height: 1.4,
                        ),
                  ),
                ).enter(context),
                const SizedBox(height: 20),
                for (int i = 0; i < question.options.length; i++)
                  _OptionTile(
                    index: i,
                    text: question.options[i].text,
                    selected: controller.selectedIndex == i,
                    revealed: controller.revealed,
                    correct: i == question.correctAnswerIndex,
                    onTap: controller.canSelect
                        ? () => controller.select(i)
                        : null,
                  ).enter(context, order: i + 1),
                if (controller.revealed)
                  _FeedbackPanel(controller: controller).enter(context),
              ],
            ),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppTheme.pagePadding,
              8,
              AppTheme.pagePadding,
              16,
            ),
            child: SizedBox(
              width: double.infinity,
              child: _ActionButton(controller: controller),
            ),
          ),
        ),
      ],
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({required this.controller});

  final QuizController controller;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (!controller.revealed) {
      final bool enabled =
          controller.selectedIndex != null && !controller.submitting;
      return FilledButton(
        onPressed: enabled ? controller.submit : null,
        child: controller.submitting
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Text(l10n.quizSubmit),
      );
    }
    return FilledButton(
      onPressed: controller.next,
      child: Text(controller.isLast ? l10n.quizFinish : l10n.quizNext),
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 14, color: scheme.onSurfaceVariant),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(context)
                .textTheme
                .labelSmall
                ?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.index,
    required this.text,
    required this.selected,
    required this.revealed,
    required this.correct,
    required this.onTap,
  });

  final int index;
  final String text;
  final bool selected;
  final bool revealed;
  final bool correct;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    Color background = scheme.surface;
    Color foreground = scheme.onSurface;
    IconData? trailingIcon;
    Color? trailingColor;

    if (revealed) {
      if (correct) {
        background = Color.alphaBlend(
          AppTheme.success.withValues(alpha: 0.16),
          scheme.surface,
        );
        trailingIcon = Icons.check_circle;
        trailingColor = AppTheme.success;
      } else if (selected) {
        background = Color.alphaBlend(
          scheme.errorContainer.withValues(alpha: 0.55),
          scheme.surface,
        );
        trailingIcon = Icons.cancel;
        trailingColor = scheme.error;
      } else {
        background = scheme.surface;
        foreground = scheme.onSurface.withValues(alpha: 0.7);
      }
    } else if (selected) {
      background = Color.alphaBlend(
        scheme.primaryContainer.withValues(alpha: 0.7),
        scheme.surface,
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: PressScale(
        child: Semantics(
          button: onTap != null,
          selected: selected,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(40),
              onTap: onTap,
              child: AnimatedContainer(
                duration: motionEnabled(context)
                    ? MotionDurations.medium
                    : Duration.zero,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: background,
                  borderRadius: BorderRadius.circular(40),
                  boxShadow: AppTheme.floatingShadow,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Container(
                      width: 30,
                      height: 30,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: selected || (revealed && correct)
                            ? scheme.primary.withValues(alpha: 0.16)
                            : scheme.surface.withValues(alpha: 0.7),
                      ),
                      child: Text(
                        String.fromCharCode(0x41 + index),
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: selected || (revealed && correct)
                              ? scheme.primary
                              : scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: BidiText(
                          text,
                          style: TextStyle(
                            fontSize: 16,
                            height: 1.4,
                            color: foreground,
                            fontWeight:
                                selected ? FontWeight.w700 : FontWeight.w400,
                          ),
                        ),
                      ),
                    ),
                    if (trailingIcon != null) ...<Widget>[
                      const SizedBox(width: 8),
                      Icon(trailingIcon, color: trailingColor, size: 22),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FeedbackPanel extends StatelessWidget {
  const _FeedbackPanel({required this.controller});

  final QuizController controller;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Question question = controller.current;
    final bool isCorrect =
        controller.selectedIndex == question.correctAnswerIndex;
    final Color color = isCorrect ? AppTheme.success : scheme.error;
    final String? correctText = question.correctAnswerText;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Container(
          margin: const EdgeInsets.only(top: 4, bottom: 4),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: color.withValues(alpha: 0.5)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(
                    isCorrect ? Icons.check_circle : Icons.info_outline,
                    color: color,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isCorrect ? l10n.quizCorrect : l10n.quizIncorrect,
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(color: color, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
              if (!isCorrect && correctText != null) ...<Widget>[
                const SizedBox(height: 10),
                BidiText(
                  l10n.quizCorrectAnswer(correctText),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ],
          ),
        ),
        if (question.explanation.isNotEmpty)
          ExplanationCard(
            text: question.explanation,
            margin: const EdgeInsets.only(top: 8, bottom: 8),
          ),
        AiExplainButton(
          question: question,
          selectedIndex: controller.selectedIndex,
        ),
      ],
    );
  }
}

class _ResultsView extends StatelessWidget {
  const _ResultsView({
    required this.controller,
    required this.onRetryMissed,
    required this.onDone,
  });

  final QuizController controller;
  final VoidCallback? onRetryMissed;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final double accuracy = controller.answeredCount == 0
        ? 0
        : controller.correctCount / controller.answeredCount;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppTheme.pagePadding,
        24,
        AppTheme.pagePadding,
        32,
      ),
      children: <Widget>[
        Center(
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: scheme.primaryContainer.withValues(alpha: 0.5),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.emoji_events_outlined,
              size: 46,
              color: scheme.primary,
            ),
          ),
        ),
        const SizedBox(height: 20),
        Text(
          l10n.quizResultsTitle,
          textAlign: TextAlign.center,
          style: Theme.of(context)
              .textTheme
              .headlineSmall
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Text(
          l10n.quizScore(controller.correctCount, controller.length),
          textAlign: TextAlign.center,
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 24),
        Row(
          children: <Widget>[
            Expanded(
              child: StatTile(
                icon: Icons.percent_rounded,
                label: l10n.quizAccuracy,
                value: formatPercent(context, accuracy),
                progress: accuracy,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: StatTile(
                icon: Icons.verified_outlined,
                label: l10n.quizMasteredNow,
                value: '${controller.masteredNowCount}',
                accent: AppTheme.success,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: <Widget>[
            Expanded(
              child: StatTile(
                icon: Icons.school_outlined,
                label: l10n.quizStillLearning,
                value: '${controller.stillLearningCount}',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: StatTile(
                icon: Icons.check_circle_outline,
                label: l10n.statsCorrect,
                value: '${controller.correctCount}',
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        _AnswerReview(controller: controller),
        const SizedBox(height: 28),
        if (onRetryMissed != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: OutlinedButton.icon(
              onPressed: onRetryMissed,
              icon: const Icon(Icons.replay_rounded),
              label: Text(l10n.quizRetryWrong),
            ),
          ),
        FilledButton(onPressed: onDone, child: Text(l10n.quizDone)),
      ],
    );
  }
}

/// A collapsed list of the session's answers, expandable to see the options.
class _AnswerReview extends StatelessWidget {
  const _AnswerReview({required this.controller});

  final QuizController controller;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final Map<int, Question> byId = <int, Question>{
      for (final Question question in controller.questions)
        if (question.id != null) question.id!: question,
    };
    final List<QuizAnswerRecord> records = controller.records;
    if (records.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SectionHeader(title: l10n.quizReviewAnswers),
        const SizedBox(height: 8),
        for (final QuizAnswerRecord record in records)
          if (byId[record.questionId] != null)
            _ReviewTile(question: byId[record.questionId]!, record: record),
      ],
    );
  }
}

class _ReviewTile extends StatelessWidget {
  const _ReviewTile({required this.question, required this.record});

  final Question question;
  final QuizAnswerRecord record;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Color color = record.correct ? AppTheme.success : scheme.error;

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      color: scheme.surfaceContainerHighest.withValues(alpha: 0.3),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          leading: Icon(
            record.correct ? Icons.check_circle : Icons.cancel,
            color: color,
          ),
          title: BidiText(
            question.text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            for (int i = 0; i < question.options.length; i++)
              _ReviewOption(
                index: i,
                text: question.options[i].text,
                isCorrect: i == question.correctAnswerIndex,
                isSelected: i == record.selectedIndex,
              ),
            if (question.explanation.isNotEmpty)
              ExplanationCard(
                text: question.explanation,
                margin: const EdgeInsets.only(top: 8),
              ),
          ],
        ),
      ),
    );
  }
}

class _ReviewOption extends StatelessWidget {
  const _ReviewOption({
    required this.index,
    required this.text,
    required this.isCorrect,
    required this.isSelected,
  });

  final int index;
  final String text;
  final bool isCorrect;
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Color color = isCorrect
        ? AppTheme.success
        : (isSelected ? scheme.error : scheme.onSurfaceVariant);
    final String? tag = isCorrect
        ? l10n.browseCorrect
        : (isSelected ? l10n.quizYourAnswer : null);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 22,
            child: Text(
              String.fromCharCode(0x41 + index),
              style: TextStyle(color: color, fontWeight: FontWeight.w700),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                BidiText(
                  text,
                  style: TextStyle(
                    color: isCorrect || isSelected
                        ? scheme.onSurface
                        : scheme.onSurfaceVariant,
                  ),
                ),
                if (tag != null)
                  Text(
                    tag,
                    style: TextStyle(
                      color: color,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
