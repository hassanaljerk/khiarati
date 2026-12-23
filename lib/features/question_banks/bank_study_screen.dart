import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/segmented_progress_bar.dart';
import '../../core/widgets/section_header.dart';
import '../../domain/entities/curriculum.dart';
import '../../domain/entities/ai_question_type.dart';
import '../../domain/entities/question_bank.dart';
import '../../domain/entities/study_mode.dart';
import '../../domain/entities/study_plan.dart';
import '../../l10n/app_localizations.dart';
import '../import_questions/import_screen.dart';
import '../quiz/quiz_screen.dart';
import '../quiz/study_mode_text.dart';
import '../study_tools/bookmarks_screen.dart';
import '../study_tools/error_notebook_screen.dart';
import '../study_tools/flashcards_screen.dart';
import '../study_tools/notes_screen.dart';
import '../study_tools/true_false_screen.dart';
import '../study_tools/terms_screen.dart';
import '../exam/exam_setup_screen.dart';
import '../lecture_generation/upload_screen.dart';
import '../study_tools/answer_bank_screen.dart';
import 'browse_questions_screen.dart';
import 'lecture_screen.dart';
import 'study_groups_section.dart';
import '../../ui/motion/motion.dart';

/// A subject's overview: chapters > lectures, study modes, groups and tools.
class BankStudyScreen extends ConsumerWidget {
  const BankStudyScreen({
    super.key,
    required this.bankId,
    required this.bankTitle,
  });

  final int bankId;
  final String bankTitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AsyncValue<StudyPlan> plan = ref.watch(studyPlanProvider(bankId));
    final AsyncValue<SubjectCurriculum> curriculum =
        ref.watch(curriculumProvider(bankId));
    final bool randomOrder = ref.watch(settingsControllerProvider).randomOrder;
    final QuestionBank? bankRow = ref.watch(bankByIdProvider(bankId)).value;
    final bool answerBased = bankRow != null &&
        bankRow.resourceKind != 'flashcards' &&
        bankRow.questionType != AiQuestionType.multipleChoice &&
        bankRow.questionType != AiQuestionType.trueFalse;
    final String title =
        bankTitle.isNotEmpty ? bankTitle : (bankRow?.title ?? '');

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            if (curriculum.value != null)
              Text(
                l10n.subjectChaptersLectures(
                  curriculum.value!.chapterCount,
                  curriculum.value!.lectureCount,
                ),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
          ],
        ),
        actions: <Widget>[
          IconButton(
            tooltip: l10n.homeImportQuestions,
            onPressed: () => _importIntoBank(context, ref),
            icon: const Icon(LucideIcons.download),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: plan.when(
        loading: () => const AppSkeletonList(),
        error: (Object error, StackTrace stack) => EmptyState(
          icon: LucideIcons.circleAlert,
          title: l10n.commonError,
          body: l10n.errorUnexpected,
          action: FilledButton(
            onPressed: () => ref.invalidate(studyPlanProvider(bankId)),
            child: Text(l10n.commonRetry),
          ),
        ),
        data: (StudyPlan data) {
          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(studyPlanProvider(bankId));
              ref.invalidate(curriculumProvider(bankId));
              ref.invalidate(bankByIdProvider(bankId));
              try {
                await ref.read(studyPlanProvider(bankId).future);
              } catch (_) {
                // The error branch renders the failure.
              }
            },
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppTheme.pagePadding,
                12,
                AppTheme.pagePadding,
                40,
              ),
              children: <Widget>[
                _BankHeader(plan: data),
                if (answerBased) ...<Widget>[
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => AnswerBankScreen(
                            bankId: bankId,
                            bankTitle: title,
                            initialType: bankRow.questionType,
                          ),
                        ),
                      ),
                      icon: const Icon(LucideIcons.fileQuestion, size: 18),
                      label: Text(l10n.answerPracticeTitle),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => _browse(context, ref),
                    icon: const Icon(LucideIcons.bookOpen, size: 18),
                    label: Text(l10n.browseEntry),
                  ),
                ),
                const SizedBox(height: 14),
                _SubjectTools(bankId: bankId, bankTitle: title),
                const SizedBox(height: AppTheme.sectionGap),
                _CurriculumSection(
                  bankId: bankId,
                  bankTitle: title,
                  curriculum: curriculum.value,
                  loading: curriculum.isLoading,
                  error: curriculum.hasError,
                  onRetry: () => ref.invalidate(curriculumProvider(bankId)),
                ),
                const SizedBox(height: 4),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () => _addLectureFromPdf(context, ref, title),
                    icon: const Icon(LucideIcons.fileUp, size: 18),
                    label: Text(l10n.lectureAddFromPdf),
                  ),
                ),
                const SizedBox(height: AppTheme.sectionGap),
                SectionHeader(title: l10n.modeTitle),
                const SizedBox(height: 12),
                if (data.total == 0)
                  _HintCard(
                    text: l10n.modeEmptyHint,
                    action: FilledButton.icon(
                      onPressed: () => _importIntoBank(context, ref),
                      icon: const Icon(LucideIcons.download, size: 18),
                      label: Text(l10n.homeImportQuestions),
                    ),
                  )
                else
                  for (final StudyMode mode in StudyMode.values)
                    _ModeCard(
                      mode: mode,
                      count: data.countFor(mode),
                      onTap: data.countFor(mode) == 0
                          ? null
                          : () => _startQuiz(context, ref, mode, randomOrder),
                    ),
                const SizedBox(height: AppTheme.sectionGap),
                StudyGroupsSection(bankId: bankId, bankTitle: title),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _startQuiz(
    BuildContext context,
    WidgetRef ref,
    StudyMode mode,
    bool randomOrder, {
    List<int>? restrictToQuestionIds,
    String? sessionTitle,
  }) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => QuizScreen(
          bankId: bankId,
          bankTitle: sessionTitle ?? bankTitle,
          mode: mode,
          randomOrder: randomOrder,
          restrictToQuestionIds: restrictToQuestionIds,
        ),
      ),
    );
    _refreshAll(ref);
  }

  void _refreshAll(WidgetRef ref) {
    ref.invalidate(studyPlanProvider(bankId));
    ref.invalidate(curriculumProvider(bankId));
    ref.invalidate(groupSummariesProvider(bankId));
    ref.invalidate(banksControllerProvider);
    ref.invalidate(statisticsProvider);
    ref.invalidate(statisticsForBankProvider);
    ref.invalidate(dailyReviewProvider);
  }

  Future<void> _browse(BuildContext context, WidgetRef ref) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BrowseQuestionsScreen(
          bankId: bankId,
          bankTitle: bankTitle,
        ),
      ),
    );
    ref.invalidate(studyPlanProvider(bankId));
    ref.invalidate(curriculumProvider(bankId));
  }

  Future<void> _addLectureFromPdf(
    BuildContext context,
    WidgetRef ref,
    String title,
  ) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => UploadScreen(bankId: bankId, bankTitle: title),
      ),
    );
    _refreshAll(ref);
  }

  Future<void> _importIntoBank(BuildContext context, WidgetRef ref) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            ImportScreen(existingBankId: bankId, existingBankTitle: bankTitle),
      ),
    );
    _refreshAll(ref);
  }
}

