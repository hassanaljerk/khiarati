import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_page.dart';
import '../../core/widgets/app_section.dart';
import '../../domain/entities/daily_review.dart';
import '../../domain/entities/study_mode.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';
import '../exam/exam_setup_screen.dart';
import '../quiz/quiz_screen.dart';
import '../subjects/subject_picker_screen.dart';
import 'bookmarks_screen.dart';
import 'error_notebook_screen.dart';
import 'flashcards_screen.dart';
import 'notes_screen.dart';
import 'terms_screen.dart';
import 'true_false_screen.dart';

/// Dedicated Study Tools screen opened from the single Study Tools container on
/// Home. Shows all tools in a responsive two-column card grid.
class StudyToolsScreen extends ConsumerWidget {
  const StudyToolsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    final List<_ToolEntry> tools = <_ToolEntry>[
      _ToolEntry(
          'flashcards',
          LucideIcons.layers,
          l10n.toolFlashcards,
          l10n.toolFlashcardsDesc,
          (SubjectChoice c) =>
              FlashcardsScreen(bankId: c.bankId, bankTitle: c.title)),
      _ToolEntry(
          'errors',
          LucideIcons.notebookPen,
          l10n.toolErrors,
          l10n.toolErrorsDesc,
          (SubjectChoice c) =>
              ErrorNotebookScreen(bankId: c.bankId, bankTitle: c.title)),
      _ToolEntry(
          'notes',
          LucideIcons.stickyNote,
          l10n.toolNotes,
          l10n.toolNotesDesc,
          (SubjectChoice c) =>
              NotesScreen(bankId: c.bankId, bankTitle: c.title)),
      _ToolEntry(
          'bookmarks',
          LucideIcons.bookmark,
          l10n.toolBookmarks,
          l10n.toolBookmarksDesc,
          (SubjectChoice c) =>
              BookmarksScreen(bankId: c.bankId, bankTitle: c.title)),
      _ToolEntry(
          'true_false',
          LucideIcons.circleCheck,
          l10n.toolTrueFalse,
          l10n.toolTrueFalseDesc,
          (SubjectChoice c) =>
              TrueFalseScreen(bankId: c.bankId, bankTitle: c.title)),
      _ToolEntry(
          'terms',
          LucideIcons.languages,
          l10n.toolTerms,
          l10n.toolTermsDesc,
          (SubjectChoice c) =>
              TermsScreen(bankId: c.bankId, bankTitle: c.title)),
      _ToolEntry(
          'exam',
          LucideIcons.timer,
          l10n.toolExam,
          l10n.toolExamDesc,
          (SubjectChoice c) =>
              ExamSetupScreen(bankId: c.bankId, bankTitle: c.title)),
      _ToolEntry('smart_review', LucideIcons.brain, l10n.toolSmartReview,
          l10n.toolSmartReviewDesc, null),
    ];
    return AppPage(
      children: <Widget>[
        AppHeader(title: l10n.homeToolsTitle),
        Text(
          l10n.homeStudyToolsSubtitle,
          style: TextStyle(color: palette.sub, fontSize: 13, height: 1.5),
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints box) {
            final bool compact = box.maxWidth < 360;
            final double gap = compact ? 8 : 12;
            final List<Widget> cards = <Widget>[
              for (final _ToolEntry tool in tools)
                _ToolCard(
                  key: ValueKey<String>('study-tool-${tool.id}'),
                  icon: tool.icon,
                  title: tool.title,
                  subtitle: tool.subtitle,
                  compact: compact,
                  onTap: () => _openTool(context, ref, tool),
                ),
            ];
            final List<Widget> rows = <Widget>[];
            for (int i = 0; i < cards.length; i += 2) {
              final Widget first = cards[i];
              final Widget? second = i + 1 < cards.length ? cards[i + 1] : null;
              rows.add(
                Padding(
                  padding: EdgeInsets.only(bottom: gap),
                  child: IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Expanded(child: Reveal(order: i, child: first)),
                        SizedBox(width: gap),
                        Expanded(
                          child: second == null
                              ? const SizedBox.shrink()
                              : Reveal(order: i + 1, child: second),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }
            return Column(children: rows);
          },
        ),
      ],
    );
  }

  Future<void> _openTool(
    BuildContext context,
    WidgetRef ref,
    _ToolEntry tool,
  ) async {
    if (tool.title == AppLocalizations.of(context).toolSmartReview) {
      await _startSmartReview(context, ref);
      return;
    }
    final SubjectChoice? choice = await showSubjectPicker(
      context,
      featureTitle: tool.title,
    );
    if (choice == null || !context.mounted) return;
    await Navigator.of(context).push<void>(
      AppPageRoute<void>(builder: (_) => tool.builder!(choice)),
    );
    ref.invalidate(banksControllerProvider);
    ref.invalidate(statisticsProvider);
    ref.invalidate(statisticsForBankProvider);
    ref.invalidate(dailyReviewProvider);
  }

  Future<void> _startSmartReview(BuildContext context, WidgetRef ref) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final SubjectChoice? choice = await showSubjectPicker(
      context,
      featureTitle: l10n.toolSmartReview,
    );
    if (choice == null || !context.mounted) return;
    if (choice.bankId != null) {
      await Navigator.of(context).push<void>(
        AppPageRoute<void>(
          builder: (_) => QuizScreen(
            bankId: choice.bankId!,
            bankTitle: choice.title,
            mode: StudyMode.smartRetry,
            randomOrder: false,
          ),
        ),
      );
    } else {
      final DailyReview review = await ref.read(dailyReviewProvider.future);
      if (review.isEmpty) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(l10n.homeNoDueTitle)),
          );
        }
        return;
      }
      if (!context.mounted) return;
      await Navigator.of(context).push<void>(
        AppPageRoute<void>(
          builder: (_) => QuizScreen(
            bankId: 0,
            bankTitle: l10n.homeTodayReview,
            mode: StudyMode.smartRetry,
            randomOrder: false,
            presetQuestions: review.questions,
          ),
        ),
      );
    }
    ref.invalidate(dailyReviewProvider);
    ref.invalidate(banksControllerProvider);
    ref.invalidate(statisticsProvider);
    ref.invalidate(statisticsForBankProvider);
  }
}

class _ToolEntry {
  const _ToolEntry(
    this.id,
    this.icon,
    this.title,
    this.subtitle,
    this.builder,
  );

  final String id;
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget Function(SubjectChoice choice)? builder;
}

class _ToolCard extends StatelessWidget {
  const _ToolCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.compact = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return AppCard(
      onTap: onTap,
      padding: EdgeInsets.all(compact ? 12 : 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: palette.tint(palette.primary),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, color: palette.primary, size: 21),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            softWrap: true,
            style: TextStyle(
              color: palette.text,
              fontSize: 15,
              fontWeight: FontWeight.w600,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            softWrap: true,
            style: TextStyle(
              color: palette.sub,
              fontSize: 12,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}
