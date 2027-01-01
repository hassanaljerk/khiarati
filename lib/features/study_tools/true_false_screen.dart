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
import '../../core/widgets/progress_bar.dart';
import '../../core/widgets/progress_ring.dart';
import '../../data/repositories/question_repository.dart';
import '../../domain/entities/question.dart';
import '../../domain/entities/question_bank.dart';
import '../../domain/entities/question_type.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';
import '../ai/ai_explain_button.dart';
import 'true_false_manager_screen.dart';

/// Dedicated True/False practice over stored True/False question types in the
/// approved design. Answers are recorded through the shared learning
/// repository so mastery, wrong notebook and statistics stay linked.
class TrueFalseScreen extends ConsumerStatefulWidget {
  const TrueFalseScreen({
    super.key,
    required this.bankId,
    required this.bankTitle,
  });

  /// Null means All Subjects: practice every stored True/False question.
  final int? bankId;
  final String bankTitle;

  @override
  ConsumerState<TrueFalseScreen> createState() => _TrueFalseScreenState();
}

class _TrueFalseScreenState extends ConsumerState<TrueFalseScreen> {
  bool _loading = true;
  bool _saving = false;
  Object? _error;
  List<Question> _items = const <Question>[];
  int _index = 0;
  bool? _selected;
  bool _finished = false;
  int _correct = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
      _index = 0;
      _selected = null;
      _finished = false;
      _correct = 0;
    });
    try {
      final List<Question> items =
          await loadTrueFalseQuestions(ref, widget.bankId);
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
            icon: LucideIcons.circleCheck,
            title: l10n.tfEmptyTitle,
            body: l10n.tfEmptyBody,
            action: AppButton(l10n.tfAdd, onPressed: _openManager),
          ),
        ],
      );
    }
    if (_finished) return _buildSummary(context, l10n, palette);
    return _buildQuestion(context, l10n, palette);
  }

  Widget _header(AppLocalizations l10n, AppPalette palette) {
    return AppHeader(
      title: l10n.tfTitle,
      actions: <Widget>[
        IconButton(
          tooltip: l10n.tfManage,
          onPressed: _openManager,
          icon: Icon(LucideIcons.listChecks, color: palette.text),
        ),
      ],
    );
  }

  Future<void> _openManager() async {
    await Navigator.of(context).push<void>(
      AppPageRoute<void>(
        builder: (_) => TrueFalseManagerScreen(
          bankId: widget.bankId,
          bankTitle: widget.bankTitle,
        ),
      ),
    );
    _load();
    final int? id = widget.bankId;
    if (id != null) {
      ref.invalidate(studyPlanProvider(id));
      ref.invalidate(curriculumProvider(id));
    }
    ref.invalidate(banksControllerProvider);
    ref.invalidate(statisticsProvider);
    ref.invalidate(statisticsForBankProvider);
    ref.invalidate(dailyReviewProvider);
  }

  Widget _buildQuestion(
    BuildContext context,
    AppLocalizations l10n,
    AppPalette palette,
  ) {
    final Question question = _items[_index];
    final bool correctAnswerIsTrue = question.correctAnswerIndex == 0;
    final bool revealed = _selected != null;
    final bool judgedCorrect = revealed && _selected == correctAnswerIsTrue;

    return AppPage(
      bottom: revealed
          ? AppButton(
              _index >= _items.length - 1 ? l10n.tfFinish : l10n.tfNext,
              onPressed: _next,
            )
          : null,
      children: <Widget>[
        _header(l10n, palette),
        const SizedBox(height: 16),
        Text(
          l10n.tfOf(_index + 1, _items.length),
          style: TextStyle(color: palette.sub, fontSize: 13),
        ),
        const SizedBox(height: 8),
        AppProgressBar(
          value: (_index + 1) / _items.length,
          height: 6,
          color: palette.primary,
        ),
        const SizedBox(height: 20),
        AppCard(
          child: SizedBox(
            height: 200,
            child: Center(
              child: BidiText(
                question.text,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: palette.text,
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  height: 1.5,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: <Widget>[
            Expanded(
              child: _ChoiceCard(
                key: const ValueKey<String>('tf-true'),
                value: true,
                revealed: revealed,
                picked: _selected == true,
                correct: correctAnswerIsTrue,
                onTap: revealed || _saving ? null : () => _answer(true),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _ChoiceCard(
                key: const ValueKey<String>('tf-false'),
                value: false,
                revealed: revealed,
                picked: _selected == false,
                correct: !correctAnswerIsTrue,
                onTap: revealed || _saving ? null : () => _answer(false),
              ),
            ),
          ],
        ),
        if (revealed) ...<Widget>[
          const SizedBox(height: 16),
          Text(
            judgedCorrect ? l10n.tfCorrectFeedback : l10n.tfIncorrectFeedback,
            style: TextStyle(
              color: palette.text,
              fontSize: 15,
              fontWeight: FontWeight.w600,
              height: 1.5,
            ),
          ),
          if (question.explanation.isNotEmpty)
            ExplanationCard(
              text: question.explanation,
              margin: const EdgeInsets.only(top: 12),
            ),
          AiExplainButton(question: question),
        ],
      ],
    );
  }

  Widget _buildSummary(
    BuildContext context,
    AppLocalizations l10n,
    AppPalette palette,
  ) {
    final double rate = _items.isEmpty ? 0 : _correct / _items.length;
    return AppPage(
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          AppButton(l10n.tfRestart, onPressed: _load),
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
          l10n.tfDoneTitle,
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
          l10n.tfScore(_correct, _items.length),
          textAlign: TextAlign.center,
          style: TextStyle(color: palette.sub, fontSize: 15, height: 1.5),
        ),
      ],
    );
  }

  Future<void> _answer(bool judgement) async {
    if (_saving || _selected != null) return;
    final Question question = _items[_index];
    final int? id = question.id;
    if (id == null) return;
    final bool isTrue = question.correctAnswerIndex == 0;
    final bool judgedCorrect = judgement == isTrue;
    setState(() {
      _saving = true;
      _selected = judgement;
    });
    try {
      await ref.read(learningRepositoryProvider).recordAnswer(
            questionId: id,
            selectedIndex:
                judgedCorrect ? question.correctAnswerIndex : (isTrue ? 1 : 0),
            correct: judgedCorrect,
            now: DateTime.now(),
            masteryThreshold:
                ref.read(settingsControllerProvider).masteryThreshold,
          );
      ref.invalidateLibraryCaches();
      if (!mounted) return;
      setState(() {
        _saving = false;
        if (judgedCorrect) _correct++;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _selected = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).errorUnexpected)),
      );
    }
  }

  void _next() {
    if (_index >= _items.length - 1) {
      setState(() => _finished = true);
      return;
    }
    setState(() {
      _index++;
      _selected = null;
    });
  }
}