class _SubjectTools extends ConsumerWidget {
  const _SubjectTools({required this.bankId, required this.bankTitle});

  final int bankId;
  final String bankTitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final List<(IconData, String, Widget)> tools = <(IconData, String, Widget)>[
      (
        LucideIcons.layers,
        l10n.toolFlashcards,
        FlashcardsScreen(bankId: bankId, bankTitle: bankTitle),
      ),
      (
        LucideIcons.notebookPen,
        l10n.toolErrors,
        ErrorNotebookScreen(bankId: bankId, bankTitle: bankTitle),
      ),
      (
        LucideIcons.stickyNote,
        l10n.toolNotes,
        NotesScreen(bankId: bankId, bankTitle: bankTitle),
      ),
      (
        LucideIcons.circleCheck,
        l10n.toolTrueFalse,
        TrueFalseScreen(bankId: bankId, bankTitle: bankTitle),
      ),
      (
        LucideIcons.languages,
        l10n.toolTerms,
        TermsScreen(bankId: bankId, bankTitle: bankTitle),
      ),
      (
        LucideIcons.timer,
        l10n.toolExam,
        ExamSetupScreen(bankId: bankId, bankTitle: bankTitle),
      ),
      (
        LucideIcons.bookmark,
        l10n.toolBookmarks,
        BookmarksScreen(bankId: bankId, bankTitle: bankTitle),
      ),
    ];
    final double extent = 90 *
        MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.8).toDouble();
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: tools.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
        mainAxisExtent: extent,
      ),
      itemBuilder: (BuildContext context, int index) {
        final (IconData icon, String label, Widget screen) = tools[index];
        return _ToolTile(
          icon: icon,
          label: label,
          onTap: () async {
            await Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => screen),
            );
            ref.invalidate(studyPlanProvider(bankId));
            ref.invalidate(curriculumProvider(bankId));
            ref.invalidate(banksControllerProvider);
            ref.invalidate(statisticsProvider);
            ref.invalidate(statisticsForBankProvider);
            ref.invalidate(dailyReviewProvider);
          },
        );
      },
    );
  }
}

