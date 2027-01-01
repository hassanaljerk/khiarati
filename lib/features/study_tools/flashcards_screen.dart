import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_page.dart';
import '../../core/widgets/app_section.dart';
import '../../core/widgets/bidi_text.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/explanation_card.dart';
import '../../core/widgets/progress_ring.dart';
import '../../domain/entities/flashcard.dart';
import '../../domain/entities/question.dart';
import '../../domain/entities/question_bank.dart';
import '../../domain/entities/question_stats.dart';
import '../../domain/entities/question_type.dart';
import '../../domain/services/smart_review.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';
import '../ai/ai_explain_button.dart';
import 'flashcard_manager_screen.dart';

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

/// Flashcard practice over a subject (or All Subjects) in the approved design:
/// a dark flip card with a 3D turn, followed by forgot/remembered grading that
/// records real progress.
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
          await ref.read(learningRepositoryProvider).statsForBank(id),
        );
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
    await Navigator.of(context).push<void>(
      AppPageRoute<void>(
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
    final AppPalette palette = AppPalette.of(context);
    if (_loading) {
      return Scaffold(
        backgroundColor: palette.ground,
        body: const SafeArea(child: AppSkeletonList()),
      );
    }
    if (_error != null) {
      return AppPage(
        children: <Widget>[
          _header(l10n, palette),
          EmptyState(
            icon: LucideIcons.circleAlert,
            title: l10n.commonError,
            body: l10n.errorUnexpected,
            action: AppButton(l10n.commonRetry, onPressed: _load),
          ),
        ],
      );
    }
    if (_items.isEmpty) {
      return AppPage(
        children: <Widget>[
          _header(l10n, palette),
          EmptyState(
            icon: LucideIcons.layers,
            title: l10n.flashcardsEmpty,
            body: l10n.flashcardsCustomEmptyBody,
            action: AppButton(l10n.flashcardAdd, onPressed: _openManager),
          ),
        ],
      );
    }
    if (_finished) return _buildSummary(context, l10n, palette);
    return _buildCard(context, l10n, palette);
  }

  Widget _header(AppLocalizations l10n, AppPalette palette) {
    return AppHeader(
      title: l10n.flashcardsTitle,
      actions: <Widget>[
        IconButton(
          tooltip: l10n.flashcardsManage,
          onPressed: _openManager,
          icon: Icon(LucideIcons.notebookPen, color: palette.text),
        ),
      ],
    );
  }

  Widget _buildCard(
    BuildContext context,
    AppLocalizations l10n,
    AppPalette palette,
  ) {
    final _CardItem item = _items[_index];
    final bool still = MediaQuery.disableAnimationsOf(context);
    return AppPage(
      bottom: !_flipped
          ? AppButton(
              l10n.flashcardsFlip,
              key: const ValueKey<String>('flashcard-flip'),
              onPressed: _saving ? null : () => setState(() => _flipped = true),
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: AppButton(
                        l10n.flashcardsForgot,
                        key: const ValueKey<String>('flashcard-forgot'),
                        color: palette.soft,
                        foregroundColor: palette.danger,
                        onPressed: _saving ? null : () => _answer(known: false),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: AppButton(
                        l10n.flashcardsRemembered,
                        key: const ValueKey<String>('flashcard-known'),
                        color: palette.soft,
                        foregroundColor: palette.success,
                        onPressed: _saving ? null : () => _answer(known: true),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                TextButton(
                  onPressed:
                      _saving ? null : () => setState(() => _flipped = false),
                  child: Text(l10n.flashcardsShowFront),
                ),
              ],
            ),
      children: <Widget>[
        _header(l10n, palette),
        const SizedBox(height: 8),
        Text(
          l10n.flashcardsOf(_index + 1, _items.length),
          style: TextStyle(color: palette.sub, fontSize: 13),
        ),
        if (widget.bankId == null && item.bankTitle.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              item.bankTitle,
              style: TextStyle(
                color: palette.primary,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        const SizedBox(height: 24),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _saving ? null : () => setState(() => _flipped = !_flipped),
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(end: _flipped ? 1 : 0),
            duration: still ? Duration.zero : const Duration(milliseconds: 360),
            curve: Curves.easeInOutCubic,
            builder: (BuildContext context, double v, Widget? child) {
              final bool second = v > 0.5;
              return Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.001)
                  ..rotateY((second ? v - 1 : v) * math.pi),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 320),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: palette.qBox,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: BidiText(
                    second ? item.back : item.front,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: second ? 18 : 32,
                      fontWeight: FontWeight.w700,
                      height: 1.5,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        if (_flipped) ...<Widget>[
          if (item.explanation.isNotEmpty)
            ExplanationCard(
              text: item.explanation,
              margin: const EdgeInsets.only(top: 12),
            ),
          if (item.custom != null)
            AiExplainButton(flashcard: item.custom!.flashcard)
          else if (item.question != null)
            AiExplainButton(question: item.question!),
        ],
      ],
    );
  }

  Widget _buildSummary(
    BuildContext context,
    AppLocalizations l10n,
    AppPalette palette,
  ) {
    final int total = _known + _unknown;
    final double rate = total == 0 ? 0 : _known / total;
    return AppPage(
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          AppButton(l10n.flashcardsRestart, onPressed: _load),
          const SizedBox(height: 10),
          AppButton(
            l10n.commonDone,
            onPressed: () => Navigator.of(context).pop(),
            color: palette.soft,
            foregroundColor: palette.text,
          ),
        ],
      ),
      children: <Widget>[
        _header(l10n, palette),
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
          l10n.flashcardsDoneTitle,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: palette.text,
            fontSize: 22,
            fontWeight: FontWeight.w700,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          l10n.flashcardsDoneBody(_known, _unknown),
          textAlign: TextAlign.center,
          style: TextStyle(color: palette.sub, fontSize: 15, height: 1.5),
        ),
      ],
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
