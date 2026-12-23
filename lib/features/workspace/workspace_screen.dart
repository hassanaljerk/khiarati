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
import '../../core/theme/app_theme.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/empty_state.dart';
import '../../domain/entities/ai_question_type.dart';
import '../../domain/entities/bank_overview.dart';
import '../../domain/entities/flashcard.dart';
import '../../domain/entities/material.dart';
import '../../domain/entities/question.dart';
import '../../domain/entities/question_bank.dart';
import '../../l10n/app_localizations.dart';
import '../ai_generation/ai_generation_screen.dart';
import '../materials/material_banks_screen.dart';
import '../question_banks/bank_study_screen.dart';
import '../study_tools/answer_bank_screen.dart';
import '../study_tools/flashcard_manager_screen.dart';
import '../study_tools/flashcards_screen.dart';
import '../../ui/motion/motion.dart';

/// Source-centered study workspace. A material is the workspace: its study
/// source, AI assistant actions, single-type question banks and flashcard
/// collections live together here.
class WorkspaceScreen extends ConsumerWidget {
  const WorkspaceScreen({
    super.key,
    required this.materialId,
    this.initialTitle = '',
  });

  final int materialId;
  final String initialTitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AsyncValue<List<MaterialOverview>> materials =
        ref.watch(materialsProvider);
    final AsyncValue<List<BankOverview>> banks =
        ref.watch(materialBanksProvider(materialId));

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _title(materials.value, initialTitle),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: <Widget>[
          IconButton(
            tooltip: l10n.workspaceExport,
            onPressed: () => _export(context, ref),
            icon: const Icon(LucideIcons.share2),
          ),
        ],
      ),
      body: materials.when(
        loading: () => const AppSkeletonList(),
        error: (Object error, StackTrace stack) => EmptyState(
          icon: LucideIcons.circleAlert,
          title: l10n.commonError,
          body: l10n.errorUnexpected,
          action: FilledButton(
            onPressed: () => ref.invalidate(materialsProvider),
            child: Text(l10n.commonRetry),
          ),
        ),
        data: (List<MaterialOverview> all) {
          MaterialOverview? overview;
          for (final MaterialOverview item in all) {
            if (item.material.id == materialId) overview = item;
          }
          if (overview == null) {
            return EmptyState(
              icon: LucideIcons.circleAlert,
              title: l10n.aiGenerationMissingTitle,
              body: l10n.errorUnexpected,
              action: OutlinedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(l10n.commonBack),
              ),
            );
          }
          final StudyMaterial material = overview.material;
          final List<BankOverview> allBanks =
              banks.value ?? const <BankOverview>[];
          final List<BankOverview> questionBanks = allBanks
              .where((BankOverview b) => b.resourceKind != 'flashcards')
              .toList(growable: false);
          final List<BankOverview> flashcardBanks = allBanks
              .where((BankOverview b) => b.resourceKind == 'flashcards')
              .toList(growable: false);
          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(materialsProvider);
              ref.invalidate(materialBanksProvider(materialId));
              try {
                await ref.read(materialBanksProvider(materialId).future);
              } catch (_) {
                // Rendered by the error branch.
              }
            },
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppTheme.pagePadding,
                10,
                AppTheme.pagePadding,
                32,
              ),
              children: <Widget>[
                Reveal(
                  child: _SourceCard(
                    material: material,
                    onPickText: () => _setTextSource(context, ref, material),
                    onPickPdf: () => _pickPdfSource(context, ref, material),
                  ),
                ),
                const SizedBox(height: 16),
                _AssistantCard(
                  material: material,
                  onGenerate: (AiQuestionType? type,
                          {bool flashcards = false}) =>
                      _openGeneration(
                    context,
                    material,
                    type: type,
                    flashcards: flashcards,
                  ),
                ),
                const SizedBox(height: 20),
                _SectionTitle(
                  title: l10n.workspaceQuestionBanks,
                  actionLabel: l10n.banksCreate,
                  onAction: () => _openBankManager(context, ref),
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
                      press: true,
                      child: _BankCard(
                        bank: questionBanks[i],
                        typeLabel:
                            _typeLabel(l10n, questionBanks[i].questionType),
                        onOpen: () => _openBank(context, questionBanks[i]),
                      ),
                    ),
                const SizedBox(height: 20),
                _SectionTitle(
                  title: l10n.workspaceFlashcardCollections,
                  actionLabel: l10n.workspaceNewCollection,
                  onAction: () =>
                      _createFlashcardCollection(context, ref, material),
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
                      press: true,
                      child: _FlashcardCollectionCard(
                        bank: flashcardBanks[i],
                        onStudy: () =>
                            _openFlashcards(context, flashcardBanks[i]),
                        onManage: () =>
                            _manageFlashcards(context, ref, flashcardBanks[i]),
                      ),
                    ),
                const SizedBox(height: 20),
                _SectionTitle(title: l10n.workspaceReviewTools),
                _ReviewTools(materialId: materialId, banks: allBanks),
              ],
            ),
          );
        },
      ),
    );
  }

  String _title(List<MaterialOverview>? all, String fallback) {
    if (all != null) {
      for (final MaterialOverview item in all) {
        if (item.material.id == materialId) return item.material.title;
      }
    }
    return fallback;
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

  Future<void> _openGeneration(
    BuildContext context,
    StudyMaterial material, {
    AiQuestionType? type,
    bool flashcards = false,
  }) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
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
    final List<MaterialOverview>? all = ref.read(materialsProvider).value;
    String title = initialTitle;
    if (all != null) {
      for (final MaterialOverview item in all) {
        if (item.material.id == materialId) title = item.material.title;
      }
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MaterialBanksScreen(
          materialId: materialId,
          materialTitle: title.isEmpty ? l10n.materialsTitle : title,
        ),
      ),
    );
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
    ref.invalidate(materialBanksProvider(materialId));
    ref.invalidate(materialsProvider);
  }

  Future<void> _openBank(BuildContext context, BankOverview bank) async {
    final bool answerBased =
        bank.questionType != AiQuestionType.multipleChoice &&
            bank.questionType != AiQuestionType.trueFalse;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => answerBased
            ? AnswerBankScreen(
                bankId: bank.bankId,
                bankTitle: bank.title,
                initialType: bank.questionType,
              )
            : BankStudyScreen(bankId: bank.bankId, bankTitle: bank.title),
      ),
    );
  }

  Future<void> _openFlashcards(BuildContext context, BankOverview bank) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FlashcardsScreen(
          bankId: bank.bankId,
          bankTitle: bank.title,
        ),
      ),
    );
  }

  Future<void> _manageFlashcards(
    BuildContext context,
    WidgetRef ref,
    BankOverview bank,
  ) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FlashcardManagerScreen(
          bankId: bank.bankId,
          bankTitle: bank.title,
        ),
      ),
    );
    ref.invalidate(materialBanksProvider(materialId));
    ref.invalidate(materialsProvider);
  }

  Future<void> _export(BuildContext context, WidgetRef ref) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final List<QuestionBank> allBanks =
        await ref.read(bankRepositoryProvider).getAll(materialId: materialId);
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
        'material': initialTitle,
        'exportedAt': DateTime.now().toIso8601String(),
        'banks': payloadBanks,
      },
    );
    await Clipboard.setData(ClipboardData(text: json));
    if (!context.mounted) return;
    showAppSnack(context, l10n.workspaceExportCopied);
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, this.actionLabel, this.onAction});

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
          ),
          if (actionLabel != null)
            TextButton(onPressed: onAction, child: Text(actionLabel!)),
        ],
      ),
    );
  }
}

