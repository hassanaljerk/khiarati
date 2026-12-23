import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bidi_text.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/explanation_card.dart';
import '../../domain/entities/flashcard.dart';
import '../../domain/entities/question.dart';
import '../../domain/entities/question_bank.dart';
import '../../domain/entities/question_stats.dart';
import '../../domain/entities/question_type.dart';
import '../../domain/services/smart_review.dart';
import '../../l10n/app_localizations.dart';
import 'flashcard_manager_screen.dart';
import '../../ui/motion/motion.dart';

class _CardItem {
  const _CardItem({
    required this.front,
    required this.back,
    required this.explanation,
    this.custom,
    this.question,
    this.bankTitle = '',
  });

  final String front;
  final String back;
  final String explanation;
  final FlashcardView? custom;
  final Question? question;
  final String bankTitle;

  bool get isCustom => custom?.flashcard.id != null;
}

/// Flashcard practice over a subject (or All Subjects): custom student-created
/// cards first (difficult cards first) and then auto cards derived from the
/// subject's multiple-choice questions. Every known/unknown marks real
/// persisted progress on the original card/question.
class FlashcardsScreen extends ConsumerStatefulWidget {
  const FlashcardsScreen({
    super.key,
    required this.bankId,
    required this.bankTitle,
  });

  final int? bankId;
  final String bankTitle;

  @override
  ConsumerState<FlashcardsScreen> createState() => _FlashcardsScreenState();
}

class _FlashcardsScreenState extends ConsumerState<FlashcardsScreen> {
  bool _loading = true;
  bool _saving = false;
  Object? _error;
  List<_CardItem> _items = const <_CardItem>[];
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
      final List<_CardItem> items = <_CardItem>[];
      final List<FlashcardView> custom = widget.bankId == null
          ? await ref.read(flashcardRepositoryProvider).allCards()
          : await ref
              .read(flashcardRepositoryProvider)
              .allForBank(widget.bankId!);
      // Difficult cards (unknown reviews) first, mastered last.
      final List<FlashcardView> ordered = List<FlashcardView>.of(custom)
        ..sort((FlashcardView a, FlashcardView b) {
          final bool ma = a.stats?.isMastered ?? false;
          final bool mb = b.stats?.isMastered ?? false;
          if (ma != mb) return ma ? 1 : -1;
          final int ua = a.stats?.unknownCount ?? 0;
          final int ub = b.stats?.unknownCount ?? 0;
          return ub.compareTo(ua);
        });
      for (final FlashcardView view in ordered) {
        items.add(
          _CardItem(
            front: view.flashcard.front,
            back: view.flashcard.back,
            explanation: view.flashcard.explanation,
            custom: view,
            bankTitle: view.bankTitle,
          ),
        );
      }

