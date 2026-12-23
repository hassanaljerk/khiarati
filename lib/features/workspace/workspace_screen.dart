import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:path/path.dart' as p;

import '../../app/providers.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_page.dart';
import '../../core/widgets/app_section.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/progress_ring.dart';
import '../../core/widgets/segmented_progress_bar.dart';
import '../../domain/entities/ai_question_type.dart';
import '../../domain/entities/bank_overview.dart';
import '../../domain/entities/flashcard.dart';
import '../../domain/entities/material.dart';
import '../../domain/entities/question.dart';
import '../../domain/entities/question_bank.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';
import '../ai_generation/ai_generation_screen.dart';
import '../materials/material_banks_screen.dart';
import '../question_banks/bank_study_screen.dart';
import '../study_tools/answer_bank_screen.dart';
import '../study_tools/flashcard_manager_screen.dart';
import '../study_tools/flashcards_screen.dart';

/// The material workspace from the approved design: a coloured header with a
/// progress ring, six section tabs, and every existing workspace feature
/// (sources, AI tools, banks, flashcard collections, export) kept wired to the
/// real repositories.
class WorkspaceScreen extends ConsumerStatefulWidget {
  const WorkspaceScreen({
    super.key,
    required this.materialId,
    this.initialTitle = '',
  });

  final int materialId;
  final String initialTitle;

  @override
  ConsumerState<WorkspaceScreen> createState() => _WorkspaceScreenState();
}

