import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_page.dart';
import '../../core/widgets/app_section.dart';
import '../../core/widgets/app_tile.dart';
import '../../core/widgets/empty_state.dart';
import '../../domain/entities/bank_overview.dart';
import '../../domain/entities/material.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';
import '../workspace/workspace_screen.dart';
import 'kind_banks_screen.dart';
import 'source_pick_screen.dart';
import 'subject_source_actions.dart';
import 'subject_stats_screen.dart';
import 'subject_style.dart';

/// The subject page from the v2 design: its sources, question kinds and more
/// options (including the full existing workspace for advanced features).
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

    if (materials.isLoading) {
      return Scaffold(
        backgroundColor: palette.ground,
        body: const SafeArea(child: AppSkeletonList()),
      );
    }
    MaterialOverview? overview;
    if (materials.hasValue) {
      for (final MaterialOverview item in materials.requireValue) {
        if (item.material.id == materialId) overview = item;
      }
    }
    if (overview == null) {
      return AppPage(
        children: <Widget>[
          AppHeader(title: initialTitle),
          EmptyState(
            icon: LucideIcons.circleAlert,
            title: l10n.errorUnexpected,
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

    int countFor(SubjectKind kind) => allBanks
        .where((BankOverview bank) => SubjectKind.fromBank(bank) == kind)
        .length;

    return AppPage(
      onRefresh: () async {
        ref.invalidate(materialsProvider);
        ref.invalidate(sourcesProvider(materialId));
        ref.invalidate(materialBanksProvider(materialId));
        try {
          await ref.read(materialBanksProvider(materialId).future);
        } catch (_) {
          // Rendered by the error branch of the sections.
        }
      },
      children: <Widget>[
        AppHeader(
          title: material.title,
          actions: <Widget>[
            IconButton(
              tooltip: l10n.banksRename,
              onPressed: () => _rename(context, ref, material),
              icon: Icon(LucideIcons.pencil, color: palette.text, size: 20),
            ),
          ],
        ),
        const SizedBox(height: 4),
        AppSectionTitle(l10n.v2SourcesTitle),
        if (sources.isLoading)
          const AppSkeleton(height: 64)
        else if (allSources.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              l10n.v2NoSources,
              style: TextStyle(color: palette.sub, fontSize: 13),
            ),
          )
        else
          for (final SubjectSource source in allSources)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AppCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Row(
                  children: <Widget>[
                    Icon(
                      source.isPdf ? LucideIcons.fileUp : LucideIcons.fileText,
                      size: 20,
                      color: palette.primary,
                    ),
                    const SizedBox(width: 12),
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
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            source.isPdf
                                ? l10n.workspaceSourcePdfType
                                : l10n.workspaceSourceTextType,
                            style: TextStyle(
                              color: palette.sub,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        AppTile(
          icon: LucideIcons.upload,
          title: l10n.v2AddSource,
          info: l10n.v2ImportSourceSubtitle,
          color: const Color(0xFF0F766E),
          onTap: () => pickAndAddSource(context, ref, material),
        ),
        AppSectionTitle(l10n.v2SubjectQuestions),
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints box) {
            final double width =
                box.maxWidth < 320 ? box.maxWidth : (box.maxWidth - 12) / 2;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: <Widget>[
                for (final SubjectKindInfo info in kSubjectKinds)
                  SizedBox(
                    width: width,
                    child: AppTile(
                      icon: info.icon,
                      title: subjectKindLabelFor(context, l10n, info.kind),
                      info: l10n.v2KindBankCount(countFor(info.kind)),
                      color: info.color,
                      onTap: () => _openKind(
                        context,
                        ref,
                        material,
                        info.kind,
                        countFor(info.kind),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        AppSectionTitle(l10n.v2OtherOptions),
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

  Future<void> _openKind(
    BuildContext context,
    WidgetRef ref,
    StudyMaterial material,
    SubjectKind kind,
    int count,
  ) async {
    await Navigator.of(context).push<void>(
      AppPageRoute<void>(
        builder: (_) => count == 0
            ? SourcePickScreen(material: material, kind: kind)
            : KindBanksScreen(material: material, kind: kind),
      ),
    );
    ref.invalidate(materialsProvider);
    ref.invalidate(materialBanksProvider(materialId));
    ref.invalidate(sourcesProvider(materialId));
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
}
