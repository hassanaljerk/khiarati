import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bidi_text.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/explanation_card.dart';
import '../../domain/entities/question.dart';
import '../../domain/entities/question_type.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';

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

/// Interactive practice for answer-based collections: type-or-reveal answer,
/// exact/accepted answer checking, feedback and persisted learning history
/// through LearningRepository.
class AnswerPracticeScreen extends ConsumerStatefulWidget {
  const AnswerPracticeScreen({
    super.key,
    required this.bankId,
    required this.bankTitle,
  });

  final int bankId;
  final String bankTitle;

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
    if (!mounted) return;
    setState(() {
      _items = all
          .where((Question q) =>
              q.type != QuestionType.mcq && q.type != QuestionType.trueFalse)
          .toList(growable: false);
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (_loading) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.bankTitle)),
        body: const AppSkeletonList(),
      );
    }
    if (_items.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.bankTitle)),
        body: EmptyState(
          icon: LucideIcons.fileQuestion,
          title: l10n.answerEmptyTitle,
          body: l10n.answerEmptyBody,
          action: OutlinedButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.commonBack),
          ),
        ),
      );
    }
    if (_finished) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.bankTitle)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Icon(LucideIcons.circleCheck,
                    size: 48, color: AppTheme.success),
                const SizedBox(height: 12),
                Text(
                  l10n.answerSessionDone(_right, _answered),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(l10n.quizDone),
                ),
              ],
            ),
          ),
        ),
      );
    }
    final Question q = _items[_index];
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.bankTitle,
            maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppTheme.pagePadding,
          16,
          AppTheme.pagePadding,
          28,
        ),
        children: <Widget>[
          Text(
            l10n.quizQuestionOf(_index + 1, _items.length),
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(20),
            ),
            child: BidiText(
              q.text,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                height: 1.45,
              ),
            ),
          ),
          const SizedBox(height: 14),
          if (!_revealed) ...<Widget>[
            TextField(
              controller: _typed,
              enabled: !_busy,
              minLines: 1,
              maxLines: 4,
              decoration: InputDecoration(
                hintText: l10n.answerTypeHint,
                filled: true,
                fillColor: scheme.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _busy ? null : () => _check(q, typed: true),
              icon: const Icon(LucideIcons.check, size: 18),
              label: Text(l10n.answerCheck),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _busy ? null : () => _check(q, typed: false),
              icon: const Icon(LucideIcons.eye, size: 18),
              label: Text(l10n.answerShow),
            ),
          ] else ...<Widget>[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: (_correct ?? false)
                    ? AppTheme.success.withValues(alpha: 0.12)
                    : scheme.errorContainer.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    (_correct ?? false) ? l10n.quizCorrect : l10n.quizIncorrect,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color:
                          (_correct ?? false) ? AppTheme.success : scheme.error,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.answerCorrectLabel,
                    style: TextStyle(
                      fontSize: 12,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 4),
                  BidiText(
                    q.answerText,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                  if (q.acceptedAnswers.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 6),
                    Text(
                      l10n.answerAcceptedPrefix(q.acceptedAnswers.join(' · ')),
                      style: TextStyle(
                        fontSize: 12,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (q.explanation.isNotEmpty)
              ExplanationCard(
                text: q.explanation,
                margin: const EdgeInsets.only(top: 10),
              ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _next,
              child: Text(
                _index >= _items.length - 1 ? l10n.quizFinish : l10n.quizNext,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _check(Question q, {required bool typed}) async {
    if (_busy) return;
    bool correct = false;
    if (typed) {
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