class _WorkspaceScreenState extends ConsumerState<WorkspaceScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    final AsyncValue<List<MaterialOverview>> materials =
        ref.watch(materialsProvider);
    final AsyncValue<List<BankOverview>> banks =
        ref.watch(materialBanksProvider(widget.materialId));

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
        try {
          await ref.read(materialBanksProvider(widget.materialId).future);
        } catch (_) {
          // Rendered by the error branch.
        }
      },
      children: <Widget>[
        Row(
          children: <Widget>[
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
              tooltip: l10n.workspaceExport,
              onPressed: () => _export(context, ref),
              icon: Icon(LucideIcons.share2, color: palette.text),
            ),
          ],
        ),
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
  ) {
    switch (_tab) {
      case 1:
        final List<SubjectSource> subjectSources =
            ref.watch(sourcesProvider(material.id ?? 0)).value ??
                const <SubjectSource>[];
        return <Widget>[
          _SourceCard(
            material: material,
            palette: palette,
            sources: subjectSources,
            onPickText: () => _setTextSource(context, ref, material),
            onPickPdf: () => _pickPdfSource(context, ref, material),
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
                child: AppActionRow(
                  icon: LucideIcons.folder,
                  title: questionBanks[i].title,
                  subtitle:
                      '${_typeLabel(l10n, questionBanks[i].questionType)} · '
                      '${l10n.banksQuestionCount(questionBanks[i].totalQuestions)}',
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
              _sourceLabel(l10n, material),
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
                child: _BankCard(
                  bank: questionBanks[i],
                  typeLabel: _typeLabel(l10n, questionBanks[i].questionType),
                  onOpen: () => _openBank(context, questionBanks[i]),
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
            subtitle: _sourceSummary(l10n, material),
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

  String _typeLabel(AppLocalizations l10n, AiQuestionType type) {
    switch (type) {
      case AiQuestionType.multipleChoice:
        return l10n.aiTypeMultipleChoice;
      case AiQuestionType.trueFalse:
        return l10n.aiTypeTrueFalse;
      case AiQuestionType.fillBlank:
        return l10n.aiTypeFillBlank;
      case AiQuestionType.questionAnswer:
        return l10n.aiTypeQuestionAnswer;
      case AiQuestionType.translationWriting:
        return l10n.aiTypeTranslation;
      case AiQuestionType.definitions:
        return l10n.aiTypeDefinitions;
      case AiQuestionType.understandingAnalysis:
        return l10n.aiTypeUnderstanding;
    }
  }

  String _sourceLabel(AppLocalizations l10n, StudyMaterial material) {
    if (material.sourceKind == 'text' &&
        material.sourceText.trim().isNotEmpty) {
      return l10n.workspaceSourceTextType;
    }
    if (material.sourceKind == 'pdf' && material.sourceFilePath.isNotEmpty) {
      return material.sourceFileName.isEmpty
          ? l10n.workspaceSourcePdfType
          : material.sourceFileName;
    }
    return l10n.workspaceSourceTextType;
  }

  String _sourceSummary(AppLocalizations l10n, StudyMaterial material) {
    if (material.sourceKind == 'text' &&
        material.sourceText.trim().isNotEmpty) {
      return l10n.workspaceSourceTextType;
    }
    if (material.sourceKind == 'pdf' && material.sourceFilePath.isNotEmpty) {
      return material.sourceFileName.isEmpty
          ? l10n.workspaceSourcePdfType
          : material.sourceFileName;
    }
    return l10n.workspaceNoSource;
  }

  Future<void> _openGeneration(
    BuildContext context,
    StudyMaterial material, {
    AiQuestionType? type,
    bool flashcards = false,
  }) async {
    await Navigator.of(context).push<void>(
      AppPageRoute<void>(
        builder: (_) => AiGenerationScreen(
          initialMaterialId: material.id,
          initialType: type,
          initialFlashcards: flashcards,
          initialSourceText:
              material.sourceKind == 'text' ? material.sourceText : '',
          initialLectureTitle: material.title,
          initialPdfPath:
              material.sourceKind == 'pdf' ? material.sourceFilePath : '',
        ),
      ),
    );
    ref.invalidate(materialsProvider);
    ref.invalidate(materialBanksProvider(widget.materialId));
  }

  Future<void> _setTextSource(
    BuildContext context,
    WidgetRef ref,
    StudyMaterial material,
  ) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextEditingController controller =
        TextEditingController(text: material.sourceText);
    final String? text = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: Text(l10n.workspaceSourceText),
        content: SizedBox(
          width: 480,
          child: TextField(
            controller: controller,
            minLines: 8,
            maxLines: 14,
            decoration: InputDecoration(hintText: l10n.aiPasteContent),
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(controller.text.trim()),
            child: Text(l10n.commonSave),
          ),
        ],
      ),
    );
    if (text == null || !context.mounted) return;
    if (text.isEmpty) return;
    if (material.id == null) return;
    await ref.read(bankRepositoryProvider).updateMaterialSource(
          material.id!,
          kind: 'text',
          text: text,
        );
    ref.invalidate(materialsProvider);
    if (context.mounted) showAppSnack(context, l10n.workspaceSourceSaved);
  }

  Future<void> _pickPdfSource(
    BuildContext context,
    WidgetRef ref,
    StudyMaterial material,
  ) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    try {
      const XTypeGroup group = XTypeGroup(
        label: 'PDF',
        extensions: <String>['pdf'],
        mimeTypes: <String>['application/pdf'],
      );
      final XFile? file = await openFile(
        acceptedTypeGroups: const <XTypeGroup>[group],
      );
      if (file == null || !context.mounted) return;
      final Uint8List bytes = await file.readAsBytes();
      if (!context.mounted) return;
      if (bytes.isEmpty) {
        showAppSnack(context, l10n.aiSourceMissing);
        return;
      }
      if (bytes.length > AppConstants.aiMaxPdfBytes) {
        showAppSnack(context, l10n.aiSourceTooLarge);
        return;
      }
      final String dbPath = ref.read(appDatabaseProvider).db.path;
      final Directory dir = Directory(
        p.join(p.dirname(dbPath), 'material_sources'),
      );
      await dir.create(recursive: true);
      final File target = File(
        p.join(dir.path, 'material_${material.id}.pdf'),
      );
      await target.writeAsBytes(bytes, flush: true);
      await ref.read(bankRepositoryProvider).updateMaterialSource(
            material.id!,
            kind: 'pdf',
            fileName: file.name,
            filePath: target.path,
          );
      ref.invalidate(materialsProvider);
      if (context.mounted) showAppSnack(context, l10n.workspaceSourceSaved);
    } catch (_) {
      if (context.mounted) showAppSnack(context, l10n.aiSourceMissing);
    }
  }

  Future<void> _openBankManager(BuildContext context, WidgetRef ref) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    await Navigator.of(context).push<void>(
      AppPageRoute<void>(
        builder: (_) => MaterialBanksScreen(
          materialId: widget.materialId,
          materialTitle: widget.initialTitle.isEmpty
              ? l10n.materialsTitle
              : widget.initialTitle,
        ),
      ),
    );
    ref.invalidate(materialsProvider);
    ref.invalidate(materialBanksProvider(widget.materialId));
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
              autofocus: true,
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
    final bool answerBased =
        bank.questionType != AiQuestionType.multipleChoice &&
            bank.questionType != AiQuestionType.trueFalse;
    await Navigator.of(context).push<void>(
      AppPageRoute<void>(
        builder: (_) => answerBased
            ? AnswerBankScreen(
                bankId: bank.bankId,
                bankTitle: bank.title,
                initialType: bank.questionType,
              )
            : BankStudyScreen(bankId: bank.bankId, bankTitle: bank.title),
      ),
    );
    ref.invalidate(materialsProvider);
    ref.invalidate(materialBanksProvider(widget.materialId));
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
    final List<QuestionBank> allBanks = await ref
        .read(bankRepositoryProvider)
        .getAll(materialId: widget.materialId);
    final List<Map<String, Object?>> payloadBanks = <Map<String, Object?>>[];
    for (final QuestionBank bank in allBanks) {
      final int? id = bank.id;
      if (id == null) continue;
      final List<Question> questions =
          await ref.read(questionRepositoryProvider).getByBank(id);
      final List<FlashcardView> cards =
          await ref.read(flashcardRepositoryProvider).allForBank(id);
      payloadBanks.add(<String, Object?>{
        'title': bank.title,
        'type': bank.resourceKind == 'flashcards'
            ? 'flashcards'
            : bank.questionType.name,
        'questions': questions
            .map((Question q) => <String, Object?>{
                  'text': q.text,
                  'answer': q.answerText.isNotEmpty
                      ? q.answerText
                      : q.correctAnswerText,
                  'options': q.options
                      .map((QuestionOption o) =>
                          <String, Object?>{'text': o.text})
                      .toList(),
                  'explanation': q.explanation,
                })
            .toList(),
        'flashcards': cards
            .map((FlashcardView c) => <String, Object?>{
                  'front': c.flashcard.front,
                  'back': c.flashcard.back,
                })
            .toList(),
      });
    }
    final String json = const JsonEncoder.withIndent('  ').convert(
      <String, Object?>{
        'material': widget.initialTitle,
        'exportedAt': DateTime.now().toIso8601String(),
        'banks': payloadBanks,
      },
    );
    await Clipboard.setData(ClipboardData(text: json));
    if (!context.mounted) return;
    showAppSnack(context, l10n.workspaceExportCopied);
  }
}