/// Loads stored True/False questions for one subject or all subjects.
Future<List<Question>> loadTrueFalseQuestions(
  WidgetRef ref,
  int? bankId,
) async {
  final QuestionRepository repository = ref.read(questionRepositoryProvider);
  if (bankId != null) {
    return repository.getByBank(bankId, type: QuestionType.trueFalse);
  }
  final List<QuestionBank> banks =
      await ref.read(bankRepositoryProvider).getAll();
  final List<Question> all = <Question>[];
  for (final QuestionBank bank in banks) {
    if (bank.id == null) continue;
    all.addAll(
      await repository.getByBank(bank.id!, type: QuestionType.trueFalse),
    );
  }
  return all;
}

class _ChoiceCard extends StatelessWidget {
  const _ChoiceCard({
    super.key,
    required this.value,
    required this.revealed,
    required this.picked,
    required this.correct,
    required this.onTap,
  });

  final bool value;
  final bool revealed;
  final bool picked;
  final bool correct;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    final Color color = value ? palette.success : palette.danger;
    final bool shown = revealed && (correct || picked);
    return AppCard(
      color: shown ? palette.tint(color) : null,
      onTap: onTap,
      child: SizedBox(
        height: 100,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Icon(
              value ? LucideIcons.check : LucideIcons.x,
              color: color,
              size: 32,
            ),
            const SizedBox(height: 4),
            Text(
              value ? l10n.tfTrue : l10n.tfFalse,
              style: TextStyle(
                color: palette.text,
                fontSize: 16,
                fontWeight: FontWeight.w600,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
