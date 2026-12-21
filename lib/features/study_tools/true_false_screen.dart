import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bidi_text.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/explanation_card.dart';
import '../../core/widgets/progress_bar.dart';
import '../../domain/entities/question.dart';
import '../../domain/services/true_false_builder.dart';
import '../../l10n/app_localizations.dart';

/// True/False practice: each question is paired with a proposed answer and the
/// student judges it. Every tap records a real answer through the learning
/// repository so mastery and weak topics stay accurate.
class TrueFalseScreen extends ConsumerStatefulWidget {
  const TrueFalseScreen({
    super.key,
    required this.bankId,
    required this.bankTitle,
    this.restrictToQuestionIds,
  });

  final int bankId;
  final String bankTitle;
  final List<int>? restrictToQuestionIds;

  @override
  ConsumerState<TrueFalseScreen> createState() => _TrueFalseScreenState();
}

class _TrueFalseScreenState extends ConsumerState<TrueFalseScreen> {
  bool _loading = true;
  bool _saving = false;
  Object? _error;
  List<TrueFalseItem> _items = const <TrueFalseItem>[];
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
      List<Question> all =
          await ref.read(questionRepositoryProvider).getByBank(widget.bankId);
      final List<int>? restrict = widget.restrictToQuestionIds;
      if (restrict != null) {
        all = all
            .where((Question q) => q.id != null && restrict.contains(q.id))
            .toList(growable: false);
      }
      final List<TrueFalseItem> items = const TrueFalseBuilder().buildAll(all);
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
    if (_loading) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.tfTitle)),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    if (_error != null) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.tfTitle)),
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
        appBar: AppBar(title: Text(l10n.tfTitle)),
        body: EmptyState(
          icon: LucideIcons.circleCheck,
          title: l10n.tfEmpty,
          body: l10n.modeEmptyHint,
        ),
      );
    }
    if (_finished) return _buildSummary(context, l10n);
    return _buildQuestion(context, l10n);
  }

  Widget _buildQuestion(BuildContext context, AppLocalizations l10n) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final TrueFalseItem item = _items[_index];
    final bool revealed = _selected != null;
    final String proposed = item.proposedOptionText ?? '';
    final bool judgedCorrect = revealed && _selected == item.isTrue;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.tfTitle)),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppTheme.pagePadding,
              4,
              AppTheme.pagePadding,
              0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  l10n.tfOf(_index + 1, _items.length),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                ),
                const SizedBox(height: 8),
                AppProgressBar(
                  value: (_index + 1) / _items.length,
                  height: 6,
                ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                AppTheme.pagePadding,
                18,
                AppTheme.pagePadding,
                16,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Container(
                    constraints: const BoxConstraints(minHeight: 180),
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF22424F) : AppTheme.ink,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        BidiText(
                          item.question.text,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            height: 1.45,
                          ),
                        ),
                        if (proposed.isNotEmpty) ...<Widget>[
                          const SizedBox(height: 14),
                          Text(
                            l10n.tfProposedAnswer(proposed),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.86),
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (revealed) ...<Widget>[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: (judgedCorrect ? AppTheme.success : scheme.error)
                            .withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        children: <Widget>[
                          Icon(
                            judgedCorrect
                                ? LucideIcons.circleCheck
                                : LucideIcons.circleX,
                            color:
                                judgedCorrect ? AppTheme.success : scheme.error,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              judgedCorrect
                                  ? l10n.tfCorrectFeedback
                                  : l10n.tfIncorrectFeedback,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: judgedCorrect
                                    ? AppTheme.success
                                    : scheme.error,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (item.question.explanation.isNotEmpty)
                      ExplanationCard(
                        text: item.question.explanation,
                        margin: const EdgeInsets.only(top: 10),
                      ),
                  ],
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
              child: revealed
                  ? SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: _next,
                        child: Text(
                          _index >= _items.length - 1
                              ? l10n.tfFinish
                              : l10n.tfNext,
                        ),
                      ),
                    )
                  : Row(
                      children: <Widget>[
                        Expanded(
                          child: _JudgeButton(
                            key: const ValueKey<String>('tf-true'),
                            label: l10n.tfTrue,
                            color: AppTheme.success,
                            icon: LucideIcons.check,
                            onTap: _saving ? null : () => _answer(true),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _JudgeButton(
                            key: const ValueKey<String>('tf-false'),
                            label: l10n.tfFalse,
                            color: AppTheme.danger,
                            icon: LucideIcons.x,
                            onTap: _saving ? null : () => _answer(false),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummary(BuildContext context, AppLocalizations l10n) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final double rate = _items.isEmpty ? 0 : _correct / _items.length;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.tfTitle)),
      body: Padding(
        padding: const EdgeInsets.all(AppTheme.pagePadding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const SizedBox(height: 20),
            Text(
              l10n.tfDoneTitle,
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
                  AppProgressBar(value: rate, height: 6),
                  const SizedBox(height: 14),
                  Text(
                    l10n.tfScore(_correct, _items.length),
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            const Spacer(),
            FilledButton(
              onPressed: _load,
              child: Text(l10n.tfRestart),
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

  Future<void> _answer(bool judgement) async {
    if (_saving || _selected != null) return;
    final TrueFalseItem item = _items[_index];
    final int? id = item.question.id;
    if (id == null) return;
    final bool judgedCorrect = judgement == item.isTrue;
    setState(() {
      _saving = true;
      _selected = judgement;
    });
    try {
      int selectedIndex = item.question.correctAnswerIndex;
      if (!judgedCorrect) {
        if (item.proposedOptionIndex != item.question.correctAnswerIndex) {
          selectedIndex = item.proposedOptionIndex;
        } else if (item.question.options.length > 1) {
          selectedIndex = item.question.correctAnswerIndex == 0 ? 1 : 0;
        }
      }
      await ref.read(learningRepositoryProvider).recordAnswer(
            questionId: id,
            selectedIndex: selectedIndex,
            correct: judgedCorrect,
            now: DateTime.now(),
            masteryThreshold:
                ref.read(settingsControllerProvider).masteryThreshold,
          );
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

class _JudgeButton extends StatelessWidget {
  const _JudgeButton({
    super.key,
    required this.label,
    required this.color,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final Color color;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: scheme.surface,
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
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(icon, color: color, size: 20),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: TextStyle(
                    color: color,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