class _ToolTile extends StatelessWidget {
  const _ToolTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.all(2),
      child: DecoratedBox(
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
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Icon(icon, size: 22, color: scheme.onSurface),
                  const SizedBox(height: 6),
                  Text(
                    label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurface,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BankHeader extends StatelessWidget {
  const _BankHeader({required this.plan});

  final StudyPlan plan;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          LearningProgressSummary(
            breakdown: plan.progressBreakdown,
            title: l10n.homeOverallProgress,
            height: 8,
          ),
          const SizedBox(height: 10),
          Text(
            '${l10n.banksStatsLine(plan.mastered, plan.total)} · ${l10n.banksQuestionCount(plan.total)}',
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _CurriculumSection extends ConsumerWidget {
  const _CurriculumSection({
    required this.bankId,
    required this.bankTitle,
    required this.curriculum,
    required this.loading,
    required this.error,
    required this.onRetry,
  });

  final int bankId;
  final String bankTitle;
  final SubjectCurriculum? curriculum;
  final bool loading;
  final bool error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SectionHeader(
          title: l10n.chaptersTitle,
          action: TextButton.icon(
            onPressed: () => _addChapter(context, ref),
            icon: const Icon(LucideIcons.plus, size: 18),
            label: Text(l10n.chapterAdd),
          ),
        ),
        const SizedBox(height: 8),
        if (loading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (error)
          _HintCard(
            text: l10n.errorUnexpected,
            action: OutlinedButton(
              onPressed: onRetry,
              child: Text(l10n.commonRetry),
            ),
          )
        else if (curriculum == null || curriculum!.chapters.isEmpty)
          _HintCard(
            text: l10n.chapterNoChapters,
            action: FilledButton.icon(
              onPressed: () => _addChapter(context, ref),
              icon: const Icon(LucideIcons.plus, size: 18),
              label: Text(l10n.chapterAdd),
            ),
          )
        else
          for (final ChapterSummary chapter in curriculum!.chapters)
            _ChapterBlock(
              bankId: bankId,
              bankTitle: bankTitle,
              chapter: chapter,
            ),
      ],
    );
  }

  Future<void> _addChapter(BuildContext context, WidgetRef ref) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final _TextDraft? draft = await _showChapterLectureDialog(
      context,
      title: l10n.chapterNewTitle,
      fieldLabel: l10n.chapterTitleLabel,
      requiredMessage: l10n.chapterTitleRequired,
      initial: '',
    );
    if (draft == null) return;
    await ref
        .read(curriculumRepositoryProvider)
        .createChapter(bankId, draft.title, description: draft.description);
    ref.invalidate(curriculumProvider(bankId));
    ref.invalidate(banksControllerProvider);
    if (context.mounted) _showSavedSnack(context, l10n.chapterSaved);
  }
}

class _ChapterBlock extends ConsumerWidget {
  const _ChapterBlock({
    required this.bankId,
    required this.bankTitle,
    required this.chapter,
  });

  final int bankId;
  final String bankTitle;
  final ChapterSummary chapter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final int? chapterId = chapter.chapter.id;
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  chapter.chapter.title,
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              Text(
                _percent(chapter.progress),
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: scheme.primary,
                ),
              ),
              PopupMenuButton<String>(
                icon: Icon(
                  LucideIcons.ellipsisVertical,
                  size: 20,
                  color: scheme.onSurfaceVariant,
                ),
                onSelected: (String value) async {
                  if (chapterId == null) return;
                  if (value == 'rename') {
                    final _TextDraft? draft = await _showChapterLectureDialog(
                      context,
                      title: l10n.chapterEditTitle,
                      fieldLabel: l10n.chapterTitleLabel,
                      requiredMessage: l10n.chapterTitleRequired,
                      initial: chapter.chapter.title,
                    );
                    if (draft == null) return;
                    await ref.read(curriculumRepositoryProvider).updateChapter(
                          chapterId,
                          title: draft.title,
                          description: draft.description,
                        );
                    ref.invalidate(curriculumProvider(bankId));
                    if (context.mounted) {
                      _showSavedSnack(context, l10n.chapterSaved);
                    }
                  } else if (value == 'delete') {
                    await _deleteChapter(context, ref, chapterId);
                  }
                },
                itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
                  PopupMenuItem<String>(
                    value: 'rename',
                    child: Text(l10n.chapterEdit),
                  ),
                  PopupMenuItem<String>(
                    value: 'delete',
                    child: Text(l10n.chapterDelete),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 6),
          SegmentedProgressBar(
            breakdown: chapter.progressBreakdown,
            height: 5,
          ),
          const SizedBox(height: 10),
          if (chapter.lectures.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                l10n.lectureNoLectures,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ),
          for (final LectureSummary lecture in chapter.lectures)
            _LectureCard(
              bankId: bankId,
              bankTitle: bankTitle,
              summary: lecture,
            ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: chapterId == null
                  ? null
                  : () => _addLecture(context, ref, chapterId),
              icon: const Icon(LucideIcons.plus, size: 18),
              label: Text(l10n.lectureAdd),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _addLecture(
    BuildContext context,
    WidgetRef ref,
    int chapterId,
  ) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final _TextDraft? draft = await _showChapterLectureDialog(
      context,
      title: l10n.lectureNewTitle,
      fieldLabel: l10n.lectureTitleLabel,
      requiredMessage: l10n.lectureTitleRequired,
      initial: '',
    );
    if (draft == null) return;
    await ref
        .read(curriculumRepositoryProvider)
        .createLecture(chapterId, draft.title, description: draft.description);
    ref.invalidate(curriculumProvider(bankId));
    ref.invalidate(banksControllerProvider);
    if (context.mounted) _showSavedSnack(context, l10n.lectureSaved);
  }

  Future<void> _deleteChapter(
    BuildContext context,
    WidgetRef ref,
    int chapterId,
  ) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool ok = await showConfirmDialog(
      context,
      title: l10n.chapterDeleteTitle,
      message: l10n.chapterDeleteBody(chapter.chapter.title),
      confirmLabel: l10n.commonDelete,
    );
    if (!ok) return;
    await ref.read(curriculumRepositoryProvider).deleteChapter(chapterId);
    ref.invalidate(curriculumProvider(bankId));
    ref.invalidate(studyPlanProvider(bankId));
    ref.invalidate(banksControllerProvider);
    ref.invalidate(statisticsProvider);
    ref.invalidate(statisticsForBankProvider);
    if (context.mounted) _showSavedSnack(context, l10n.chapterDeleted);
  }
}

class _LectureCard extends ConsumerWidget {
  const _LectureCard({
    required this.bankId,
    required this.bankTitle,
    required this.summary,
  });

