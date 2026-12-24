import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_page.dart';
import '../../core/widgets/app_motion_art.dart';
import '../../core/widgets/app_section.dart';
import '../../core/widgets/bidi_text.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/explanation_card.dart';
import '../../core/widgets/progress_bar.dart';
import '../../core/widgets/progress_ring.dart';
import '../../core/widgets/stat_tile.dart';
import '../../domain/entities/question.dart';
import '../../domain/entities/question_difficulty.dart';
import '../../domain/entities/study_mode.dart';
import '../../domain/services/option_shuffler.dart';
import '../../l10n/app_localizations.dart';
import '../ai/ai_explain_button.dart';
import '../../ui/motion/motion.dart';
import 'quiz_controller.dart';
import 'study_mode_text.dart';

/// A distraction-free question-solving session in the approved design.
class QuizScreen extends ConsumerStatefulWidget {
  const QuizScreen({
    super.key,
    required this.bankId,
    required this.bankTitle,
    required this.mode,
    required this.randomOrder,
    this.restrictToQuestionIds,
    this.presetQuestions,
    this.onSessionStarted,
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

  /// Called once after this session has successfully loaded at least one
  /// question. Group sessions use it to record a session only when a real
  /// quiz opens (never for empty/deleted-only groups or failed loads).
  final Future<void> Function()? onSessionStarted;

  @override
  ConsumerState<QuizScreen> createState() => QuizScreenState();
}

class QuizScreenState extends ConsumerState<QuizScreen> {
  bool _loading = true;
  Object? _error;
  QuizController? _controller;
  int _loadRequestId = 0;
  bool _sessionRecorded = false;

  /// Display -> canonical option indexes for the current session, keyed by
  /// question id. Kept so "retry missed" reuses the same shuffled view.
  Map<int, List<int>> _canonicalOptions = const <int, List<int>>{};

  @visibleForTesting
  bool get loadingForTesting => _loading;

  @visibleForTesting
  Object? get errorForTesting => _error;

  @visibleForTesting
  void reloadForTesting() => _retry();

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
    final int requestId = ++_loadRequestId;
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
        if (!mounted || requestId != _loadRequestId) return;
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
      if (!mounted || requestId != _loadRequestId) return;
      final List<int>? restrict = widget.restrictToQuestionIds;
      final List<Question> scoped = restrict == null
          ? all
          : all
              .where((Question q) => q.id != null && restrict.contains(q.id))
              .toList(growable: false);
      final stats = await ref
          .read(learningRepositoryProvider)
          .statsForBank(widget.bankId);
      if (!mounted || requestId != _loadRequestId) return;
      final selected = ref.read(questionSelectorProvider).select(
            questions: scoped,
            statsByQuestionId: stats,
            mode: widget.mode,
            randomOrder: widget.randomOrder,
          );
      final List<ShuffledQuestion> shuffled =
          ref.read(optionShufflerProvider).shuffleAll(selected);
      final Map<int, List<int>> canonical = <int, List<int>>{
        for (final ShuffledQuestion item in shuffled)
          if (item.question.id != null)
            item.question.id!: item.canonicalIndexes,
      };
      if (!mounted || requestId != _loadRequestId) return;
      if (selected.isNotEmpty &&
          !_sessionRecorded &&
          widget.onSessionStarted != null) {
        await widget.onSessionStarted!();
        if (!mounted || requestId != _loadRequestId) return;
        _sessionRecorded = true;
      }
      if (!mounted || requestId != _loadRequestId) return;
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
      if (!mounted || requestId != _loadRequestId) return;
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
      onHistoryChanged: () {
        if (mounted) ref.invalidateLibraryCaches();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    final QuizController? controller = _controller;

    if (_loading) {
      return Scaffold(
        backgroundColor: palette.ground,
        body: const SafeArea(child: AppSkeletonList(rows: 3)),
      );
    }

    if (_error != null) {
      return AppPage(
        children: <Widget>[
          AppHeader(title: widget.bankTitle),
          EmptyState(
            icon: LucideIcons.circleAlert,
            title: l10n.commonError,
            body: l10n.errorUnexpected,
            action: AppButton(l10n.commonRetry, onPressed: _retry),
          ),
        ],
      );
    }

    if (controller == null || controller.length == 0) {
      return AppPage(
        children: <Widget>[
          AppHeader(title: widget.bankTitle),
          EmptyState(
            icon: LucideIcons.circleCheck,
            title: l10n.modeEmpty,
            body: l10n.modeEmptyHint,
            action: AppButton(
              l10n.commonBack,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
        ],
      );
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) async {
        if (didPop) return;
        await _requestExit();
      },
      child: ListenableBuilder(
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
          return Scaffold(
            backgroundColor: palette.ground,
            body: SafeArea(
              child: _QuizBody(
                controller: controller,
                onExit: _requestExit,
              ),
            ),
          );
        },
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
  const _QuizBody({required this.controller, required this.onExit});

  final QuizController controller;
  final VoidCallback onExit;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    final Question question = controller.current;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 20, 0),
              child: Row(
                children: <Widget>[
                  IconButton(
                    tooltip: l10n.commonClose,
                    onPressed: onExit,
                    icon: Icon(LucideIcons.x, color: palette.text),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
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
                                style: TextStyle(
                                  color: palette.sub,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            Text(
                              l10n.quizAnswered(controller.answeredCount),
                              style: TextStyle(
                                color: palette.sub,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        TweenAnimationBuilder<double>(
                          tween: Tween<double>(end: controller.progress),
                          duration: motionEnabled(context)
                              ? MotionDurations.slow
                              : Duration.zero,
                          curve: MotionCurves.move,
                          builder: (BuildContext context, double value,
                                  Widget? child) =>
                              AppProgressBar(
                            value: value,
                            height: 6,
                            color: palette.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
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
                                icon: LucideIcons.tag,
                                label: question.topic,
                              ),
                            if (question.difficulty !=
                                QuestionDifficulty.unspecified)
                              _MetaChip(
                                icon: LucideIcons.gauge,
                                label:
                                    difficultyLabel(l10n, question.difficulty),
                              ),
                          ],
                        ),
                      ),
                    Container(
                      constraints: const BoxConstraints(minHeight: 180),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: palette.qBox,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: BidiText(
                        question.text,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          height: 1.5,
                        ),
                      ),
                    ),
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
                      ),
                    if (controller.revealed)
                      _FeedbackPanel(controller: controller),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: SizedBox(
                width: double.infinity,
                child: _ActionButton(controller: controller),
              ),
            ),
          ],
        ),
      ),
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
      return AppButton(
        controller.submitting ? l10n.commonLoading : l10n.quizSubmit,
        onPressed: enabled ? controller.submit : null,
      );
    }
    return AppButton(
      controller.isLast ? l10n.quizFinish : l10n.quizNext,
      onPressed: controller.next,
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: palette.soft,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 14, color: palette.sub),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(color: palette.sub, fontSize: 12),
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

  static const List<String> _arabicLetters = <String>[
    'أ',
    'ب',
    'ج',
    'د',
    'هـ',
    'و',
  ];

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final bool right = revealed && correct;
    final bool wrong = revealed && selected && !correct;
    final bool picked = !revealed && selected;
    final Color mark = right
        ? palette.success
        : wrong
            ? palette.danger
            : palette.primary;
    final bool on = right || wrong || picked;
    final bool arabic = Localizations.localeOf(context).languageCode == 'ar';
    final String letter = arabic && index < _arabicLetters.length
        ? _arabicLetters[index]
        : String.fromCharCode(0x41 + index);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Semantics(
        selected: selected,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            boxShadow: palette.isDark ? null : AppTheme.floatingShadow,
          ),
          child: AppCard(
            color: on ? palette.tint(mark) : null,
            onTap: onTap,
            child: Row(
              children: <Widget>[
                Text(
                  letter,
                  style: TextStyle(
                    color: mark,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    height: 1.5,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: BidiText(
                    text,
                    style: TextStyle(
                      color: revealed && !right && !wrong
                          ? palette.text.withValues(alpha: 0.7)
                          : palette.text,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      height: 1.5,
                    ),
                  ),
                ),
                if (right)
                  Icon(LucideIcons.check, color: palette.success, size: 20)
                else if (wrong)
                  Icon(LucideIcons.x, color: palette.danger, size: 20)
                else if (picked)
                  Icon(LucideIcons.circleDot, color: palette.primary, size: 20),
              ],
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
    final AppPalette palette = AppPalette.of(context);
    final Question question = controller.current;
    final bool isCorrect =
        controller.selectedIndex == question.correctAnswerIndex;
    final Color color = isCorrect ? palette.success : palette.danger;
    final String? correctText = question.correctAnswerText;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppCard(
          color: palette.tint(color),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(
                    isCorrect ? LucideIcons.circleCheck : LucideIcons.circleX,
                    color: color,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isCorrect ? l10n.quizCorrect : l10n.quizIncorrect,
                      style: TextStyle(
                        color: color,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        height: 1.5,
                      ),
                    ),
                  ),
                ],
              ),
              if (!isCorrect && correctText != null) ...<Widget>[
                const SizedBox(height: 10),
                BidiText(
                  l10n.quizCorrectAnswer(correctText),
                  style: TextStyle(color: palette.text, height: 1.5),
                ),
              ],
            ],
          ),
        ),
        if (question.explanation.isNotEmpty)
          ExplanationCard(
            text: question.explanation,
            margin: const EdgeInsets.only(top: 12),
          ),
        const SizedBox(height: 8),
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
    final AppPalette palette = AppPalette.of(context);
    final double accuracy = controller.answeredCount == 0
        ? 0
        : controller.correctCount / controller.answeredCount;

    return AppPage(
      bottom: AppButton(l10n.quizDone, onPressed: onDone),
      children: <Widget>[
        AppHeader(title: l10n.quizResultsTitle, showBack: false),
        const SizedBox(height: 8),
        const Center(
            child: AppMotionArt(kind: AppMotionKind.success, size: 92)),
        const SizedBox(height: 12),
        Center(
          child: ProgressRing(
            value: accuracy,
            color: palette.primary,
            size: 140,
            textColor: palette.primary,
            fontSize: 22,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          l10n.quizScore(controller.correctCount, controller.length),
          textAlign: TextAlign.center,
          style: TextStyle(color: palette.sub, fontSize: 15),
        ),
        const SizedBox(height: 24),
        StatTileRow(
          children: <Widget>[
            StatTile(
              icon: LucideIcons.percent,
              label: l10n.quizAccuracy,
              value: formatPercent(context, accuracy),
              progress: accuracy,
            ),
            StatTile(
              icon: LucideIcons.circleCheck,
              label: l10n.quizMasteredNow,
              value: '${controller.masteredNowCount}',
              accent: palette.success,
            ),
          ],
        ),
        const SizedBox(height: 12),
        StatTileRow(
          children: <Widget>[
            StatTile(
              icon: LucideIcons.bookOpen,
              label: l10n.quizStillLearning,
              value: '${controller.stillLearningCount}',
            ),
            StatTile(
              icon: LucideIcons.checkCheck,
              label: l10n.statsCorrect,
              value: '${controller.correctCount}',
            ),
          ],
        ),
        const SizedBox(height: 20),
        _AnswerReview(controller: controller),
        if (onRetryMissed != null) ...<Widget>[
          const SizedBox(height: 20),
          AppButton(l10n.quizRetryWrong, onPressed: onRetryMissed),
        ],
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
        AppSectionTitle(l10n.quizReviewAnswers),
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
    final AppPalette palette = AppPalette.of(context);
    final Color color = record.correct ? palette.success : palette.danger;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        padding: EdgeInsets.zero,
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            leading: Icon(
              record.correct ? LucideIcons.circleCheck : LucideIcons.circleX,
              color: color,
            ),
            title: BidiText(
              question.text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: palette.text,
                fontWeight: FontWeight.w600,
              ),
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
    final AppPalette palette = AppPalette.of(context);
    final Color color = isCorrect
        ? palette.success
        : (isSelected ? palette.danger : palette.sub);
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
                    color: isCorrect || isSelected ? palette.text : palette.sub,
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
