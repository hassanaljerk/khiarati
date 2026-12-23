import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/progress_bar.dart';
import '../../domain/entities/exam_record.dart';
import '../../domain/entities/question.dart';
import '../../domain/entities/question_bank.dart';
import '../../domain/entities/question_type.dart';
import '../../l10n/app_localizations.dart';
import 'exam_screen.dart';
import '../../ui/motion/motion.dart';

/// Configures a timed exam from one subject (or a restricted lecture/group):
/// number of questions and duration. Questions and options are randomized for
/// each attempt, while history is still stored in canonical option order.
class ExamSetupScreen extends ConsumerStatefulWidget {
  const ExamSetupScreen({
    super.key,
    required this.bankId,
    required this.bankTitle,
    this.restrictToQuestionIds,
  });

  final int? bankId;
  final String bankTitle;
  final List<int>? restrictToQuestionIds;

  @override
  ConsumerState<ExamSetupScreen> createState() => _ExamSetupScreenState();
}

class _ExamSetupScreenState extends ConsumerState<ExamSetupScreen> {
  static const List<int> _durations = <int>[10, 20, 30];

  bool _loading = true;
  Object? _error;
  List<Question> _questions = const <Question>[];
  int? _questionCount;
  int _duration = 20;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      List<Question> all = <Question>[];
      final int? bankId = widget.bankId;
      if (bankId != null) {
        all = await ref
            .read(questionRepositoryProvider)
            .getByBank(bankId, type: QuestionType.mcq);
      } else {
        final List<QuestionBank> banks =
            await ref.read(bankRepositoryProvider).getAll();
        for (final QuestionBank bank in banks) {
          if (bank.id == null) continue;
          final List<Question> rows = await ref
              .read(questionRepositoryProvider)
              .getByBank(bank.id!, type: QuestionType.mcq);
          for (final Question q in rows) {
            all.add(
              q.topic.trim().isEmpty ? q.copyWith(topic: bank.title) : q,
            );
          }
        }
      }
      final List<int>? restrict = widget.restrictToQuestionIds;
      if (restrict != null) {
        all = all
            .where((Question q) => q.id != null && restrict.contains(q.id))
            .toList(growable: false);
      }
      if (!mounted) return;
      setState(() {
        _questions = all;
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

  List<int> get _countOptions {
    final int available = _questions.length;
    final List<int> options = <int>[];
    for (final int value in const <int>[10, 20, 30]) {
      if (available > value) options.add(value);
    }
    options.add(available);
    return options;
  }

  int get _selectedCount {
    final List<int> options = _countOptions;
    final int? chosen = _questionCount;
    if (chosen != null && options.contains(chosen)) return chosen;
    if (_questions.length >= 20 && options.contains(20)) return 20;
    return _questions.length;
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (_loading) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.examSetupTitle)),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    if (_error != null) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.examSetupTitle)),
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
        appBar: AppBar(title: Text(l10n.examSetupTitle)),
        body: EmptyState(
          icon: LucideIcons.timer,
          title: l10n.examNoQuestions,
          body: l10n.modeEmptyHint,
        ),
      );
    }
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final List<int> options = _countOptions;
    final int selectedCount = _selectedCount;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.examSetupTitle)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppTheme.pagePadding,
          12,
          AppTheme.pagePadding,
          24,
        ),
        children: <Widget>[
          Text(
            widget.bankTitle,
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 22),
          Text(
            l10n.examSetupQuestions,
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final int value in options)
                ChoiceChip(
                  label: Text(
                    value == _questions.length ? l10n.examSetupAll : '$value',
                  ),
                  selected: value == selectedCount,
                  onSelected: (_) => setState(() => _questionCount = value),
                ),
            ],
          ),
          const SizedBox(height: 22),
          Text(
            l10n.examSetupDuration,
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final int minutes in _durations)
                ChoiceChip(
                  label: Text(l10n.examMinutes(minutes)),
                  selected: minutes == _duration,
                  onSelected: (_) => setState(() => _duration = minutes),
                ),
            ],
          ),
          const SizedBox(height: 24),
          Text(
            l10n.examRecentTitle,
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          _RecentExams(bankId: widget.bankId),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppTheme.pagePadding,
            8,
            AppTheme.pagePadding,
            12,
          ),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () => _start(selectedCount),
              child: Text(l10n.examStart),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _start(int count) async {
    final List<Question> picked = List<Question>.of(_questions)
      ..shuffle(Random());
    final List<Question> examQuestions =
        picked.take(count).toList(growable: false);
    final bool? done = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => ExamScreen(
          bankId: widget.bankId,
          bankTitle: widget.bankTitle,
          questions: examQuestions,
          durationMinutes: _duration,
        ),
      ),
    );
    if (done == true && mounted) Navigator.of(context).pop();
  }
}

class _RecentExams extends ConsumerWidget {
  const _RecentExams({required this.bankId});

  final int? bankId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final AsyncValue<List<ExamRecord>> exams =
        ref.watch(recentExamsProvider(bankId));
    return exams.when(
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (Object error, StackTrace stack) => Text(
        l10n.errorUnexpected,
        style: TextStyle(color: scheme.error),
      ),
      data: (List<ExamRecord> records) {
        if (records.isEmpty) {
          return Text(
            l10n.examNoHistory,
            style: TextStyle(color: scheme.onSurfaceVariant),
          );
        }
        final String locale = Localizations.localeOf(context).toLanguageTag();
        return Column(
          children: <Widget>[
            for (final ExamRecord record in records.take(5))
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
                decoration: BoxDecoration(
                  color: scheme.surface,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            bankId == null
                                ? record.bankTitle
                                : DateFormat.yMMMd(locale)
                                    .format(record.finishedAt),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          formatPercent(context, record.accuracy),
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: scheme.primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.examResultsSubtitle(
                        record.correctCount,
                        record.totalQuestions,
                      ),
                      style: TextStyle(
                        fontSize: 12,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 8),
                    AppProgressBar(value: record.accuracy, height: 5),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