  final int bankId;
  final String bankTitle;
  final LectureSummary summary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Lecture lecture = summary.lecture;
    final int? lectureId = lecture.id;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: lectureId == null
              ? null
              : () => _openLecture(context, ref, lecture),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 8, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        lecture.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      _percent(summary.progress),
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: scheme.primary,
                      ),
                    ),
                    PopupMenuButton<String>(
                      icon: Icon(
                        LucideIcons.ellipsisVertical,
                        size: 18,
                        color: scheme.onSurfaceVariant,
                      ),
                      onSelected: (String value) async {
                        if (lectureId == null) return;
                        if (value == 'manage') {
                          await _openLecture(context, ref, lecture);
                        } else if (value == 'rename') {
                          final _TextDraft? draft =
                              await _showChapterLectureDialog(
                            context,
                            title: l10n.lectureEditTitle,
                            fieldLabel: l10n.lectureTitleLabel,
                            requiredMessage: l10n.lectureTitleRequired,
                            initial: lecture.title,
                          );
                          if (draft == null) return;
                          await ref
                              .read(curriculumRepositoryProvider)
                              .updateLecture(
                                lectureId,
                                title: draft.title,
                                description: draft.description,
                              );
                          ref.invalidate(curriculumProvider(bankId));
                          if (context.mounted) {
                            _showSavedSnack(context, l10n.lectureSaved);
                          }
                        } else if (value == 'delete') {
                          await _deleteLecture(context, ref, lectureId);
                        }
                      },
                      itemBuilder: (BuildContext context) =>
                          <PopupMenuEntry<String>>[
                        PopupMenuItem<String>(
                          value: 'manage',
                          child: Text(l10n.lectureManageQuestions),
                        ),
                        PopupMenuItem<String>(
                          value: 'rename',
                          child: Text(l10n.lectureEdit),
                        ),
                        PopupMenuItem<String>(
                          value: 'delete',
                          child: Text(l10n.lectureDelete),
                        ),
                      ],
                    ),
                  ],
                ),
                Text(
                  l10n.lectureMeta(summary.questionCount, summary.termCount),
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: scheme.onSurfaceVariant),
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 12),
                  child: SegmentedProgressBar(
                    breakdown: summary.progressBreakdown,
                    height: 5,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openLecture(
    BuildContext context,
    WidgetRef ref,
    Lecture lecture,
  ) async {
    if (lecture.id == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LectureScreen(
          bankId: bankId,
          bankTitle: bankTitle,
          lecture: lecture,
        ),
      ),
    );
    ref.invalidate(curriculumProvider(bankId));
    ref.invalidate(studyPlanProvider(bankId));
    ref.invalidate(banksControllerProvider);
    ref.invalidate(statisticsProvider);
    ref.invalidate(statisticsForBankProvider);
  }

  Future<void> _deleteLecture(
    BuildContext context,
    WidgetRef ref,
    int lectureId,
  ) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool ok = await showConfirmDialog(
      context,
      title: l10n.lectureDeleteTitle,
      message: l10n.lectureDeleteBody(summary.lecture.title),
      confirmLabel: l10n.commonDelete,
    );
    if (!ok) return;
    await ref.read(curriculumRepositoryProvider).deleteLecture(lectureId);
    ref.invalidate(curriculumProvider(bankId));
    ref.invalidate(studyPlanProvider(bankId));
    ref.invalidate(banksControllerProvider);
    ref.invalidate(statisticsProvider);
    ref.invalidate(statisticsForBankProvider);
    if (context.mounted) _showSavedSnack(context, l10n.lectureDeleted);
  }
}

