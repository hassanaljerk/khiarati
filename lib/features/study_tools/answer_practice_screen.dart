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
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/explanation_card.dart';
import '../../core/widgets/progress_ring.dart';
import '../../domain/entities/question.dart';
import '../../domain/entities/question_stats.dart';
import '../../domain/entities/question_type.dart';
import '../../domain/entities/study_mode.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';
import '../ai/ai_explain_button.dart';

String normalizeAnswer(String value) {
  return value
      .toLowerCase()
      .replaceAll(RegExp(r'[\u0610-\u061A\u064B-\u065F\u0670\u0640]'), '')
      .replaceAll('أ', 'ا')
      .replaceAll('إ', 'ا')
      .replaceAll('آ', 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll('ة', 'ه')
      .replaceAll(RegExp(r'[^\w\s\u0621-\u064A]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

/// Interactive practice for answer-based collections in the approved design:
/// fill-in-the-blank and written tools share the dark prompt box, typed field,
/// check/show-answer actions, feedback and persisted history.
class AnswerPracticeScreen extends ConsumerStatefulWidget {
  const AnswerPracticeScreen({
    super.key,
    required this.bankId,
    required this.bankTitle,
    this.mode = StudyMode.allQuestions,
    this.randomOrder = false,
  });

  final int bankId;
  final String bankTitle;
  final StudyMode mode;
  final bool randomOrder;

  @override
  ConsumerState<AnswerPracticeScreen> createState() =>
      _AnswerPracticeScreenState();
}

class _AnswerPracticeScreenState extends ConsumerState<AnswerPracticeScreen> {
  final TextEditingController _typed = TextEditingController();
  bool _loading = true;
  List<Question> _items = const <Question>[];
  int _index = 0;
  bool _revealed = false;
  bool? _correct;
  int _answered = 0;
  int _right = 0;
  bool _busy = false;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final List<Question> all =
        await ref.read(questionRepositoryProvider).getByBank(widget.bankId);
    final Map<int, QuestionStats> stats =
        await ref.read(learningRepositoryProvider).statsForBank(widget.bankId);
    if (!mounted) return;
    final List<Question> textQuestions = all
        .where((Question q) =>
            q.type != QuestionType.mcq && q.type != QuestionType.trueFalse)
        .toList(growable: false);
    final List<Question> selected = ref.read(questionSelectorProvider).select(
          questions: textQuestions,
          statsByQuestionId: stats,
          mode: widget.mode,
          randomOrder: widget.randomOrder,
        );
    setState(() {
      _items = selected;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    if (_loading) {
      return Scaffold(
        backgroundColor: palette.ground,
        body: const SafeArea(child: AppSkeletonList()),
      );
    }
    if (_items.isEmpty) {
      return AppPage(
        children: <Widget>[
          AppHeader(title: widget.bankTitle),
          EmptyState(
            icon: LucideIcons.fileQuestion,
            title: l10n.answerEmptyTitle,
            body: l10n.answerEmptyBody,
            action: AppButton(
              l10n.commonBack,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
        ],
      );
    }
    if (_finished) return _buildSummary(context, l10n, palette);
    final Question q = _items[_index];
    return AppPage(
      bottom: _revealed
          ? AppButton(
              _index >= _items.length - 1 ? l10n.quizFinish : l10n.quizNext,
              onPressed: _next,
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                AppButton(
                  l10n.answerCheck,
                  onPressed: _busy ? null : () => _check(q, typed: true),
                ),
                const SizedBox(height: 8),
                AppButton(
                  l10n.answerShow,
                  color: palette.soft,
                  foregroundColor: palette.primary,
                  onPressed: _busy ? null : () => _check(q, typed: false),
                ),
              ],
            ),
      children: <Widget>[
        AppHeader(title: _typeTitle(l10n, q)),
        const SizedBox(height: 8),
        Text(
          l10n.quizQuestionOf(_index + 1, _items.length),
          style: TextStyle(color: palette.sub, fontSize: 13),
        ),
        const SizedBox(height: 12),
        Container(
          constraints: const BoxConstraints(minHeight: 160),
          alignment: Alignment.center,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: palette.qBox,
            borderRadius: BorderRadius.circular(8),
          ),
          child: BidiText(
            q.text,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w600,
              height: 1.5,
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (!_revealed)
          TextField(
            controller: _typed,
            enabled: !_busy,
            minLines: q.type == QuestionType.fillBlank ? 1 : 3,
            maxLines: q.type == QuestionType.fillBlank ? 1 : 8,
            textDirection: q.type == QuestionType.translationWriting
                ? TextDirection.ltr
                : null,
            onChanged: (_) => setState(() {}),
            style: TextStyle(color: palette.text, fontSize: 15, height: 1.5),
            decoration: InputDecoration(
              hintText: l10n.answerTypeHint,
              hintStyle: TextStyle(color: palette.sub, fontSize: 15),
              filled: true,
              fillColor: palette.surface,
              contentPadding: const EdgeInsets.all(16),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: palette.primary, width: 2),
              ),
            ),
          )
        else ...<Widget>[
          AppCard(
            color: palette.tint(
              (_correct ?? false) ? palette.success : palette.danger,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Icon(
                      (_correct ?? false)
                          ? LucideIcons.circleCheck
                          : LucideIcons.circleX,
                      color: (_correct ?? false)
                          ? palette.success
                          : palette.danger,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        (_correct ?? false)
                            ? l10n.quizCorrect
                            : l10n.quizIncorrect,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: (_correct ?? false)
                              ? palette.success
                              : palette.danger,
                          fontSize: 16,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.answerCorrectLabel,
                  style: TextStyle(fontSize: 12, color: palette.sub),
                ),
                const SizedBox(height: 4),
                BidiText(
                  q.answerText,
                  style: TextStyle(
                    color: palette.text,
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                    height: 1.5,
                  ),
                ),
                if (q.acceptedAnswers.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 6),
                  Text(
                    l10n.answerAcceptedPrefix(q.acceptedAnswers.join(' · ')),
                    style: TextStyle(fontSize: 12, color: palette.sub),
                  ),
                ],
              ],
            ),
          ),
          if (q.explanation.isNotEmpty)
            ExplanationCard(
              text: q.explanation,
              margin: const EdgeInsets.only(top: 12),
            ),
          AiExplainButton(question: q),
        ],
      ],
    );
  }

  Widget _buildSummary(
    BuildContext context,
    AppLocalizations l10n,
    AppPalette palette,
  ) {
    final double rate = _answered == 0 ? 0 : _right / _answered;
    return AppPage(
      bottom: AppButton(
        l10n.quizDone,
        onPressed: () => Navigator.of(context).pop(),
      ),
      children: <Widget>[
        AppHeader(title: widget.bankTitle),
        const SizedBox(height: 24),
        Center(
          child: ProgressRing(
            value: rate,
            color: palette.primary,
            size: 140,
            textColor: palette.primary,
            fontSize: 22,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          l10n.answerSessionDone(_right, _answered),
          textAlign: TextAlign.center,
          style: TextStyle(
            color: palette.text,
            fontSize: 18,
            fontWeight: FontWeight.w700,
            height: 1.5,
          ),
        ),
      ],
    );
  }

  String _typeTitle(AppLocalizations l10n, Question q) {
    switch (q.type) {
      case QuestionType.fillBlank:
        return l10n.aiTypeFillBlank;
      case QuestionType.questionAnswer:
        return l10n.aiTypeQuestionAnswer;
      case QuestionType.translationWriting:
        return l10n.aiTypeTranslation;
      case QuestionType.definitions:
        return l10n.aiTypeDefinitions;
      case QuestionType.understandingAnalysis:
        return l10n.aiTypeUnderstanding;
      case QuestionType.mcq:
      case QuestionType.trueFalse:
        return l10n.answerPracticeTitle;
    }
  }

  Future<void> _check(Question q, {required bool typed}) async {
    if (_busy) return;
    bool correct = false;
    if (typed) {
      if (_typed.text.trim().isEmpty) return;
      final String input = normalizeAnswer(_typed.text);
      final Set<String> accepted = <String>{
        normalizeAnswer(q.answerText),
        for (final String alt in q.acceptedAnswers) normalizeAnswer(alt),
      }..remove('');
      correct = input.isNotEmpty && accepted.contains(input);
    }
    setState(() => _busy = true);
    try {
      final int? id = q.id;
      if (id != null) {
        await ref.read(learningRepositoryProvider).recordAnswer(
              questionId: id,
              selectedIndex: 0,
              correct: correct,
              now: DateTime.now(),
              masteryThreshold:
                  ref.read(settingsControllerProvider).masteryThreshold,
            );
        ref.invalidateLibraryCaches();
      }
      if (!mounted) return;
      setState(() {
        _revealed = true;
        _correct = correct;
        _answered++;
        if (correct) _right++;
        _busy = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
    }
  }

  void _next() {
    if (_index >= _items.length - 1) {
      setState(() => _finished = true);
      return;
    }
    setState(() {
      _index++;
      _revealed = false;
      _correct = null;
      _typed.clear();
    });
  }
}
