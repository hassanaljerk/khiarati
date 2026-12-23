import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_page.dart';
import '../../core/widgets/app_section.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/progress_ring.dart';
import '../../domain/entities/material.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';
import '../workspace/workspace_screen.dart';

/// Materials are the highest level of the library. Students browse the
/// coloured material cards, then open the workspace for one material.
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
    return AppPage(
      bottomSafe: false,
      onRefresh: () async {
        ref.invalidate(materialsProvider);
        try {
          await ref.read(materialsProvider.future);
        } catch (_) {
          // Rendered by the error branch.
        }
      },
      bottom: AppButton(l10n.aiNewMaterial, onPressed: _createMaterial),
      children: <Widget>[
        AppHeader(title: l10n.materialsTitle),
        const SizedBox(height: 16),
        AppTextField(
          l10n.materialsSearchHint,
          onChanged: (String value) => setState(() => _query = value),
        ),
        const SizedBox(height: 16),
        ...materials.when(
          loading: () => <Widget>[
            const AppSkeleton(height: 140),
            const SizedBox(height: 12),
            const AppSkeleton(height: 140),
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
            if (all.isEmpty) {
              return <Widget>[
                EmptyState(
                  icon: LucideIcons.library,
                  title: l10n.materialsEmptyTitle,
                  body: l10n.materialsEmptyBody,
                  action: AppButton(
                    l10n.aiNewMaterial,
                    onPressed: _createMaterial,
                  ),
                ),
              ];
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
              LayoutBuilder(
                builder: (BuildContext context, BoxConstraints box) {
                  final double width = box.maxWidth < 320
                      ? box.maxWidth
                      : (box.maxWidth - 12) / 2;
                  return Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: <Widget>[
                      for (int i = 0; i < visible.length; i++)
                        SizedBox(
                          width: width,
                          child: Reveal(
                            order: i,
                            child: _MaterialCard(
                              overview: visible[i],
                              color: AppPalette.materialColor(
                                visible[i].material.id ?? i,
                              ),
                              onOpen: () => _open(visible[i]),
                              onRename: () => _renameMaterial(visible[i]),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ];
          },
        ),
      ],
    );
  }

  Future<void> _open(MaterialOverview overview) async {
    final int? id = overview.material.id;
    if (id == null) return;
    await Navigator.of(context).push<void>(
      AppPageRoute<void>(
        builder: (_) => WorkspaceScreen(
          materialId: id,
          initialTitle: overview.material.title,
        ),
      ),
    );
    ref.invalidate(materialsProvider);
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
    required this.color,
    required this.onOpen,
    required this.onRename,
  });

  final MaterialOverview overview;
  final Color color;
  final VoidCallback onOpen;
  final VoidCallback onRename;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return AppCard(
      color: color,
      onTap: onOpen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              ProgressRing(
                value: overview.progress,
                color: Colors.white,
                size: 56,
                textColor: Colors.white,
              ),
              const Spacer(),
              PopupMenuButton<String>(
                padding: EdgeInsets.zero,
                icon: const Icon(
                  LucideIcons.moreVertical,
                  color: Colors.white,
                  size: 20,
                ),
                onSelected: (String value) {
                  if (value == 'rename') onRename();
                },
                itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
                  PopupMenuItem<String>(
                    value: 'rename',
                    child: Text(l10n.banksRename),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 32),
          Text(
            overview.material.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w700,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}
