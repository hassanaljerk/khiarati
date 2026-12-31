import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_fab.dart';
import '../../core/widgets/app_page.dart';
import '../../core/widgets/app_section.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/material_card.dart';
import '../../core/widgets/segmented_progress_bar.dart';
import '../../domain/entities/material.dart';
import '../../domain/entities/progress_breakdown.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';
import '../subjects/new_subject_screen.dart';
import '../subjects/subject_view_screen.dart';

enum _MaterialSort { recent, name, progress }

/// Subjects are the primary study hierarchy root: rich cards with source,
/// bank and question counts, progress and last activity, plus search, sorting
/// and a compact "+" action for creating a new subject.
class MaterialsScreen extends ConsumerStatefulWidget {
  const MaterialsScreen({super.key});

  @override
  ConsumerState<MaterialsScreen> createState() => _MaterialsScreenState();
}

class _MaterialsScreenState extends ConsumerState<MaterialsScreen> {
  String _query = '';
  _MaterialSort _sort = _MaterialSort.recent;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    final AsyncValue<List<MaterialOverview>> materials =
        ref.watch(materialsProvider);
    final List<MaterialOverview> materialValues =
        materials.value ?? const <MaterialOverview>[];
    final ProgressBreakdown overallBreakdown = ProgressBreakdown.fromCounts(
      total: materialValues.fold<int>(
        0,
        (int sum, MaterialOverview item) => sum + item.totalQuestions,
      ),
      mastered: materialValues.fold<int>(
        0,
        (int sum, MaterialOverview item) => sum + item.masteredQuestions,
      ),
      initialMastery: materialValues.fold<int>(
        0,
        (int sum, MaterialOverview item) =>
            sum + item.principleMasteryQuestions,
      ),
    );
    return AppPage(
      bottomSafe: false,
      floatingActionButton: AppFab(
        key: const ValueKey<String>('subjects-new'),
        label: l10n.v2NewSubject,
        onPressed: _createSubject,
      ),
      onRefresh: () async {
        ref.invalidate(materialsProvider);
        try {
          await ref.read(materialsProvider.future);
        } catch (_) {
          // Rendered by the error branch.
        }
      },
      children: <Widget>[
        AppHeader(title: l10n.banksTitle),
        const SizedBox(height: 8),
        Text(
          l10n.materialsEmptyBody,
          style: TextStyle(color: palette.sub, fontSize: 13, height: 1.5),
        ),
        const SizedBox(height: 12),
        if (materials.hasValue)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: AppCard(
              key: const ValueKey<String>('materials-overall-progress'),
              child: LearningProgressSummary(
                breakdown: overallBreakdown,
                title: l10n.homeOverallProgress,
                height: 8,
              ),
            ),
          ),
        AppTextField(
          l10n.materialsSearchHint,
          onChanged: (String value) => setState(() => _query = value),
        ),
        const SizedBox(height: 8),
        Row(
          children: <Widget>[
            Text(
              l10n.banksSort,
              style: TextStyle(
                color: palette.sub,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 8),
            DropdownButton<_MaterialSort>(
              key: const ValueKey<String>('materials-sort'),
              value: _sort,
              underline: const SizedBox.shrink(),
              dropdownColor: palette.surface,
              style: TextStyle(
                color: palette.text,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
              onChanged: (_MaterialSort? value) {
                if (value != null) setState(() => _sort = value);
              },
              items: <DropdownMenuItem<_MaterialSort>>[
                DropdownMenuItem<_MaterialSort>(
                  value: _MaterialSort.recent,
                  child: Text(l10n.banksSortRecent),
                ),
                DropdownMenuItem<_MaterialSort>(
                  value: _MaterialSort.name,
                  child: Text(l10n.banksSortName),
                ),
                DropdownMenuItem<_MaterialSort>(
                  value: _MaterialSort.progress,
                  child: Text(l10n.banksSortProgress),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 8),
        ...materials.when(
          loading: () => <Widget>[
            const AppSkeleton(height: 150),
            const SizedBox(height: 12),
            const AppSkeleton(height: 150),
          ],
          error: (Object error, StackTrace stack) => <Widget>[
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
          data: (List<MaterialOverview> all) {
            final String q = _query.trim().toLowerCase();
            final List<MaterialOverview> matching = q.isEmpty
                ? List<MaterialOverview>.of(all)
                : all
                    .where(
                      (MaterialOverview m) =>
                          m.material.title.toLowerCase().contains(q),
                    )
                    .toList();
            final List<MaterialOverview> visible = _sorted(matching);
            if (all.isEmpty) {
              return <Widget>[
                EmptyState(
                  icon: LucideIcons.library,
                  title: l10n.materialsEmptyTitle,
                  body: l10n.materialsEmptyBody,
                  action: AppButton(
                    l10n.v2NewSubject,
                    key: const ValueKey<String>('subjects-empty-create'),
                    onPressed: _createSubject,
                  ),
                ),
              ];
            }
            if (visible.isEmpty) {
              return <Widget>[
                EmptyState(
                  icon: LucideIcons.searchX,
                  title: l10n.banksNoResults,
                  body: l10n.materialsSearchHint,
                ),
              ];
            }
            return <Widget>[
              Text(
                l10n.v2SubjectsCount(all.length),
                style: TextStyle(
                  color: palette.sub,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 10),
              ..._materialList(visible),
            ];
          },
        ),
      ],
    );
  }

  List<MaterialOverview> _sorted(List<MaterialOverview> items) {
    int byName(MaterialOverview a, MaterialOverview b) =>
        a.material.title.toLowerCase().compareTo(
              b.material.title.toLowerCase(),
            );
    switch (_sort) {
      case _MaterialSort.recent:
        items.sort((MaterialOverview a, MaterialOverview b) {
          final int byRecent = b.updatedAt.compareTo(a.updatedAt);
          return byRecent != 0 ? byRecent : byName(a, b);
        });
      case _MaterialSort.name:
        items.sort(byName);
      case _MaterialSort.progress:
        items.sort((MaterialOverview a, MaterialOverview b) {
          final int byProgress = b.progress.compareTo(a.progress);
          return byProgress != 0 ? byProgress : byName(a, b);
        });
    }
    return items;
  }

  List<Widget> _materialList(List<MaterialOverview> visible) {
    return <Widget>[
      for (int i = 0; i < visible.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Reveal(
            order: i,
            child: MaterialCard(
              overview: visible[i],
              accent: AppPalette.materialColor(
                visible[i].material.id ?? i,
              ),
              onTap: () => _open(visible[i]),
              onRename: () => _rename(visible[i]),
              onDelete: () => _delete(visible[i]),
            ),
          ),
        ),
    ];
  }

  Future<void> _createSubject() async {
    await Navigator.of(context).push<void>(
      AppPageRoute<void>(builder: (_) => const NewSubjectScreen()),
    );
    if (!mounted) return;
    ref.invalidateLibraryCaches();
  }

  Future<void> _open(MaterialOverview overview) async {
    final int? id = overview.material.id;
    if (id == null) return;
    await Navigator.of(context).push<void>(
      AppPageRoute<void>(
        builder: (_) => SubjectViewScreen(
          materialId: id,
          initialTitle: overview.material.title,
        ),
      ),
    );
    if (!mounted) return;
    ref.invalidateLibraryCaches();
  }

  Future<void> _rename(MaterialOverview overview) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final int? id = overview.material.id;
    if (id == null) return;
    final TextEditingController controller =
        TextEditingController(text: overview.material.title);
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
    if (title == null || !mounted) return;
    await ref.read(bankRepositoryProvider).renameMaterial(id, title);
    if (!mounted) return;
    ref.invalidateLibraryCaches();
  }

  Future<void> _delete(MaterialOverview overview) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final int? id = overview.material.id;
    if (id == null) return;
    final bool confirmed = await showConfirmDialog(
      context,
      title: l10n.materialDeleteTitle,
      message: l10n.materialDeleteBody(overview.material.title),
      confirmLabel: l10n.commonDelete,
    );
    if (!confirmed || !mounted) return;
    await ref.read(bankRepositoryProvider).deleteMaterial(id);
    if (!mounted) return;
    ref.invalidateLibraryCaches();
    showAppSnack(context, l10n.materialDeleted);
  }
}
