import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_section.dart';
import '../../core/widgets/bidi_text.dart';
import '../../core/widgets/dialogs.dart';
import '../../domain/entities/exam_record.dart';
import '../../domain/entities/question.dart';
import '../../domain/services/exam_scorer.dart';
import '../../domain/services/option_shuffler.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';
import 'exam_result_screen.dart';

/// A timed exam in the approved design: no feedback while answering,
/// navigation between questions, automatic submission when time runs out, and
/// results by topic afterwards. Only answered questions are written to history.
class ExamScreen extends ConsumerStatefulWidget {
  const ExamScreen({
    super.key,
    required this.bankId,
    required this.bankTitle,
    required this.questions,
    required this.durationMinutes,
  });

  final int? bankId;
  final String bankTitle;
  final List<Question> questions;
  final int durationMinutes;

  @override
  ConsumerState<ExamScreen> createState() => _ExamScreenState();
}

class _ExamScreenState extends ConsumerState<ExamScreen> {
  late final List<ShuffledQuestion> _shuffled;
  final Map<int, int> _answers = <int, int>{};
  Timer? _timer;
  late int _remainingSeconds;
  late final DateTime _startedAt = DateTime.now();
  int _index = 0;
  bool _submitting = false;
  bool _finishingFlow = false;

  @override
  void initState() {
    super.initState();
    _shuffled = ref.read(optionShufflerProvider).shuffleAll(widget.questions);
    _remainingSeconds = widget.durationMinutes * 60;
    _timer = Timer.periodic(const Duration(seconds: 1), (Timer timer) {
      if (!mounted || _submitting || _finishingFlow) return;
      setState(() {
        _remainingSeconds = (_remainingSeconds - 1).clamp(0, 1 << 30);
      });
      if (_remainingSeconds == 0) {
        timer.cancel();
        _finish(auto: true);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String get _formattedTime {
    final int minutes = _remainingSeconds ~/ 60;
    final int seconds = _remainingSeconds % 60;
    final String m = minutes.toString().padLeft(2, '0');
    final String s = seconds.toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    final bool rtl = Directionality.of(context) == TextDirection.rtl;
    final ShuffledQuestion item = _shuffled[_index];
    final Question question = item.question;
    final int? selected = question.id == null ? null : _answers[question.id];
    final bool isLast = _index >= _shuffled.length - 1;
    final int unanswered = _shuffled.length - _answers.length;
    final String actionLabel = !isLast
        ? l10n.examNext
        : (unanswered == 0
            ? l10n.examFinish
            : l10n.examSubmitRemaining(unanswered));

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) async {
        if (didPop || _finishingFlow || _submitting) return;
        _finishingFlow = true;
        bool leave = false;
        try {
          leave = await showConfirmDialog(
            context,
            title: l10n.examFinishTitle,
            message: l10n.examFinishBody(
              _answers.length,
              _shuffled.length,
            ),
            confirmLabel: l10n.examFinishConfirm,
            cancelLabel: l10n.quizContinue,
            destructive: false,
          );
        } finally {
          _finishingFlow = false;
        }
        if (leave && context.mounted) {
          _timer?.cancel();
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        backgroundColor: palette.ground,
        body: SafeArea(
          child: Center(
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
                          onPressed: () => Navigator.of(context).maybePop(),
                          icon: Icon(LucideIcons.x, color: palette.text),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            l10n.examQuestionOf(
                              _index + 1,
                              _shuffled.length,
                            ),
                            style: TextStyle(
                              color: palette.text,
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              height: 1.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                    child: AppCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      child: Row(
                        children: <Widget>[
                          Icon(
                            LucideIcons.timer,
                            size: 20,
                            color: palette.primary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              l10n.examTimeRemaining,
                              style: TextStyle(
                                color: palette.sub,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          Text(
                            _formattedTime,
                            key: const ValueKey<String>('exam-timer'),
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w700,
                              color: _remainingSeconds <= 60
                                  ? palette.danger
                                  : palette.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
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
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: _ExamOption(
                                text: question.options[i].text,
                                selected: selected == i,
                                onTap: question.id == null
                                    ? null
                                    : () => setState(() {
                                          _answers[question.id!] = i;
                                        }),
                              ),
                            ),
                          if (_index > 0)
                            AppActionRow(
                              icon: rtl
                                  ? LucideIcons.arrowRight
                                  : LucideIcons.arrowLeft,
                              title: l10n.examPrevious,
                              subtitle: '',
                              onTap: () => setState(() => _index--),
                            ),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                    child: SizedBox(
                      width: double.infinity,
                      child: AppButton(
                        actionLabel,
                        onPressed: _submitting
                            ? null
                            : (isLast
                                ? _finish
                                : () => setState(() => _index++)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _finish({bool auto = false}) async {
    if (_submitting || _finishingFlow) return;
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (!auto) {
      _finishingFlow = true;
      bool confirmed = false;
      try {
        confirmed = await showConfirmDialog(
          context,
          title: l10n.examFinishTitle,
          message: l10n.examFinishBody(_answers.length, _shuffled.length),
          confirmLabel: l10n.examFinishConfirm,
          cancelLabel: l10n.quizContinue,
          destructive: false,
        );
      } finally {
        _finishingFlow = false;
      }
      if (!confirmed || !mounted || _submitting) return;
    }
    if (!mounted || _submitting) return;
    _timer?.cancel();
    setState(() => _submitting = true);
    try {
      final List<Question> displayQuestions = <Question>[
        for (final ShuffledQuestion item in _shuffled) item.question,
      ];
      final ExamResult result = const ExamScorer().score(
        questions: displayQuestions,
        answers: _answers,
        fallbackTopic: widget.bankTitle,
      );
      await ref.read(examRepositoryProvider).saveExam(
        exam: ExamRecord(
          bankId: widget.bankId,
          bankTitle: widget.bankTitle,
          subjectScope: 'subject',
          totalQuestions: result.totalQuestions,
          correctCount: result.correctCount,
          answeredCount: result.answeredCount,
          durationSeconds: widget.durationMinutes * 60,
          startedAt: _startedAt,
          finishedAt: DateTime.now(),
        ),
        questions: <ExamQuestionRecord>[
          for (int i = 0; i < result.results.length; i++)
            ExamQuestionRecord(
              questionId: result.results[i].question.id,
              questionText: result.results[i].question.text,
              topic: result.results[i].question.topic,
              selectedIndex: result.results[i].selectedIndex,
              correctIndex: result.results[i].question.correctAnswerIndex,
              isCorrect: result.results[i].correct,
              position: i,
            ),
        ],
      );
      if (!mounted) return;
      if (widget.bankId != null) {
        ref.invalidate(recentExamsProvider(widget.bankId));
      }
      ref.invalidate(recentExamsProvider(null));
      Navigator.of(context).pushReplacement(
        AppPageRoute<void>(
          builder: (_) => ExamResultScreen(
            bankId: widget.bankId,
            bankTitle: widget.bankTitle,
            result: result,
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _submitting = false);
      showAppSnack(context, l10n.errorUnexpected);
      _timer = Timer.periodic(const Duration(seconds: 1), (Timer timer) {
        if (!mounted || _submitting || _finishingFlow) return;
        setState(() {
          _remainingSeconds = (_remainingSeconds - 1).clamp(0, 1 << 30);
        });
        if (_remainingSeconds == 0) {
          timer.cancel();
          _finish(auto: true);
        }
      });
    }
  }
}

class _ExamOption extends StatelessWidget {
  const _ExamOption({
    required this.text,
    required this.selected,
    required this.onTap,
  });

  final String text;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return AppCard(
      color: selected ? palette.tint(palette.primary) : null,
      onTap: onTap,
      child: Row(
        children: <Widget>[
          Icon(
            selected ? LucideIcons.circleDot : LucideIcons.circle,
            size: 20,
            color: palette.primary,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: BidiText(
              text,
              style: TextStyle(
                fontSize: 16,
                color: palette.text,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
