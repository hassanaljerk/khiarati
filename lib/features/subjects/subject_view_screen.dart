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
import '../../core/widgets/source_card.dart';
import '../../core/widgets/weak_topic_card.dart';
import '../../domain/entities/bank_overview.dart';
import '../../domain/entities/material.dart';
import '../../domain/entities/statistics.dart';
import '../../domain/entities/study_mode.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';
import '../data_management/json_management_screen.dart';
import '../quiz/quiz_screen.dart';
import '../workspace/workspace_screen.dart';
import 'kind_banks_screen.dart';
import 'question_type_card.dart';
import 'source_pick_screen.dart';
import 'subject_source_actions.dart';
import 'subject_stats_screen.dart';
import 'subject_style.dart';

/// Material workspace: its sources, seven question-type containers grouped
/// into banks, weak-topic mastery indicators, activity and other learning
/// tools. All data belongs exclusively to this material.
class SubjectViewScreen extends ConsumerWidget {
  const SubjectViewScreen({
    super.key,
    required this.materialId,
    this.initialTitle = '',
  });

  final int materialId;
  final String initialTitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    final AsyncValue<List<MaterialOverview>> materials =
        ref.watch(materialsProvider);
    final AsyncValue<List<SubjectSource>> sources =
        ref.watch(sourcesProvider(materialId));
    final AsyncValue<List<BankOverview>> banks =
        ref.watch(materialBanksProvider(materialId));
    final AsyncValue<StatisticsSnapshot> statistics =
        ref.watch(statisticsProvider);

    if (materials.isLoading) {
      return Scaffold(
        backgroundColor: palette.ground,
        body: const SafeArea(child: AppSkeletonList()),
      );
    }
    if (materials.hasError) {
      return AppPage(
        children: <Widget>[
          AppHeader(title: initialTitle),
          EmptyState(
            icon: LucideIcons.circleAlert,
            title: l10n.commonError,
            body: l10n.errorUnexpected,
            action: AppButton(
              l10n.commonRetry,
              onPressed: () => ref.invalidate(materialsProvider),
            ),
          ),
        ],
      );
    }
    MaterialOverview? overview;
    for (final MaterialOverview item in materials.requireValue) {
      if (item.material.id == materialId) overview = item;
    }
    if (overview == null) {
      return AppPage(
        children: <Widget>[
          AppHeader(title: initialTitle),
          EmptyState(
            icon: LucideIcons.circleAlert,
            title: l10n.aiGenerationMissingTitle,
            body: l10n.errorUnexpected,
            action: AppButton(
              l10n.commonBack,
              onPressed: () => Navigator.of(context).maybePop(),
            ),
          ),
        ],
      );
    }
    final StudyMaterial material = overview.material;
    final List<BankOverview> allBanks = banks.value ?? const <BankOverview>[];
    final List<SubjectSource> allSources =
        sources.value ?? const <SubjectSource>[];
    final Set<int> materialBankIds = <int>{
      for (final BankOverview bank in allBanks) bank.bankId,
    };
    final List<WeakTopic> weakTopics = statistics.value == null
        ? const <WeakTopic>[]
        : statistics.value!.weakTopics
            .where((WeakTopic topic) => materialBankIds.contains(topic.bankId))
            .toList(growable: false);

    List<BankOverview> banksFor(SubjectKind kind) => allBanks
        .where((BankOverview bank) => SubjectKind.fromBank(bank) == kind)
        .toList(growable: false);