class _SourceCard extends StatelessWidget {
  const _SourceCard({
    required this.material,
    required this.palette,
    required this.sources,
    required this.onPickText,
    required this.onPickPdf,
  });

  final StudyMaterial material;
  final AppPalette palette;
  final List<SubjectSource> sources;
  final VoidCallback onPickText;
  final VoidCallback onPickPdf;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool hasText =
        material.sourceKind == 'text' && material.sourceText.trim().isNotEmpty;
    final bool hasPdf =
        material.sourceKind == 'pdf' && material.sourceFilePath.isNotEmpty;
    final String preview = hasText
        ? (material.sourceText.length > 500
            ? '${material.sourceText.substring(0, 500)}…'
            : material.sourceText)
        : hasPdf
            ? material.sourceFileName
            : l10n.workspaceNoSource;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(LucideIcons.fileText, color: palette.primary, size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      l10n.workspaceSourceTitle,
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
              if (sources.isNotEmpty) ...<Widget>[
                const SizedBox(height: 10),
                for (final SubjectSource source in sources)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Icon(
                          source.isPdf
                              ? LucideIcons.fileUp
                              : LucideIcons.fileText,
                          size: 18,
                          color: palette.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                source.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: palette.text,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (!source.isPdf &&
                                  source.text.trim().isNotEmpty)
                                Text(
                                  source.text.trim().length > 500
                                      ? '${source.text.trim().substring(0, 500)}…'
                                      : source.text.trim(),
                                  maxLines: 8,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13,
                                    height: 1.5,
                                    color: palette.text,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ] else ...<Widget>[
                const SizedBox(height: 10),
                Text(
                  preview,
                  maxLines: hasText ? 8 : 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.5,
                    color: hasText ? palette.text : palette.sub,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        AppActionRow(
          icon: LucideIcons.fileUp,
          title: l10n.workspaceAddPdf,
          subtitle: hasPdf && material.sourceFileName.isNotEmpty
              ? material.sourceFileName
              : l10n.workspaceSourcePdfType,
          onTap: onPickPdf,
        ),
        AppActionRow(
          icon: LucideIcons.clipboardPaste,
          title: l10n.workspaceAddText,
          subtitle: l10n.workspaceSourceTextType,
          onTap: onPickText,
        ),
      ],
    );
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
            for (final (String label, IconData icon, VoidCallback onTap)
                in tools)
              SizedBox(
                width: width,
                child: AppCard(
                  onTap: onTap,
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
                      Text(
                        l10n.workspaceToolSubtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: palette.sub,
                          fontSize: 13,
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

class _BankCard extends StatelessWidget {
  const _BankCard({
    required this.bank,
    required this.typeLabel,
    required this.onOpen,
  });

  final BankOverview bank;
  final String typeLabel;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        onTap: onOpen,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(LucideIcons.library, color: palette.primary, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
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
                      Text(
                        '$typeLabel · ${l10n.banksQuestionCount(bank.totalQuestions)}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: palette.sub,
                          fontSize: 13,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            LearningProgressSummary(
              breakdown: bank.progressBreakdown,
              height: 7,
            ),
          ],
        ),
      ),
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