class _SourceCard extends StatelessWidget {
  const _SourceCard({
    required this.material,
    required this.onPickText,
    required this.onPickPdf,
  });

  final StudyMaterial material;
  final VoidCallback onPickText;
  final VoidCallback onPickPdf;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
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
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: scheme.primaryContainer.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(LucideIcons.fileText, color: scheme.primary, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.workspaceSourceTitle,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            preview,
            maxLines: hasText ? 6 : 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              height: 1.45,
              color: hasText ? scheme.onSurface : scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              OutlinedButton.icon(
                onPressed: onPickPdf,
                icon: const Icon(LucideIcons.fileUp, size: 16),
                label: Text(l10n.workspaceAddPdf),
              ),
              OutlinedButton.icon(
                onPressed: onPickText,
                icon: const Icon(LucideIcons.clipboardPaste, size: 16),
                label: Text(l10n.workspaceAddText),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AssistantCard extends StatelessWidget {
  const _AssistantCard({required this.material, required this.onGenerate});

  final StudyMaterial material;
  final void Function(AiQuestionType? type, {bool flashcards}) onGenerate;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final List<(String, IconData, VoidCallback)> actions =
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
      (
        l10n.aiTypeFlashcards,
        LucideIcons.layers,
        () => onGenerate(null, flashcards: true)
      ),
    ];
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(LucideIcons.sparkles, color: scheme.primary, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.workspaceAssistantTitle,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            l10n.workspaceAssistantBody,
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final (String label, IconData icon, VoidCallback onTap)
                  in actions)
                ActionChip(
                  avatar: Icon(icon, size: 16, color: scheme.primary),
                  label: Text(label),
                  onPressed: onTap,
                ),
            ],
          ),
        ],
      ),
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
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: <Widget>[
                Icon(LucideIcons.library, color: scheme.primary, size: 22),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        bank.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '$typeLabel · ${l10n.banksQuestionCount(bank.totalQuestions)}',
                        style: TextStyle(
                          fontSize: 12,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(LucideIcons.chevronRight,
                    size: 18, color: scheme.onSurfaceVariant),
              ],
            ),
          ),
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
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(LucideIcons.layers, color: scheme.primary, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  bank.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: FilledButton.icon(
                  onPressed: onStudy,
                  icon: const Icon(LucideIcons.play, size: 16),
                  label: Text(l10n.toolFlashcards),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onManage,
                  icon: const Icon(LucideIcons.pencil, size: 16),
                  label: Text(l10n.flashcardsManage),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ReviewTools extends StatelessWidget {
  const _ReviewTools({required this.materialId, required this.banks});

  final int materialId;
  final List<BankOverview> banks;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            l10n.workspaceReviewBody,
            style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              ActionChip(
                avatar: const Icon(LucideIcons.brain, size: 16),
                label: Text(l10n.toolSmartReview),
                onPressed: () {
                  if (banks.isEmpty) return;
                  final BankOverview first = banks.first;
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => BankStudyScreen(
                        bankId: first.bankId,
                        bankTitle: first.title,
                      ),
                    ),
                  );
                },
              ),
              ActionChip(
                avatar: const Icon(LucideIcons.listChecks, size: 16),
                label: Text(l10n.workspaceOpenBanks),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => MaterialBanksScreen(
                      materialId: materialId,
                      materialTitle: '',
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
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
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
            ),
          ),
          TextButton(onPressed: onAction, child: Text(actionLabel)),
        ],
      ),
    );
  }
}
