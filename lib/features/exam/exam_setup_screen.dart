import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/theme/app_palette.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_page.dart';
import '../../core/widgets/app_section.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/progress_bar.dart';
import '../../domain/entities/exam_record.dart';
import '../../domain/entities/question.dart';
import '../../domain/entities/question_bank.dart';
import '../../domain/entities/question_type.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';
import 'exam_screen.dart';

/// Configures a timed exam from one subject (or a restricted group) in the
/// approved row-based design.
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
          AppHeader(title: l10n.examSetupTitle),
          EmptyState(
            icon: LucideIcons.circleAlert,
            title: l10n.commonError,
            body: l10n.errorUnexpected,
            action: AppButton(l10n.commonRetry, onPressed: _load),
          ),
        ],
      );
    }
    if (_questions.isEmpty) {
      return AppPage(
        children: <Widget>[
          AppHeader(title: l10n.examSetupTitle),
          EmptyState(
            icon: LucideIcons.timer,
            title: l10n.examNoQuestions,
            body: l10n.modeEmptyHint,
          ),
        ],
      );
    }
    final List<int> options = _countOptions;
    final int selectedCount = _selectedCount;
    return AppPage(
      bottom: AppButton(
        l10n.examStart,
        onPressed: () => _start(selectedCount),
      ),
      children: <Widget>[
        AppHeader(title: l10n.examSetupTitle),
        const SizedBox(height: 8),
        Text(
          widget.bankTitle,
          style: TextStyle(
            color: palette.sub,
            fontSize: 14,
            height: 1.5,
          ),
        ),
        AppSectionTitle(l10n.examSetupQuestions),
        for (final int value in options)
          AppActionRow(
            icon: value == selectedCount
                ? LucideIcons.circleDot
                : LucideIcons.circle,
            title: value == _questions.length ? l10n.examSetupAll : '$value',
            subtitle: l10n.banksQuestionCount(value),
            onTap: () => setState(() => _questionCount = value),
          ),
        AppSectionTitle(l10n.examSetupDuration),
        for (final int minutes in _durations)
          AppActionRow(
            icon: minutes == _duration
                ? LucideIcons.circleDot
                : LucideIcons.circle,
            title: l10n.examMinutes(minutes),
            subtitle: '',
            onTap: () => setState(() => _duration = minutes),
          ),
        AppSectionTitle(l10n.examRecentTitle),
        _RecentExams(bankId: widget.bankId),
      ],
    );
  }

  Future<void> _start(int count) async {
    final List<Question> picked = List<Question>.of(_questions)
      ..shuffle(Random());
    final List<Question> examQuestions =
        picked.take(count).toList(growable: false);
    final bool? done = await Navigator.of(context).push<bool>(
      AppPageRoute<bool>(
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
    final AppPalette palette = AppPalette.of(context);
    final AsyncValue<List<ExamRecord>> exams =
        ref.watch(recentExamsProvider(bankId));
    return exams.when(
      loading: () => const SizedBox(height: 24),
      error: (Object error, StackTrace stack) => Text(
        l10n.errorUnexpected,
        style: TextStyle(color: palette.danger),
      ),
      data: (List<ExamRecord> records) {
        if (records.isEmpty) {
          return Text(
            l10n.examNoHistory,
            style: TextStyle(color: palette.sub, fontSize: 13),
          );
        }
        final String locale = Localizations.localeOf(context).toLanguageTag();
        return Column(
          children: <Widget>[
            for (final ExamRecord record in records.take(5))
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: AppCard(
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
                              style: TextStyle(
                                color: palette.text,
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            formatPercent(context, record.accuracy),
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: palette.primary,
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
                          fontSize: 13,
                          color: palette.sub,
                        ),
                      ),
                      const SizedBox(height: 8),
                      AppProgressBar(
                        value: record.accuracy,
                        height: 5,
                        color: palette.primary,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