class _TextDraft {
  const _TextDraft(this.title, this.description);

  final String title;
  final String description;
}

/// Shared title dialog for chapters and lectures.
Future<_TextDraft?> _showChapterLectureDialog(
  BuildContext context, {
  required String title,
  required String fieldLabel,
  required String requiredMessage,
  required String initial,
}) {
  final TextEditingController titleController = TextEditingController(
    text: initial,
  );
  final TextEditingController descriptionController = TextEditingController();
  return showDialog<_TextDraft>(
    context: context,
    builder: (BuildContext dialogContext) {
      String? error;
      return StatefulBuilder(
        builder: (BuildContext context, StateSetter setDialogState) {
          void submit() {
            final String value = titleController.text.trim();
            if (value.isEmpty) {
              setDialogState(() => error = requiredMessage);
              return;
            }
            Navigator.of(dialogContext)
                .pop(_TextDraft(value, descriptionController.text.trim()));
          }

          return AlertDialog(
            title: Text(title),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                TextField(
                  controller: titleController,
                  autofocus: true,
                  decoration: InputDecoration(
                    labelText: fieldLabel,
                    errorText: error,
                  ),
                  onSubmitted: (_) => submit(),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: descriptionController,
                  decoration: InputDecoration(
                    labelText:
                        AppLocalizations.of(context).banksDescriptionLabel,
                  ),
                ),
              ],
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: Text(AppLocalizations.of(context).commonCancel),
              ),
              FilledButton(
                onPressed: submit,
                child: Text(AppLocalizations.of(context).commonSave),
              ),
            ],
          );
        },
      );
    },
  );
}

void _showSavedSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

String _percent(double fraction) {
  final int value = (fraction.clamp(0, 1) * 100).round();
  return '$value%';
}

class _HintCard extends StatelessWidget {
  const _HintCard({required this.text, this.action});

  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            text,
            style: Theme.of(context)
                .textTheme
                .bodyMedium
                ?.copyWith(color: scheme.onSurfaceVariant),
          ),
          if (action != null) ...<Widget>[
            const SizedBox(height: 10),
            action!,
          ],
        ],
      ),
    );
  }
}

class _ModeCard extends StatelessWidget {
  const _ModeCard({
    required this.mode,
    required this.count,
    required this.onTap,
  });

  final StudyMode mode;
  final int count;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool enabled = onTap != null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
            child: Row(
              children: <Widget>[
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: enabled
                        ? scheme.primary.withValues(alpha: 0.12)
                        : scheme.onSurface.withValues(alpha: 0.06),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    studyModeIcon(mode),
                    size: 20,
                    color: enabled ? scheme.primary : scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        studyModeTitle(l10n, mode),
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: enabled
                              ? scheme.onSurface
                              : scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        studyModeDescription(l10n, mode),
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '$count',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: enabled ? scheme.primary : scheme.onSurfaceVariant,
                  ),
                ),
                Icon(
                  Directionality.of(context) == TextDirection.rtl
                      ? LucideIcons.chevronLeft
                      : LucideIcons.chevronRight,
                  size: 18,
                  color: scheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
