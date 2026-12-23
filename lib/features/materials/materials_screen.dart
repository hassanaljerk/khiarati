import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/empty_state.dart';
import '../../domain/entities/material.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';
import '../workspace/workspace_screen.dart';

/// Materials are the highest level of the library. Students browse materials
/// first, then open the single-type question banks inside each material.
class MaterialsScreen extends ConsumerStatefulWidget {
  const MaterialsScreen({super.key});

  @override
  ConsumerState<MaterialsScreen> createState() => _MaterialsScreenState();
}

class _MaterialsScreenState extends ConsumerState<MaterialsScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AsyncValue<List<MaterialOverview>> materials =
        ref.watch(materialsProvider);
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(l10n.materialsTitle),
            Text(
              l10n.materialsCount(materials.value?.length ?? 0),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ],
        ),
      ),
      body: materials.when(
        loading: () => const AppSkeletonList(rows: 4),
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
          if (all.isEmpty) {
            return EmptyState(
              icon: LucideIcons.library,
              title: l10n.materialsEmptyTitle,
              body: l10n.materialsEmptyBody,
              action: FilledButton.icon(
                onPressed: _createMaterial,
                icon: const Icon(LucideIcons.plus, size: 18),
                label: Text(l10n.aiNewMaterial),
              ),
            );
          }
          final String q = _query.trim().toLowerCase();
          final List<MaterialOverview> visible = q.isEmpty
              ? all
              : all
                  .where(
                    (MaterialOverview m) =>
                        m.material.title.toLowerCase().contains(q),
                  )
                  .toList();
          return Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppTheme.pagePadding,
                  8,
                  AppTheme.pagePadding,
                  4,
                ),
                child: TextField(
                  onChanged: (String value) => setState(() => _query = value),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(LucideIcons.search, size: 20),
                    hintText: l10n.materialsSearchHint,
                  ),
                ),
              ),
              Expanded(
                child: visible.isEmpty
                    ? EmptyState(
                        icon: LucideIcons.searchX,
                        title: l10n.banksNoResults,
                        body: l10n.materialsSearchHint,
                      )
                    : RefreshIndicator(
                        onRefresh: () async {
                          ref.invalidate(materialsProvider);
                          try {
                            await ref.read(materialsProvider.future);
                          } catch (_) {
                            // Rendered by the error branch.
                          }
                        },
                        child: ListView.builder(
                          padding: const EdgeInsets.fromLTRB(
                            AppTheme.pagePadding,
                            8,
                            AppTheme.pagePadding,
                            16,
                          ),
                          itemCount: visible.length,
                          itemBuilder: (BuildContext context, int index) =>
                              StaggeredEntrance(
                            index: index,
                            child: PressScale(
                              child: _MaterialCard(
                                overview: visible[index],
                                onOpen: () {
                                  final MaterialOverview overview =
                                      visible[index];
                                  Navigator.of(context).push<void>(
                                    AppPageRoute<void>(
                                      builder: (_) => WorkspaceScreen(
                                        materialId: overview.material.id ?? 0,
                                        initialTitle: overview.material.title,
                                      ),
                                    ),
                                  );
                                },
                                onRename: () => _renameMaterial(visible[index]),
                              ),
                            ),
                          ),
                        ),
                      ),
              ),
            ],
          );
        },
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppTheme.pagePadding,
            8,
            AppTheme.pagePadding,
            12,
          ),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _createMaterial,
              icon: const Icon(LucideIcons.plus, size: 18),
              label: Text(l10n.aiNewMaterial),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _createMaterial() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String? title = await _askName(
      title: l10n.aiNewMaterial,
      label: l10n.aiMaterial,
      confirm: l10n.commonSave,
    );
    if (title == null || !mounted) return;
    await ref
        .read(bankRepositoryProvider)
        .createMaterial(StudyMaterial(title: title));
    ref.invalidate(materialsProvider);
    ref.invalidate(banksControllerProvider);
    if (!mounted) return;
    showAppSnack(context, l10n.materialsCreated);
  }

  Future<void> _renameMaterial(MaterialOverview overview) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String? title = await _askName(
      title: l10n.materialsRenameTitle,
      label: l10n.aiMaterial,
      confirm: l10n.commonSave,
      initial: overview.material.title,
    );
    final int? id = overview.material.id;
    if (title == null || id == null || !mounted) return;
    await ref.read(bankRepositoryProvider).renameMaterial(id, title);
    ref.invalidate(materialsProvider);
    ref.invalidate(banksControllerProvider);
  }

  Future<String?> _askName({
    required String title,
    required String label,
    required String confirm,
    String initial = '',
  }) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextEditingController controller =
        TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) {
        String? error;
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setDialogState) {
            void submit() {
              final String value = controller.text.trim();
              if (value.isEmpty) {
                setDialogState(() => error = l10n.aiMaterialTitleRequired);
                return;
              }
              Navigator.of(dialogContext).pop(value);
            }

            return AlertDialog(
              title: Text(title),
              content: TextField(
                controller: controller,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: label,
                  errorText: error,
                ),
                onSubmitted: (_) => submit(),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: Text(l10n.commonCancel),
                ),
                FilledButton(onPressed: submit, child: Text(confirm)),
              ],
            );
          },
        );
      },
    );
  }
}

class _MaterialCard extends StatelessWidget {
  const _MaterialCard({
    required this.overview,
    required this.onOpen,
    required this.onRename,
  });

  final MaterialOverview overview;
  final VoidCallback onOpen;
  final VoidCallback onRename;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        overview.material.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    PopupMenuButton<String>(
                      onSelected: (String value) {
                        if (value == 'rename') onRename();
                      },
                      itemBuilder: (BuildContext context) =>
                          <PopupMenuEntry<String>>[
                        PopupMenuItem<String>(
                          value: 'rename',
                          child: Text(l10n.banksRename),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${l10n.materialsBankCount(overview.bankCount)} · '
                  '${l10n.banksQuestionCount(overview.totalQuestions)}',
                  style: TextStyle(
                    fontSize: 13,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.materialsTypeSummary(overview.questionTypes.length),
                  style: TextStyle(
                    fontSize: 12,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
