import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bidi_text.dart';
import '../../core/widgets/dialogs.dart';
import '../../domain/entities/exam_record.dart';
import '../../domain/entities/question.dart';
import '../../domain/services/exam_scorer.dart';
import '../../domain/services/option_shuffler.dart';
import '../../l10n/app_localizations.dart';
import 'exam_result_screen.dart';

/// A timed exam: no feedback while answering, navigation between questions,
/// automatic submission when time runs out, and results by topic afterwards.
/// Only answered questions are written to learning history.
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

  @override
  void initState() {
    super.initState();
    _shuffled = ref.read(optionShufflerProvider).shuffleAll(widget.questions);
    _canonical = <int, List<int>>{
      for (final ShuffledQuestion item in _shuffled)
        if (item.question.id != null) item.question.id!: item.canonicalIndexes,
    };
    _remainingSeconds = widget.durationMinutes * 60;
    _timer = Timer.periodic(const Duration(seconds: 1), (Timer timer) {
      if (!mounted || _submitting) return;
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
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final ShuffledQuestion item = _shuffled[_index];
    final Question question = item.question;
    final int? selected = question.id == null ? null : _answers[question.id];
    final bool rtl = Directionality.of(context) == TextDirection.rtl;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) async {
        if (didPop) return;
        final bool leave = await showConfirmDialog(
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
        if (leave && context.mounted) {
          _timer?.cancel();
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(LucideIcons.x),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          title: Text(
            l10n.examTitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        body: Column(
          children: <Widget>[
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  AppTheme.pagePadding,
                  4,
                  AppTheme.pagePadding,
                  16,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        if (_index > 0)
                          IconButton(
                            tooltip: l10n.examPrevious,
                            visualDensity: VisualDensity.compact,
                            onPressed: () => setState(() => _index--),
                            icon: Icon(
                              rtl
                                  ? LucideIcons.chevronRight
                                  : LucideIcons.chevronLeft,
                              size: 22,
                            ),
                          ),
                        Expanded(
                          child: Text(
                            l10n.examQuestionOf(
                              _index + 1,
                              _shuffled.length,
                            ),
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(color: scheme.onSurfaceVariant),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 14,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.surface,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              l10n.examTimeRemaining,
                              style: TextStyle(
                                color: scheme.onSurfaceVariant,
                                fontSize: 14,
                              ),
                            ),
                          ),
                          Text(
                            _formattedTime,
                            key: const ValueKey<String>('exam-timer'),
                            style: TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w700,
                              color: _remainingSeconds <= 60
                                  ? AppTheme.danger
                                  : scheme.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      constraints: const BoxConstraints(minHeight: 150),
                      padding: const EdgeInsets.all(20),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF22424F) : AppTheme.ink,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: BidiText(
                        question.text,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          height: 1.4,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    for (int i = 0; i < question.options.length; i++)
                      _ExamOption(
                        text: question.options[i].text,
                        selected: selected == i,
                        onTap: question.id == null
                            ? null
                            : () => setState(() {
                                  _answers[question.id!] = i;
                                }),
                      ),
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
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    FilledButton(
                      onPressed: _index < _shuffled.length - 1
                          ? () => setState(() => _index++)
                          : null,
                      child: Text(l10n.examNext),
                    ),
                    const SizedBox(height: 10),
                    TextButton(
                      onPressed: _submitting ? null : () => _finish(),
                      style: TextButton.styleFrom(
                        backgroundColor: scheme.surface,
                        foregroundColor: AppTheme.danger,
                        minimumSize: const Size(64, 52),
                      ),
                      child: Text(l10n.examFinish),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _finish({bool auto = false}) async {
    if (_submitting) return;
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (!auto) {
      final bool confirmed = await showConfirmDialog(
        context,
        title: l10n.examFinishTitle,
        message: l10n.examFinishBody(_answers.length, _shuffled.length),
        confirmLabel: l10n.examFinishConfirm,
        cancelLabel: l10n.quizContinue,
        destructive: false,
      );
      if (!confirmed) return;
    }
    if (!mounted) return;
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
      // Exams are stored separately from ordinary practice attempts: they are
      // identifiable in exam history and never change practice mastery stats.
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
        MaterialPageRoute<void>(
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
        if (!mounted || _submitting) return;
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
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: selected
              ? Color.alphaBlend(
                  scheme.primary.withValues(alpha: 0.18),
                  scheme.surface,
                )
              : scheme.surface,
          shape: const StadiumBorder(),
          shadows: AppTheme.floatingShadow,
        ),
        child: Material(
          color: Colors.transparent,
          shape: const StadiumBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 24,
                vertical: 15,
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: BidiText(
                      text,
                      style: TextStyle(
                        fontSize: 15,
                        color: scheme.onSurface,
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w400,
                      ),
                    ),
                  ),
                  if (selected) ...<Widget>[
                    const SizedBox(width: 8),
                    Icon(LucideIcons.check, size: 20, color: scheme.primary),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
