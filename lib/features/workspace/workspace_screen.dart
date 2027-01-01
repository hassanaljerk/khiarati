import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/navigation/home_navigation.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_page.dart';
import '../../core/widgets/app_section.dart';
import '../../core/widgets/app_tile.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/progress_ring.dart';
import '../../core/widgets/segmented_progress_bar.dart';
import '../../core/widgets/source_card.dart';
import '../../domain/entities/ai_question_type.dart';
import '../../domain/entities/bank_overview.dart';
import '../../domain/entities/flashcard.dart';
import '../../domain/entities/material.dart';
import '../../domain/entities/question.dart';
import '../../domain/entities/question_bank.dart';
import '../../domain/services/material_export_builder.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';
import '../import_questions/material_import_screen.dart';
import '../question_banks/bank_routing.dart';
import '../question_banks/bank_study_screen.dart';
import '../study_tools/flashcard_manager_screen.dart';
import '../study_tools/flashcards_screen.dart';
import '../subjects/source_pick_screen.dart';
import '../subjects/subject_source_actions.dart';
import '../subjects/subject_style.dart';
import '../subjects/subject_view_screen.dart';
import '../subjects/subject_widgets.dart';
import '../subjects/type_grid_screen.dart';

/// The material workspace from the approved design: a coloured header with a
/// progress ring, six section tabs, and every existing workspace feature
/// (sources, AI tools, banks, flashcard collections, export) kept wired to the
/// real repositories.
class WorkspaceScreen extends ConsumerStatefulWidget {
  const WorkspaceScreen({
    super.key,
    required this.materialId,
    this.initialTitle = '',
    this.initialTab = 0,
  });

  final int materialId;
  final String initialTitle;
  final int initialTab;

  @override
  ConsumerState<WorkspaceScreen> createState() => _WorkspaceScreenState();
}

class _WorkspaceScreenState extends ConsumerState<WorkspaceScreen> {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    _tab = widget.initialTab.clamp(0, 5).toInt();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    final AsyncValue<List<MaterialOverview>> materials =
        ref.watch(materialsProvider);
    final AsyncValue<List<BankOverview>> banks =
        ref.watch(materialBanksProvider(widget.materialId));
    final List<SubjectSource> subjectSources =
        ref.watch(sourcesProvider(widget.materialId)).value ??
            const <SubjectSource>[];

    if (materials.isLoading) {
      return Scaffold(
        backgroundColor: palette.ground,
        body: const SafeArea(child: AppSkeletonList()),
      );
    }
    if (materials.hasError) {
      return Scaffold(
        backgroundColor: palette.ground,
        body: SafeArea(
          child: EmptyState(
            icon: LucideIcons.circleAlert,
            title: l10n.commonError,
            body: l10n.errorUnexpected,
            action: AppButton(
              l10n.commonRetry,
              onPressed: () => ref.invalidate(materialsProvider),
            ),
          ),
        ),
      );
    }

    MaterialOverview? overview;
    for (final MaterialOverview item in materials.requireValue) {
      if (item.material.id == widget.materialId) overview = item;
    }
    if (overview == null) {
      return Scaffold(
        backgroundColor: palette.ground,
        body: SafeArea(
          child: EmptyState(
            icon: LucideIcons.circleAlert,
            title: l10n.aiGenerationMissingTitle,
            body: l10n.errorUnexpected,
            action: AppButton(
              l10n.commonBack,
              onPressed: () => Navigator.of(context).maybePop(),
            ),
          ),
        ),
      );
    }

    final StudyMaterial material = overview.material;
    final List<BankOverview> allBanks = banks.value ?? const <BankOverview>[];
    final List<BankOverview> questionBanks = allBanks
        .where((BankOverview b) => b.resourceKind != 'flashcards')
        .toList(growable: false);
    final List<BankOverview> flashcardBanks = allBanks
        .where((BankOverview b) => b.resourceKind == 'flashcards')
        .toList(growable: false);
    final Color accent = AppPalette.materialColor(
      material.id ?? widget.materialId,
    );
    final bool rtl = Directionality.of(context) == TextDirection.rtl;