    return AppPage(
      onRefresh: () async {
        ref.invalidate(materialsProvider);
        ref.invalidate(sourcesProvider(materialId));
        ref.invalidate(materialBanksProvider(materialId));
        ref.invalidate(statisticsProvider);
        try {
          await ref.read(materialBanksProvider(materialId).future);
        } catch (_) {
          // Rendered by the error branch of the sections.
        }
      },
      children: <Widget>[
        AppHeader(
          title: material.title,
          leading: Hero(
            tag: 'material-icon-$materialId',
            child: Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: palette.tint(AppPalette.subjectColor),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(
                subjectIconData(material.icon),
                color: AppPalette.subjectColor,
                size: 22,
              ),
            ),
          ),
          actions: <Widget>[
            PopupMenuButton<String>(
              tooltip: l10n.materialMenu,
              icon: Icon(LucideIcons.moreVertical, color: palette.text),
              onSelected: (String value) {
                if (value == 'rename') {
                  _rename(context, ref, material);
                } else if (value == 'delete') {
                  _delete(context, ref, material);
                }
              },
              itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
                PopupMenuItem<String>(
                  value: 'rename',
                  child: Text(l10n.banksRename),
                ),
                PopupMenuItem<String>(
                  value: 'delete',
                  child: Text(
                    l10n.commonDelete,
                    style: const TextStyle(color: Color(0xFFB91C1C)),
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 8),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(LucideIcons.gauge, size: 18, color: palette.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.materialActivityLine(
                        overview.sourceCount,
                        overview.bankCount,
                        overview.totalQuestions,
                      ),
                      style: TextStyle(
                        color: palette.text,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              if (overview.totalQuestions > 0) ...<Widget>[
                const SizedBox(height: 10),
                LearningProgressSummary(
                  breakdown: overview.progressBreakdown,
                  title: l10n.materialActivityTitle,
                  height: 7,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: AppButton(
            l10n.v2GenerateQuestions,
            key: const ValueKey<String>('subject-generate-questions'),
            onPressed: () async {
              await Navigator.of(context).push<void>(
                AppPageRoute<void>(
                  builder: (_) => SourcePickScreen(material: material),
                ),
              );
              ref.invalidate(materialBanksProvider(materialId));
              ref.invalidate(materialsProvider);
              ref.invalidate(sourcesProvider(materialId));
            },
          ),
        ),
        AppSectionTitle(
          l10n.v2SourcesTitle,
          action: TextButton(
            onPressed: () => pickAndAddSource(context, ref, material),
            child: Text(l10n.v2AddSource),
          ),
        ),
        if (sources.isLoading)
          const AppSkeleton(height: 72)
        else if (sources.hasError)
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
                  onPressed: () => ref.invalidate(sourcesProvider(materialId)),
                  child: Text(l10n.commonRetry),
                ),
              ],
            ),
          )
        else if (allSources.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: AppCard(
              child: Row(
                children: <Widget>[
                  Icon(LucideIcons.fileText, color: palette.primary, size: 22),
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
          )
        else
          for (int i = 0; i < allSources.length; i++)
            Reveal(
              order: i,
              child: SourceCard(
                source: allSources[i],
                onTap: () => previewSource(context, allSources[i]),
                onPreview: () => previewSource(context, allSources[i]),
                onRename: () => renameSource(context, ref, allSources[i]),
                onReplace: () => replaceSource(context, ref, allSources[i]),
                onDelete: () => deleteSourceWithConfirmation(
                  context,
                  ref,
                  allSources[i],
                ),
              ),
            ),
        AppSectionTitle(l10n.v2SubjectQuestions),
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints box) {
            final List<Widget> tiles = <Widget>[
              for (final SubjectKindInfo info in kGenerationKinds)
                QuestionTypeCard(
                  key: ValueKey<String>('subject-kind-${info.kind.name}'),
                  materialId: materialId,
                  icon: info.icon,
                  color: info.color,
                  heroTag: 'kind-icon-$materialId-${info.kind.name}',
                  label: subjectKindLabelFor(context, l10n, info.kind),
                  description: subjectKindDescription(context, l10n, info.kind),
                  bankCount: banksFor(info.kind).length,
                  questionCount: banksFor(info.kind).fold<int>(
                    0,
                    (int sum, BankOverview bank) => sum + bank.totalQuestions,
                  ),
                  onTap: () => _openKind(context, ref, material, info.kind),
                ),
            ];
            return _twoColumnGrid(box.maxWidth, tiles);
          },
        ),
        if (weakTopics.isNotEmpty) ...<Widget>[
          AppSectionTitle(l10n.homeWeakTopics),
          for (int i = 0; i < weakTopics.length; i++)
            Reveal(
              order: i,
              child: WeakTopicCard(
                topic: weakTopics[i],
                onPractice: () =>
                    _practiceWeakTopic(context, ref, weakTopics[i]),
              ),
            ),
        ],
        AppSectionTitle(l10n.v2OtherLearningTools),
        AppActionRow(
          icon: LucideIcons.layers,
          title: l10n.toolFlashcards,
          subtitle: l10n.v2FlashcardsDesc,
          onTap: () async {
            await Navigator.of(context).push<void>(
              AppPageRoute<void>(
                builder: (_) => KindBanksScreen(
                  material: material,
                  kind: SubjectKind.flashcards,
                ),
              ),
            );
            ref.invalidate(materialBanksProvider(materialId));
            ref.invalidate(materialsProvider);
          },
        ),
        AppActionRow(
          icon: LucideIcons.chartColumn,
          title: l10n.v2SubjectStats,
          subtitle: l10n.statsTitle,
          onTap: () => Navigator.of(context).push<void>(
            AppPageRoute<void>(
              builder: (_) => SubjectStatsScreen(material: material),
            ),
          ),
        ),
        AppActionRow(
          icon: LucideIcons.fileJson,
          title: l10n.jsonToolsTitle,
          subtitle: l10n.settingsJsonToolsDesc,
          onTap: () => Navigator.of(context).push<void>(
            AppPageRoute<void>(
              builder: (_) => const JsonManagementScreen(),
            ),
          ),
        ),
        AppActionRow(
          icon: LucideIcons.library,
          title: l10n.v2OpenWorkspace,
          subtitle: l10n.workspaceAssistantBody,
          onTap: () async {
            await Navigator.of(context).push<void>(
              AppPageRoute<void>(
                builder: (_) => WorkspaceScreen(
                  materialId: materialId,
                  initialTitle: material.title,
                ),
              ),
            );
            ref.invalidate(materialsProvider);
            ref.invalidate(materialBanksProvider(materialId));
            ref.invalidate(sourcesProvider(materialId));
          },
        ),
      ],
    );
  }

  Widget _twoColumnGrid(double maxWidth, List<Widget> tiles) {
    if (maxWidth < 320) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (int i = 0; i < tiles.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Reveal(order: i, child: tiles[i]),
            ),
        ],
      );
    }
    final List<Widget> rows = <Widget>[];
    for (int i = 0; i < tiles.length; i += 2) {
      final Widget first = tiles[i];
      final Widget? second = i + 1 < tiles.length ? tiles[i + 1] : null;
      rows.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Expanded(
                  child: Reveal(order: i, child: first),
                ),
                const SizedBox(width: 12),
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
  }

