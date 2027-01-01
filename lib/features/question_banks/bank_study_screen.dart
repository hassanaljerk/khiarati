import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_page.dart';
import '../../core/widgets/app_section.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/segmented_progress_bar.dart';
import '../../domain/entities/ai_generation_operation.dart';
import '../../domain/entities/ai_question_type.dart';
import '../../domain/entities/curriculum.dart';
import '../../domain/entities/question_bank.dart';
import '../../domain/entities/study_mode.dart';
import '../../domain/entities/study_plan.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';
import '../ai_generation/generation_progress_screen.dart';
import '../exam/exam_setup_screen.dart';
import '../import_questions/import_screen.dart';
import '../quiz/quiz_screen.dart';
import '../quiz/study_mode_text.dart';
import '../study_tools/answer_bank_screen.dart';
import '../study_tools/answer_practice_screen.dart';
import '../study_tools/bookmarks_screen.dart';
import '../study_tools/error_notebook_screen.dart';
import '../study_tools/notes_screen.dart';
import '../study_tools/terms_screen.dart';
import '../study_tools/true_false_screen.dart';
import 'browse_questions_screen.dart';
import 'lecture_screen.dart';
import 'study_groups_section.dart';

/// A subject's overview in the approved design: chapters > lectures, study
/// modes, groups and study tools.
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
    final AppPalette palette = AppPalette.of(context);
    final AsyncValue<StudyPlan> plan = ref.watch(studyPlanProvider(bankId));
    final AsyncValue<SubjectCurriculum> curriculum =
        ref.watch(curriculumProvider(bankId));
    final settings = ref.watch(settingsControllerProvider);
    final bool randomOrder = settings.randomOrder;
    final StudyMode defaultMode = settings.defaultStudyMode;
    final QuestionBank? bankRow = ref.watch(bankByIdProvider(bankId)).value;
    final AiGenerationOperation? latestOperation =
        ref.watch(latestBankGenerationOperationProvider(bankId)).value;
    final bool canResumeOperation = latestOperation != null &&
        (latestOperation.status == AiGenerationStatus.paused ||
            latestOperation.status == AiGenerationStatus.failed ||
            latestOperation.status == AiGenerationStatus.running);
    final bool answerBased = bankRow != null &&
        bankRow.resourceKind != 'flashcards' &&
        bankRow.questionType != AiQuestionType.multipleChoice &&
        bankRow.questionType != AiQuestionType.trueFalse;
    final bool supportsKq2Import = bankRow != null &&
        bankRow.resourceKind != 'flashcards' &&
        bankRow.questionType == AiQuestionType.multipleChoice;
    final String title =
        bankTitle.isNotEmpty ? bankTitle : (bankRow?.title ?? '');

    return plan.when(
      loading: () => Scaffold(
        backgroundColor: palette.ground,
        body: const SafeArea(child: AppSkeletonList()),
      ),
      error: (Object error, StackTrace stack) => AppPage(
        children: <Widget>[
          AppHeader(title: title),
          EmptyState(
            icon: LucideIcons.circleAlert,
            title: l10n.commonError,
            body: l10n.errorUnexpected,
            action: AppButton(
              l10n.commonRetry,
              onPressed: () => ref.invalidate(studyPlanProvider(bankId)),
            ),
          ),
        ],
      ),
      data: (StudyPlan data) {
        return AppPage(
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
          children: <Widget>[
            AppHeader(title: title),
            if (curriculum.value != null)
              Text(
                l10n.subjectChaptersLectures(
                  curriculum.value!.chapterCount,
                  curriculum.value!.lectureCount,
                ),
                style: TextStyle(color: palette.sub, fontSize: 13),
              ),
            const SizedBox(height: 12),
            _BankHeader(plan: data),
            if (latestOperation != null &&
                canResumeOperation &&
                (bankRow?.targetCount ?? 0) > data.total) ...<Widget>[
              const SizedBox(height: 12),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      l10n.aiGenerationResumeBank(
                        latestOperation.generatedCount,
                      ),
                      style: TextStyle(
                        color: palette.text,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.aiGenerationResumeBankBody,
                      style: TextStyle(color: palette.sub, fontSize: 13),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: AppButton(
                        l10n.aiGenerationContinue,
                        key: const ValueKey<String>('bank-resume-generation'),
                        color: palette.soft,
                        foregroundColor: palette.primary,
                        onPressed: () async {
                          await Navigator.of(context).push<void>(
                            AppPageRoute<void>(
                              builder: (_) => GenerationProgressScreen(
                                operationId: latestOperation.id,
                                autoStart: latestOperation.status ==
                                    AiGenerationStatus.running,
                              ),
                            ),
                          );
                          ref.invalidateLibraryCaches();
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ],
            AppSectionTitle(l10n.bankSectionStudy),
            SizedBox(
              width: double.infinity,
              child: AppButton(
                l10n.homeQuickStudy,
                onPressed: data.countFor(defaultMode) == 0
                    ? null
                    : () => _startQuiz(
                          context,
                          ref,
                          defaultMode,
                          randomOrder,
                          answerBased: answerBased,
                        ),
              ),
            ),
            if (answerBased) ...<Widget>[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: AppButton(
                  l10n.answerPracticeTitle,
                  onPressed: () => Navigator.of(context).push<void>(
                    AppPageRoute<void>(
                      builder: (_) => AnswerBankScreen(
                        bankId: bankId,
                        bankTitle: title,
                        initialType: bankRow.questionType,
                      ),
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: AppButton(
                l10n.browseEntry,
                color: palette.soft,
                foregroundColor: palette.primary,
                onPressed: () => _browse(context, ref),
              ),
            ),
            AppSectionTitle(l10n.modeTitle),
            if (data.total == 0)
              _HintCard(
                text: l10n.modeEmptyHint,
                action: answerBased
                    ? AppButton(
                        l10n.answerPracticeTitle,
                        onPressed: () => Navigator.of(context).push<void>(
                          AppPageRoute<void>(
                            builder: (_) => AnswerBankScreen(
                              bankId: bankId,
                              bankTitle: title,
                              initialType: bankRow.questionType,
                            ),
                          ),
                        ),
                      )
                    : supportsKq2Import
                        ? AppButton(
                            l10n.homeImportQuestions,
                            onPressed: () => _importIntoBank(context, ref),
                          )
                        : null,
              )
            else
              for (final StudyMode mode in StudyMode.values)
                _ModeCard(
                  mode: mode,
                  count: data.countFor(mode),
                  onTap: data.countFor(mode) == 0
                      ? null
                      : () => _startQuiz(
                            context,
                            ref,
                            mode,
                            randomOrder,
                            answerBased: answerBased,
                          ),
                ),
            AppSectionTitle(l10n.bankSectionStudyTools),
            _SubjectTools(bankId: bankId, bankTitle: title),
            AppSectionTitle(l10n.bankSectionContent),
            _CurriculumSection(
              bankId: bankId,
              bankTitle: title,
              curriculum: curriculum.value,
              loading: curriculum.isLoading,
              error: curriculum.hasError,
              onRetry: () => ref.invalidate(curriculumProvider(bankId)),
            ),
            const SizedBox(height: 8),
            StudyGroupsSection(bankId: bankId, bankTitle: title),
            AppSectionTitle(l10n.bankSectionManage),
            if (supportsKq2Import)
              AppActionRow(
                icon: LucideIcons.download,
                title: l10n.homeImportQuestions,
                subtitle: l10n.homeImportSubtitle,
                onTap: () => _importIntoBank(context, ref),
              ),
          ],
        );
      },
    );
  }

  Future<void> _startQuiz(
    BuildContext context,
    WidgetRef ref,
    StudyMode mode,
    bool randomOrder, {
    required bool answerBased,
    List<int>? restrictToQuestionIds,
    String? sessionTitle,
  }) async {
    await Navigator.of(context).push<void>(
      AppPageRoute<void>(
        builder: (_) => answerBased
            ? AnswerPracticeScreen(
                bankId: bankId,
                bankTitle: sessionTitle ?? bankTitle,
                mode: mode,
                randomOrder: randomOrder,
              )
            : QuizScreen(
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
    ref.invalidateLibraryCaches();
  }

  Future<void> _browse(BuildContext context, WidgetRef ref) async {
    await Navigator.of(context).push<void>(
      AppPageRoute<void>(
        builder: (_) => BrowseQuestionsScreen(
          bankId: bankId,
          bankTitle: bankTitle,
        ),
      ),
    );
    ref.invalidate(studyPlanProvider(bankId));
    ref.invalidate(curriculumProvider(bankId));
  }

  Future<void> _importIntoBank(BuildContext context, WidgetRef ref) async {
    await Navigator.of(context).push<void>(
      AppPageRoute<void>(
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
    final AppPalette palette = AppPalette.of(context);
    final List<(IconData, String, Widget)> tools = <(IconData, String, Widget)>[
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
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final double width =
            box.maxWidth < 320 ? box.maxWidth : (box.maxWidth - 12) / 2;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: <Widget>[
            for (final (IconData icon, String label, Widget screen) in tools)
              SizedBox(
                width: width,
                child: AppCard(
                  onTap: () async {
                    await Navigator.of(context).push<void>(
                      AppPageRoute<void>(builder: (_) => screen),
                    );
                    ref.invalidate(studyPlanProvider(bankId));
                    ref.invalidate(curriculumProvider(bankId));
                    ref.invalidate(banksControllerProvider);
                    ref.invalidate(statisticsProvider);
                    ref.invalidate(statisticsForBankProvider);
                    ref.invalidate(dailyReviewProvider);
                  },
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Icon(icon, color: palette.primary),
                      const SizedBox(height: 16),
                      Text(
                        label,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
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
              ),
          ],
        );
      },
    );
  }
}

class _BankHeader extends StatelessWidget {
  const _BankHeader({required this.plan});

  final StudyPlan plan;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    return AppCard(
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
            style: TextStyle(color: palette.sub, fontSize: 13),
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
    final AppPalette palette = AppPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppSectionTitle(
          l10n.chaptersTitle,
          action: TextButton(
            onPressed: () => _addChapter(context, ref),
            child: Text(l10n.chapterAdd),
          ),
        ),
        if (loading)
          const AppSkeleton(height: 80)
        else if (error)
          _HintCard(
            text: l10n.errorUnexpected,
            action: AppButton(
              l10n.commonRetry,
              onPressed: onRetry,
              color: palette.soft,
              foregroundColor: palette.primary,
            ),
          )
        else if (curriculum == null || curriculum!.chapters.isEmpty)
          _HintCard(
            text: l10n.chapterNoChapters,
            action: AppButton(
              l10n.chapterAdd,
              onPressed: () => _addChapter(context, ref),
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
    if (context.mounted) showAppSnack(context, l10n.chapterSaved);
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
    final AppPalette palette = AppPalette.of(context);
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
                  style: TextStyle(
                    color: palette.text,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    height: 1.5,
                  ),
                ),
              ),
              Text(
                _percent(chapter.progress),
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: palette.primary,
                ),
              ),
              PopupMenuButton<String>(
                icon: Icon(
                  LucideIcons.ellipsisVertical,
                  size: 20,
                  color: palette.sub,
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
                      showAppSnack(context, l10n.chapterSaved);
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
                style: TextStyle(color: palette.sub, fontSize: 13),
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
            child: TextButton(
              onPressed: chapterId == null
                  ? null
                  : () => _addLecture(context, ref, chapterId),
              child: Text(l10n.lectureAdd),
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
    if (context.mounted) showAppSnack(context, l10n.lectureSaved);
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
    if (context.mounted) showAppSnack(context, l10n.chapterDeleted);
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
    final AppPalette palette = AppPalette.of(context);
    final Lecture lecture = summary.lecture;
    final int? lectureId = lecture.id;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(16, 12, 4, 14),
        onTap: lectureId == null
            ? null
            : () => _openLecture(context, ref, lecture),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(LucideIcons.fileText, size: 18, color: palette.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    lecture.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.text,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      height: 1.5,
                    ),
                  ),
                ),
                Text(
                  _percent(summary.progress),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: palette.primary,
                  ),
                ),
                PopupMenuButton<String>(
                  icon: Icon(
                    LucideIcons.ellipsisVertical,
                    size: 18,
                    color: palette.sub,
                  ),
                  onSelected: (String value) async {
                    if (lectureId == null) return;
                    if (value == 'manage') {
                      await _openLecture(context, ref, lecture);
                    } else if (value == 'rename') {
                      final _TextDraft? draft = await _showChapterLectureDialog(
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
                        showAppSnack(context, l10n.lectureSaved);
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
              style: TextStyle(color: palette.sub, fontSize: 12),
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
    );
  }

  Future<void> _openLecture(
    BuildContext context,
    WidgetRef ref,
    Lecture lecture,
  ) async {
    if (lecture.id == null) return;
    await Navigator.of(context).push<void>(
      AppPageRoute<void>(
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
    if (context.mounted) showAppSnack(context, l10n.lectureDeleted);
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
    final AppPalette palette = AppPalette.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            text,
            style: TextStyle(color: palette.sub, fontSize: 13, height: 1.5),
          ),
          if (action != null) ...<Widget>[
            const SizedBox(height: 10),
            SizedBox(width: double.infinity, child: action),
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
    final AppPalette palette = AppPalette.of(context);
    final bool enabled = onTap != null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        onTap: onTap,
        child: Row(
          children: <Widget>[
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: enabled ? palette.tint(palette.primary) : palette.soft,
                shape: BoxShape.circle,
              ),
              child: Icon(
                studyModeIcon(mode),
                size: 20,
                color: enabled ? palette.primary : palette.sub,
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
                      color: enabled ? palette.text : palette.sub,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      height: 1.5,
                    ),
                  ),
                  Text(
                    studyModeDescription(l10n, mode),
                    style: TextStyle(color: palette.sub, fontSize: 13),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '$count',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: enabled ? palette.primary : palette.sub,
              ),
            ),
            Icon(
              Directionality.of(context) == TextDirection.rtl
                  ? LucideIcons.chevronLeft
                  : LucideIcons.chevronRight,
              size: 18,
              color: palette.sub,
            ),
          ],
        ),
      ),
    );
  }
}