    return AppPage(
      padding: const EdgeInsets.all(20),
      onRefresh: () async {
        ref.invalidate(materialsProvider);
        ref.invalidate(materialBanksProvider(widget.materialId));
        ref.invalidate(sourcesProvider(widget.materialId));
        ref.invalidate(statisticsProvider);
        try {
          await ref.read(materialBanksProvider(widget.materialId).future);
          await ref.read(sourcesProvider(widget.materialId).future);
        } catch (_) {
          // Rendered by the error branches of the sections.
        }
      },
      children: <Widget>[
        Row(
          children: <Widget>[
            const AppHomeButton(),
            if (Navigator.canPop(context))
              IconButton(
                tooltip: l10n.commonBack,
                onPressed: () => Navigator.of(context).maybePop(),
                icon: Icon(
                  rtl ? LucideIcons.arrowRight : LucideIcons.arrowLeft,
                  color: palette.text,
                ),
              ),
            const Spacer(),
            IconButton(
              key: const ValueKey<String>('workspace-export-file'),
              tooltip: l10n.workspaceExport,
              onPressed: () => _export(context, ref),
              icon: Icon(LucideIcons.share2, color: palette.text),
            ),
          ],
        ),
        const SizedBox(height: 8),
        AppButton(
          l10n.workspaceImportQuestions,
          key: const ValueKey<String>('workspace-import-questions'),
          onPressed: () => _openMaterialImport(context),
        ),
        const SizedBox(height: 12),
        AppCard(
          color: accent,
          padding: const EdgeInsets.all(24),
          borderRadius: 28,
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  material.title,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    height: 1.5,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              ProgressRing(
                value: overview.progress,
                color: Colors.white,
                size: 72,
                textColor: Colors.white,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: <Widget>[
              _tabPill(0, l10n.workspaceTabOverview, accent, palette),
              _tabPill(1, l10n.workspaceTabSources, accent, palette),
              _tabPill(2, l10n.workspaceTabTools, accent, palette),
              _tabPill(3, l10n.workspaceTabGroups, accent, palette),
              _tabPill(4, l10n.workspaceTabAssistant, accent, palette),
              _tabPill(5, l10n.workspaceTabProgress, accent, palette),
            ],
          ),
        ),
        const SizedBox(height: 16),
        ..._tabContent(
          context,
          ref,
          l10n,
          palette,
          material,
          overview,
          allBanks,
          questionBanks,
          flashcardBanks,
          subjectSources,
        ),
      ],
    );
  }

  Widget _tabPill(
    int index,
    String label,
    Color accent,
    AppPalette palette,
  ) {
    final bool active = _tab == index;
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: Semantics(
        button: true,
        selected: active,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => _tab = index),
          child: AnimatedContainer(
            duration:
                motionEnabled(context) ? MotionDurations.medium : Duration.zero,
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: active ? accent : palette.ground,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              label,
              style: TextStyle(
                color: active ? Colors.white : palette.sub,
                fontSize: 13,
                fontWeight: FontWeight.w600,
                height: 1.5,
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _tabContent(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    AppPalette palette,
    StudyMaterial material,
    MaterialOverview overview,
    List<BankOverview> allBanks,
    List<BankOverview> questionBanks,
    List<BankOverview> flashcardBanks,
    List<SubjectSource> subjectSources,
  ) {
    switch (_tab) {
      case 1:
        final int sourceMaterialId = material.id ?? 0;
        final AsyncValue<List<SubjectSource>> subjectSourcesAsync =
            ref.watch(sourcesProvider(sourceMaterialId));
        return <Widget>[
          AppSectionTitle(
            l10n.v2SourcesTitle,
            action: TextButton(
              onPressed: () async {
                await pickAndAddSource(context, ref, material);
                if (!context.mounted) return;
                ref.invalidate(sourcesProvider(sourceMaterialId));
                ref.invalidate(materialsProvider);
                ref.invalidate(materialBanksProvider(widget.materialId));
              },
              child: Text(l10n.v2AddSource),
            ),
          ),
          Text(
            l10n.workspaceContextLine(
              material.title,
              l10n.v2SourcesTitle,
            ),
            style: TextStyle(color: palette.sub, fontSize: 13, height: 1.5),
          ),
          const SizedBox(height: 12),
          ...subjectSourcesAsync.when(
            loading: () => <Widget>[const AppSkeleton(height: 72)],
            error: (Object error, StackTrace stack) => <Widget>[
              AppCard(
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        l10n.errorUnexpected,
                        style: TextStyle(color: palette.danger),
                      ),
                    ),
                    TextButton(
                      onPressed: () =>
                          ref.invalidate(sourcesProvider(sourceMaterialId)),
                      child: Text(l10n.commonRetry),
                    ),
                  ],
                ),
              ),
            ],
            data: (List<SubjectSource> list) {
              if (list.isEmpty) {
                return <Widget>[
                  AppCard(
                    child: Row(
                      children: <Widget>[
                        Icon(
                          LucideIcons.fileText,
                          color: palette.primary,
                          size: 22,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            l10n.workspaceNoSource,
                            style: TextStyle(
                              color: palette.sub,
                              fontSize: 13,
                              height: 1.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ];
              }
              return <Widget>[
                for (int i = 0; i < list.length; i++)
                  SourceCard(
                    source: list[i],
                    onTap: () => previewSource(context, list[i]),
                    onPreview: () => previewSource(context, list[i]),
                    onRename: () => renameSource(context, ref, list[i]),
                    onReplace: () => replaceSource(context, ref, list[i]),
                    onDelete: () => deleteSourceWithConfirmation(
                      context,
                      ref,
                      list[i],
                    ),
                  ),
              ];
            },
          ),
        ];
      case 2:
        return <Widget>[
          _ToolsGrid(
            palette: palette,
            onGenerate: (AiQuestionType? type, {bool flashcards = false}) =>
                _openGeneration(
              context,
              material,
              type: type,
              flashcards: flashcards,
            ),
          ),
        ];
      case 3:
        return <Widget>[
          AppSectionTitle(
            l10n.workspaceQuestionBanks,
            action: TextButton(
              onPressed: () => _openBankManager(context, ref),
              child: Text(l10n.workspaceOpenBanks),
            ),
          ),
          if (questionBanks.isEmpty)
            _EmptyHint(
              text: l10n.materialsNoBanksBody,
              actionLabel: l10n.banksCreate,
              onAction: () => _openBankManager(context, ref),
            )
          else
            for (int i = 0; i < questionBanks.length; i++)
              Reveal(
                order: i,
                child: SubjectBankTile(
                  bank: questionBanks[i],
                  onTap: () => _openBank(context, questionBanks[i]),
                ),
              ),
          AppSectionTitle(
            l10n.workspaceFlashcardCollections,
            action: TextButton(
              onPressed: () =>
                  _createFlashcardCollection(context, ref, material),
              child: Text(l10n.workspaceNewCollection),
            ),
          ),
          if (flashcardBanks.isEmpty)
            _EmptyHint(
              text: l10n.workspaceNoFlashcards,
              actionLabel: l10n.workspaceNewCollection,
              onAction: () =>
                  _createFlashcardCollection(context, ref, material),
            )
          else
            for (int i = 0; i < flashcardBanks.length; i++)
              Reveal(
                order: i,
                child: _FlashcardCollectionCard(
                  bank: flashcardBanks[i],
                  onStudy: () => _openFlashcards(context, flashcardBanks[i]),
                  onManage: () =>
                      _manageFlashcards(context, ref, flashcardBanks[i]),
                ),
              ),
        ];
      case 4:
        return <Widget>[
          Text(
            l10n.workspaceContextLine(
              material.title,
              _sourceSummary(l10n, subjectSources),
            ),
            style: TextStyle(
              color: palette.sub,
              fontSize: 13,
              height: 1.5,
            ),
          ),
          AppSectionTitle(l10n.workspaceAssistantWhat),
          AppActionRow(
            icon: LucideIcons.listChecks,
            title: l10n.workspaceAssistantGenerateQuestions,
            subtitle: l10n.workspaceToolSubtitle,
            onTap: () => _openGeneration(context, material),
          ),
          AppActionRow(
            icon: LucideIcons.layers,
            title: l10n.workspaceAssistantGenerateFlashcards,
            subtitle: l10n.workspaceToolSubtitle,
            onTap: () => _openGeneration(context, material, flashcards: true),
          ),
          AppActionRow(
            icon: LucideIcons.library,
            title: l10n.workspaceOpenBanks,
            subtitle: l10n.materialsBanksTitle,
            onTap: () => _openBankManager(context, ref),
          ),
          AppActionRow(
            icon: LucideIcons.brain,
            title: l10n.toolSmartReview,
            subtitle: l10n.workspaceReviewTools,
            onTap: () => _openSmartReview(context, questionBanks),
          ),
        ];
      case 5:
        return <Widget>[
          LearningProgressSummary(
            breakdown: overview.progressBreakdown,
            title: l10n.workspaceTabProgress,
          ),
          const SizedBox(height: 20),
          AppSectionTitle(l10n.workspaceQuestionBanks),
          if (questionBanks.isEmpty)
            _EmptyHint(
              text: l10n.materialsNoBanksBody,
              actionLabel: l10n.banksCreate,
              onAction: () => _openBankManager(context, ref),
            )
          else
            for (int i = 0; i < questionBanks.length; i++)
              Reveal(
                order: i,
                child: SubjectBankTile(
                  bank: questionBanks[i],
                  onTap: () => _openBank(context, questionBanks[i]),
                ),
              ),
          AppSectionTitle(l10n.workspaceReviewTools),
          _ReviewTools(
            onSmartReview: () => _openSmartReview(context, questionBanks),
            onManageBanks: () => _openBankManager(context, ref),
          ),
        ];
      case 0:
      default:
        return <Widget>[
          AppActionRow(
            icon: LucideIcons.sparkles,
            title: l10n.workspaceAssistantTitle,
            subtitle: l10n.workspaceAssistantBody,
            onTap: () => setState(() => _tab = 4),
          ),
          AppActionRow(
            icon: LucideIcons.listChecks,
            title: l10n.homeContinueStudy,
            subtitle: questionBanks.isEmpty
                ? l10n.materialsNoBanksBody
                : questionBanks.first.title,
            onTap: () => questionBanks.isEmpty
                ? _openBankManager(context, ref)
                : _openBank(context, questionBanks.first),
          ),
          AppActionRow(
            icon: LucideIcons.fileText,
            title: l10n.workspaceSourceTitle,
            subtitle: _sourceSummary(l10n, subjectSources),
            onTap: () => setState(() => _tab = 1),
          ),
          AppActionRow(
            icon: LucideIcons.chartColumn,
            title: l10n.workspaceReviewTools,
            subtitle: l10n.workspaceReviewBody,
            onTap: () => setState(() => _tab = 5),
          ),
        ];
    }
  }

  String _sourceSummary(
    AppLocalizations l10n,
    List<SubjectSource> sources,
  ) {
    if (sources.isEmpty) return l10n.workspaceNoSource;
    return sources.length == 1
        ? sources.first.title
        : l10n.workspaceSourceCount(sources.length);
  }

  Future<void> _openGeneration(
    BuildContext context,
    StudyMaterial material, {
    AiQuestionType? type,
    bool flashcards = false,
  }) async {
    final Widget next;
    if (flashcards) {
      next = SourcePickScreen(
        material: material,
        kind: SubjectKind.flashcards,
      );
    } else if (type != null) {
      next = SourcePickScreen(
        material: material,
        kind: SubjectKind.fromAiType(type),
      );
    } else {
      next = TypeGridScreen(material: material);
    }
    await Navigator.of(context).push<void>(
      AppPageRoute<void>(builder: (_) => next),
    );
    ref.invalidateLibraryCaches();
  }

  Future<void> _openMaterialImport(BuildContext context) async {
    await Navigator.of(context).push<void>(
      AppPageRoute<void>(
        builder: (_) => MaterialImportScreen(
          initialMaterialId: widget.materialId,
        ),
      ),
    );
    ref.invalidateLibraryCaches();
  }

  Future<void> _openBankManager(BuildContext context, WidgetRef ref) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String title =
        widget.initialTitle.isEmpty ? l10n.materialsTitle : widget.initialTitle;
    await Navigator.of(context).push<void>(
      AppPageRoute<void>(
        builder: (_) => SubjectViewScreen(
          materialId: widget.materialId,
          initialTitle: title,
        ),
      ),
    );
    ref.invalidateLibraryCaches();
  }

  Future<void> _createFlashcardCollection(
    BuildContext context,
    WidgetRef ref,
    StudyMaterial material,
  ) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextEditingController controller = TextEditingController();
    String? error;
    final String? title = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) => StatefulBuilder(
        builder: (BuildContext context, StateSetter setDialogState) {
          void submit() {
            final String value = controller.text.trim();
            if (value.isEmpty) {
              setDialogState(() => error = l10n.banksNameRequired);
              return;
            }
            Navigator.of(dialogContext).pop(value);
          }

          return AlertDialog(
            title: Text(l10n.workspaceNewCollection),
            content: TextField(
              controller: controller,
              decoration: InputDecoration(
                labelText: l10n.banksNameLabel,
                errorText: error,
              ),
              onSubmitted: (_) => submit(),
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: Text(l10n.commonCancel),
              ),
              FilledButton(onPressed: submit, child: Text(l10n.commonSave)),
            ],
          );
        },
      ),
    );
    if (title == null || !context.mounted) return;
    await ref.read(banksControllerProvider.notifier).createBank(
          title,
          materialId: material.id,
          resourceKind: 'flashcards',
        );
    ref.invalidate(materialBanksProvider(widget.materialId));
    ref.invalidate(materialsProvider);
  }

  Future<void> _openBank(BuildContext context, BankOverview bank) async {
    await Navigator.of(context).push<void>(
      AppPageRoute<void>(
        builder: (_) => bankDestinationFor(bank),
      ),
    );
    ref.invalidateLibraryCaches();
  }

  Future<void> _openFlashcards(BuildContext context, BankOverview bank) async {
    await Navigator.of(context).push<void>(
      AppPageRoute<void>(
        builder: (_) => FlashcardsScreen(
          bankId: bank.bankId,
          bankTitle: bank.title,
        ),
      ),
    );
    ref.invalidate(materialBanksProvider(widget.materialId));
  }

  Future<void> _manageFlashcards(
    BuildContext context,
    WidgetRef ref,
    BankOverview bank,
  ) async {
    await Navigator.of(context).push<void>(
      AppPageRoute<void>(
        builder: (_) => FlashcardManagerScreen(
          bankId: bank.bankId,
          bankTitle: bank.title,
        ),
      ),
    );
    ref.invalidate(materialBanksProvider(widget.materialId));
    ref.invalidate(materialsProvider);
  }

  Future<void> _openSmartReview(
    BuildContext context,
    List<BankOverview> banks,
  ) async {
    if (banks.isEmpty) {
      showAppSnack(context, AppLocalizations.of(context).materialsNoBanksBody);
      return;
    }
    final BankOverview first = banks.first;
    await Navigator.of(context).push<void>(
      AppPageRoute<void>(
        builder: (_) => BankStudyScreen(
          bankId: first.bankId,
          bankTitle: first.title,
        ),
      ),
    );
    ref.invalidate(materialsProvider);
    ref.invalidate(materialBanksProvider(widget.materialId));
  }

  Future<void> _export(BuildContext context, WidgetRef ref) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    try {
      final List<MaterialOverview> materials =
          ref.read(materialsProvider).value ?? const <MaterialOverview>[];
      MaterialOverview? overview;
      for (final MaterialOverview item in materials) {
        if (item.material.id == widget.materialId) overview = item;
      }
      final List<SubjectSource> sources = await ref
          .read(bankRepositoryProvider)
          .sourcesForMaterial(widget.materialId);
      final List<QuestionBank> allBanks = await ref
          .read(bankRepositoryProvider)
          .getAll(materialId: widget.materialId);
      final Map<int, List<Question>> questionsByBank = <int, List<Question>>{};
      final Map<int, List<FlashcardView>> flashcardsByBank =
          <int, List<FlashcardView>>{};
      for (final QuestionBank bank in allBanks) {
        final int? id = bank.id;
        if (id == null) continue;
        questionsByBank[id] =
            await ref.read(questionRepositoryProvider).getByBank(id);
        flashcardsByBank[id] =
            await ref.read(flashcardRepositoryProvider).allForBank(id);
      }
      final String json = buildMaterialExportJson(
        material: overview?.material ??
            StudyMaterial(
              id: widget.materialId,
              title: widget.initialTitle.isEmpty
                  ? l10n.materialsTitle
                  : widget.initialTitle,
            ),
        sources: sources,
        banks: allBanks,
        questionsByBank: questionsByBank,
        flashcardsByBank: flashcardsByBank,
      );
      final FileSaveLocation? location = await getSaveLocation(
        suggestedName: 'khiarati-material.json',
      );
      if (location == null || location.path.isEmpty) {
        if (!context.mounted) return;
        showAppSnack(context, l10n.workspaceExportCancelled);
        return;
      }
      bool saved = false;
      try {
        await File(location.path).writeAsString(json);
        saved = true;
      } catch (_) {
        saved = false;
      }
      if (!saved) {
        await Clipboard.setData(ClipboardData(text: json));
      }
      if (!context.mounted) return;
      showAppSnack(
        context,
        saved ? l10n.workspaceExportSaved : l10n.workspaceExportCopiedFallback,
      );
    } catch (_) {
      if (!context.mounted) return;
      showAppSnack(context, l10n.workspaceExportFailed);
    }
  }
}