  Future<void> _openKind(
    BuildContext context,
    WidgetRef ref,
    StudyMaterial material,
    SubjectKind kind,
  ) async {
    await Navigator.of(context).push<void>(
      AppPageRoute<void>(
        builder: (_) => KindBanksScreen(material: material, kind: kind),
      ),
    );
    ref.invalidate(materialsProvider);
    ref.invalidate(materialBanksProvider(materialId));
  }

  Future<void> _practiceWeakTopic(
    BuildContext context,
    WidgetRef ref,
    WeakTopic topic,
  ) async {
    await Navigator.of(context).push<void>(
      AppPageRoute<void>(
        builder: (_) => QuizScreen(
          bankId: topic.bankId,
          bankTitle: topic.topic,
          mode: StudyMode.wrongOnly,
          randomOrder: ref.read(settingsControllerProvider).randomOrder,
          restrictToQuestionIds: topic.questionIds,
        ),
      ),
    );
    ref.invalidate(statisticsProvider);
    ref.invalidate(statisticsForBankProvider);
    ref.invalidate(dailyReviewProvider);
  }

  Future<void> _rename(
    BuildContext context,
    WidgetRef ref,
    StudyMaterial material,
  ) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final int? id = material.id;
    if (id == null) return;
    final TextEditingController controller =
        TextEditingController(text: material.title);
    final String? title = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: Text(l10n.materialsRenameTitle),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(labelText: l10n.aiMaterial),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () {
              final String value = controller.text.trim();
              if (value.isEmpty) return;
              Navigator.of(dialogContext).pop(value);
            },
            child: Text(l10n.commonSave),
          ),
        ],
      ),
    );
    if (title == null || !context.mounted) return;
    await ref.read(bankRepositoryProvider).renameMaterial(id, title);
    ref.invalidate(materialsProvider);
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    StudyMaterial material,
  ) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final int? id = material.id;
    if (id == null) return;
    final bool confirmed = await showConfirmDialog(
      context,
      title: l10n.materialDeleteTitle,
      message: l10n.materialDeleteBody(material.title),
      confirmLabel: l10n.commonDelete,
    );
    if (!confirmed || !context.mounted) return;
    await ref.read(bankRepositoryProvider).deleteMaterial(id);
    ref.invalidate(materialsProvider);
    ref.invalidate(banksControllerProvider);
    ref.invalidate(statisticsProvider);
    ref.invalidate(statisticsForBankProvider);
    if (!context.mounted) return;
    showAppSnack(context, l10n.materialDeleted);
    Navigator.of(context).maybePop();
  }
}