      final List<QuestionBank> banks =
          await ref.read(bankRepositoryProvider).getAll();
      final Map<int, QuestionStats> stats = <int, QuestionStats>{};
      final List<Question> questions = <Question>[];
      final Map<int, String> bankTitles = <int, String>{};
      for (final QuestionBank bank in banks) {
        final int? id = bank.id;
        if (id == null) continue;
        bankTitles[id] = bank.title;
        if (widget.bankId != null && widget.bankId != id) continue;
        final List<Question> rows = await ref
            .read(questionRepositoryProvider)
            .getByBank(id, type: QuestionType.mcq);
        questions.addAll(rows);
        stats.addAll(
            await ref.read(learningRepositoryProvider).statsForBank(id));
      }
      final List<Question> orderedQuestions = const SmartReview().order(
        questions: questions,
        statsByQuestionId: stats,
      );
      for (final Question question in orderedQuestions) {
        final String answer = question.correctAnswerText ?? '';
        if (answer.isEmpty) continue;
        items.add(
          _CardItem(
            front: question.text,
            back: answer,
            explanation: question.explanation,
            question: question,
            bankTitle: bankTitles[question.bankId] ?? '',
          ),
        );
      }
      if (!mounted) return;
      setState(() {
        _items = items;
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

  Future<void> _openManager() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FlashcardManagerScreen(
          bankId: widget.bankId,
          bankTitle: widget.bankTitle,
        ),
      ),
    );
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (_loading) {
      return Scaffold(
        appBar: _appBar(l10n),
        body: const AppSkeletonList(),
      );
    }
    if (_error != null) {
      return Scaffold(
        appBar: _appBar(l10n),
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
    if (_items.isEmpty) {
      return Scaffold(
        appBar: _appBar(l10n),
        body: EmptyState(
          icon: LucideIcons.layers,
          title: l10n.flashcardsEmpty,
          body: l10n.flashcardsCustomEmptyBody,
          action: FilledButton.icon(
            onPressed: _openManager,
            icon: const Icon(LucideIcons.plus, size: 18),
            label: Text(l10n.flashcardAdd),
          ),
        ),
      );
    }
    if (_finished) return _buildSummary(context, l10n);
    return _buildCard(context, l10n);
  }

  AppBar _appBar(AppLocalizations l10n) {
    return AppBar(
      title: Text(l10n.flashcardsTitle),
      actions: <Widget>[
        IconButton(
          tooltip: l10n.flashcardsManage,
          onPressed: _openManager,
          icon: const Icon(LucideIcons.notebookPen),
        ),
        const SizedBox(width: 4),
      ],
    );
  }

  Widget _buildCard(BuildContext context, AppLocalizations l10n) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final _CardItem item = _items[_index];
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
              l10n.flashcardsOf(_index + 1, _items.length),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
          ],
        ),
        actions: <Widget>[
          IconButton(
            tooltip: l10n.flashcardsManage,
            onPressed: _openManager,
            icon: const Icon(LucideIcons.notebookPen),
          ),
          const SizedBox(width: 4),
        ],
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
            if (widget.bankId == null && item.bankTitle.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  item.bankTitle,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: scheme.primary,
                  ),
                ),
              ),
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
                            item.front,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 26,
                              fontWeight: FontWeight.w700,
                              height: 1.45,
                            ),
                          ),
                          if (_flipped && item.back.isNotEmpty) ...<Widget>[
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
                              item.back,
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
                    if (_flipped && item.explanation.isNotEmpty)
                      ExplanationCard(
                        text: item.explanation,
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
    final _CardItem item = _items[_index];
    setState(() => _saving = true);
    try {
      final int threshold =
          ref.read(settingsControllerProvider).masteryThreshold;
      if (item.isCustom) {
        await ref.read(flashcardRepositoryProvider).recordReview(
              item.custom!.flashcard.id!,
              known: known,
              masteryThreshold: threshold,
            );
        if (widget.bankId == null) {
          ref.invalidate(customFlashcardsProvider(null));
        } else {
          ref.invalidate(customFlashcardsProvider(widget.bankId));
        }
      } else {
        final Question question = item.question!;
        final int? id = question.id;
        if (id != null) {
          int selected = question.correctAnswerIndex;
          if (!known && question.options.length > 1) {
            selected = question.correctAnswerIndex == 0 ? 1 : 0;
          }
          await ref.read(learningRepositoryProvider).recordAnswer(
                questionId: id,
                selectedIndex: selected,
                correct: known,
                now: DateTime.now(),
                masteryThreshold: threshold,
              );
          final int? bankId = widget.bankId;
          if (bankId != null) {
            ref.invalidate(studyPlanProvider(bankId));
            ref.invalidate(curriculumProvider(bankId));
          }
          ref.invalidate(banksControllerProvider);
          ref.invalidate(statisticsProvider);
          ref.invalidate(statisticsForBankProvider);
          ref.invalidate(dailyReviewProvider);
        }
      }
      if (!mounted) return;
      setState(() {
        _saving = false;
        if (known) {
          _known++;
        } else {
          _unknown++;
        }
        if (_index >= _items.length - 1) {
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