class _ToolsGrid extends StatelessWidget {
  const _ToolsGrid({required this.palette, required this.onGenerate});

  final AppPalette palette;
  final void Function(AiQuestionType? type, {bool flashcards}) onGenerate;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final List<(String, IconData, VoidCallback)> tools =
        <(String, IconData, VoidCallback)>[
      (
        l10n.aiTypeMultipleChoice,
        LucideIcons.listChecks,
        () => onGenerate(AiQuestionType.multipleChoice)
      ),
      (
        l10n.aiTypeTrueFalse,
        LucideIcons.circleCheck,
        () => onGenerate(AiQuestionType.trueFalse)
      ),
      (
        l10n.aiTypeFlashcards,
        LucideIcons.layers,
        () => onGenerate(null, flashcards: true)
      ),
      (
        l10n.aiTypeFillBlank,
        LucideIcons.textCursorInput,
        () => onGenerate(AiQuestionType.fillBlank)
      ),
      (
        l10n.aiTypeQuestionAnswer,
        LucideIcons.messagesSquare,
        () => onGenerate(AiQuestionType.questionAnswer)
      ),
      (
        l10n.aiTypeTranslation,
        LucideIcons.languages,
        () => onGenerate(AiQuestionType.translationWriting)
      ),
      (
        l10n.aiTypeDefinitions,
        LucideIcons.bookMarked,
        () => onGenerate(AiQuestionType.definitions)
      ),
      (
        l10n.aiTypeUnderstanding,
        LucideIcons.brain,
        () => onGenerate(AiQuestionType.understandingAnalysis)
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
            for (int i = 0; i < tools.length; i++)
              SizedBox(
                width: width,
                child: AppTile(
                  icon: tools[i].$2,
                  title: tools[i].$1,
                  info: l10n.workspaceToolSubtitle,
                  color: AppPalette.materialColor(i),
                  onTap: tools[i].$3,
                ),
              ),
          ],
        );
      },
    );
  }
}

