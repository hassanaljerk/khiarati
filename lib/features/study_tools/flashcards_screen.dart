import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bidi_text.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/explanation_card.dart';
import '../../domain/entities/question.dart';
import '../../domain/services/smart_review.dart';
import '../../l10n/app_localizations.dart';

/// Flashcard practice over a subject's questions. Flipping reveals the answer
/// and explanation; "I knew it" / "I didn't know" record a real answer through
/// the learning repository, so mastery and weak-topic stats stay accurate.
class FlashcardsScreen extends ConsumerStatefulWidget {
  const FlashcardsScreen({
    super.key,
    required this.bankId,
    required this.bankTitle,
  });

  final int bankId;
  final String bankTitle;

  @override
  ConsumerState<FlashcardsScreen> createState() => _FlashcardsScreenState();
}

class _FlashcardsScreenState extends ConsumerState<FlashcardsScreen> {
  bool _loading = true;
  bool _saving = false;
  Object? _error;
  List<Question> _questions = const <Question>[];
  int _index = 0;
  bool _flipped = false;
  int _known = 0;
  int _unknown = 0;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
      _finished = false;
      _index = 0;
      _flipped = false;
      _known = 0;
      _unknown = 0;
    });
    try {
      final List<Question> all =
          await ref.read(questionRepositoryProvider).getByBank(widget.bankId);
      final List<Question> ordered = const SmartReview().order(
        questions: all,
        statsByQuestionId: await ref
            .read(learningRepositoryProvider)
            .statsForBank(widget.bankId),
      );
      if (!mounted) return;
      setState(() {
        _questions = ordered;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (_loading) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.flashcardsTitle)),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    if (_error != null) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.flashcardsTitle)),
        body: EmptyState(
          icon: LucideIcons.circleAlert,
          title: l10n.commonError,
          body: l10n.errorUnexpected,
          action: FilledButton(
            onPressed: _load,
            child: Text(l10n.commonRetry),
          ),
        ),
      );
    }
    if (_questions.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.flashcardsTitle)),
        body: EmptyState(
          icon: LucideIcons.layers,
          title: l10n.flashcardsEmpty,
          body: l10n.modeEmptyHint,
        ),
      );
    }
    if (_finished) return _buildSummary(context, l10n);
    return _buildCard(context, l10n);
  }

  Widget _buildCard(BuildContext context, AppLocalizations l10n) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Question question = _questions[_index];
    final String answer = question.correctAnswerText ?? '';
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              l10n.flashcardsTitle,
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            Text(
              l10n.flashcardsOf(_index + 1, _questions.length),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
          ],
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppTheme.pagePadding,
          12,
          AppTheme.pagePadding,
          16,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Container(
                      constraints: const BoxConstraints(minHeight: 320),
                      padding: const EdgeInsets.all(24),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF22424F) : AppTheme.ink,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          BidiText(
                            question.text,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 26,
                              fontWeight: FontWeight.w700,
                              height: 1.45,
                            ),
                          ),
                          if (_flipped && answer.isNotEmpty) ...<Widget>[
                            const SizedBox(height: 22),
                            Container(
                              height: 1,
                              color: Colors.white.withValues(alpha: 0.2),
                            ),
                            const SizedBox(height: 18),
                            Text(
                              l10n.flashcardsAnswer,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.7),
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 6),
                            BidiText(
                              answer,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (_flipped && question.explanation.isNotEmpty)
                      ExplanationCard(
                        text: question.explanation,
                        margin: const EdgeInsets.only(top: 12),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (!_flipped)
              FilledButton(
                key: const ValueKey<String>('flashcard-flip'),
                onPressed:
                    _saving ? null : () => setState(() => _flipped = true),
                child: Text(l10n.flashcardsFlip),
              )
            else
              Row(
                children: <Widget>[
                  Expanded(
                    child: TextButton(
                      key: const ValueKey<String>('flashcard-forgot'),
                      onPressed: _saving ? null : () => _answer(known: false),
                      style: TextButton.styleFrom(
                        backgroundColor: scheme.surface,
                        foregroundColor: AppTheme.danger,
                        minimumSize: const Size(64, 52),
                      ),
                      child: Text(l10n.flashcardsForgot),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextButton(
                      key: const ValueKey<String>('flashcard-known'),
                      onPressed: _saving ? null : () => _answer(known: true),
                      style: TextButton.styleFrom(
                        backgroundColor: scheme.surface,
                        foregroundColor: AppTheme.success,
                        minimumSize: const Size(64, 52),
                      ),
                      child: Text(l10n.flashcardsRemembered),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummary(BuildContext context, AppLocalizations l10n) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final int total = _known + _unknown;
    final double rate = total == 0 ? 0 : _known / total;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.flashcardsTitle)),
      body: Padding(
        padding: const EdgeInsets.all(AppTheme.pagePadding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const SizedBox(height: 20),
            Text(
              l10n.flashcardsDoneTitle,
              textAlign: TextAlign.center,
              style: Theme.of(context)
                  .textTheme
                  .headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: scheme.surface,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                children: <Widget>[
                  Text(
                    '${(rate * 100).round()}%',
                    style: TextStyle(
                      fontSize: 46,
                      fontWeight: FontWeight.w700,
                      color: scheme.primary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: rate,
                      minHeight: 6,
                      color: scheme.primary,
                      backgroundColor: scheme.primary.withValues(alpha: 0.14),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    l10n.flashcardsDoneBody(_known, _unknown),
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            const Spacer(),
            FilledButton(
              onPressed: _load,
              child: Text(l10n.flashcardsRestart),
            ),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l10n.commonDone),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _answer({required bool known}) async {
    if (_saving) return;
    final Question question = _questions[_index];
    final int? id = question.id;
    if (id == null) return;
    setState(() => _saving = true);
    try {
      // A "didn't know" answer is stored as a real wrong answer using another
      // option's canonical index, so the learning engine records the mistake.
      int selected = question.correctAnswerIndex;
      if (!known && question.options.length > 1) {
        selected = question.correctAnswerIndex == 0 ? 1 : 0;
      }
      await ref.read(learningRepositoryProvider).recordAnswer(
            questionId: id,
            selectedIndex: selected,
            correct: known,
            now: DateTime.now(),
            masteryThreshold:
                ref.read(settingsControllerProvider).masteryThreshold,
          );
      if (!mounted) return;
      setState(() {
        _saving = false;
        if (known) {
          _known++;
        } else {
          _unknown++;
        }
        if (_index >= _questions.length - 1) {
          _finished = true;
        } else {
          _index++;
          _flipped = false;
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).errorUnexpected)),
      );
    }
  }
}