class _FlashcardCollectionCard extends StatelessWidget {
  const _FlashcardCollectionCard({
    required this.bank,
    required this.onStudy,
    required this.onManage,
  });

  final BankOverview bank;
  final VoidCallback onStudy;
  final VoidCallback onManage;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(LucideIcons.layers, color: palette.primary, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    bank.title,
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
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                Expanded(
                  child: AppButton(
                    l10n.toolFlashcards,
                    onPressed: onStudy,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: AppButton(
                    l10n.flashcardsManage,
                    onPressed: onManage,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ReviewTools extends StatelessWidget {
  const _ReviewTools({
    required this.onSmartReview,
    required this.onManageBanks,
  });

  final VoidCallback onSmartReview;
  final VoidCallback onManageBanks;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Column(
      children: <Widget>[
        AppActionRow(
          icon: LucideIcons.brain,
          title: l10n.toolSmartReview,
          subtitle: l10n.workspaceReviewBody,
          onTap: onSmartReview,
        ),
        AppActionRow(
          icon: LucideIcons.listChecks,
          title: l10n.workspaceOpenBanks,
          subtitle: l10n.materialsBanksTitle,
          onTap: onManageBanks,
        ),
      ],
    );
  }
}

class _EmptyHint extends StatelessWidget {
  const _EmptyHint({
    required this.text,
    required this.actionLabel,
    required this.onAction,
  });

  final String text;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  color: palette.sub,
                  fontSize: 13,
                  height: 1.5,
                ),
              ),
            ),
            const SizedBox(width: 8),
            TextButton(onPressed: onAction, child: Text(actionLabel)),
          ],
        ),
      ),
    );
  }
}
