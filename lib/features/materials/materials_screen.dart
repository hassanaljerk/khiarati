import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_page.dart';
import '../../core/widgets/app_section.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/app_tile.dart';
import '../../core/widgets/empty_state.dart';
import '../../domain/entities/material.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';
import '../subjects/choose_subject_screen.dart';
import '../subjects/new_subject_screen.dart';
import '../subjects/subject_style.dart';
import '../subjects/subject_view_screen.dart';

/// The Subjects tab from the v2 design: summary tile, subject cards and a
/// "New subject" action. All subjects and their sources/questions come from
/// the real database.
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
    final AppPalette palette = AppPalette.of(context);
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
      bottom: AppButton(
        l10n.v2NewSubject,
        key: const ValueKey<String>('subjects-new'),
        onPressed: _createSubject,
      ),
      children: <Widget>[
        AppHeader(title: l10n.banksTitle),
        const SizedBox(height: 12),
        AppTextField(
          l10n.materialsSearchHint,
          onChanged: (String value) => setState(() => _query = value),
        ),
        const SizedBox(height: 16),
        ...materials.when(
          loading: () => <Widget>[
            const AppSkeleton(height: 120),
            const SizedBox(height: 12),
            const AppSkeleton(height: 120),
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
            final int totalBanks = all.fold<int>(
              0,
              (int sum, MaterialOverview item) => sum + item.bankCount,
            );
            final String q = _query.trim().toLowerCase();
            final List<MaterialOverview> visible = q.isEmpty
                ? all
                : all
                    .where(
                      (MaterialOverview m) =>
                          m.material.title.toLowerCase().contains(q),
                    )
                    .toList();
            return <Widget>[
              AppTile(
                icon: LucideIcons.library,
                title: l10n.v2SubjectsCount(all.length),
                info: l10n.v2BanksStored(totalBanks),
                color: palette.qBox,
                onTap: _createSubject,
              ),
              if (all.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    l10n.materialsEmptyBody,
                    style: TextStyle(color: palette.sub, fontSize: 13),
                  ),
                )
              else if (visible.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    l10n.banksNoResults,
                    style: TextStyle(color: palette.sub, fontSize: 13),
                  ),
                )
              else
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
                              child: AppTile(
                                icon: subjectIconData(
                                  visible[i].material.icon,
                                ),
                                title: visible[i].material.title,
                                info: l10n.v2SubjectTileInfo(
                                  visible[i].bankCount,
                                  visible[i].sourceCount,
                                ),
                                color: AppPalette.subjectColor,
                                onTap: () => _open(visible[i]),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              if (all.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: AppTile(
                    icon: LucideIcons.sparkles,
                    title: l10n.v2GenerateQuestions,
                    info: l10n.v2HomeStartBody,
                    color: const Color(0xFF0F766E),
                    onTap: _startFlow,
                  ),
                ),
            ];
          },
        ),
      ],
    );
  }

  Future<void> _createSubject() async {
    await Navigator.of(context).push<void>(
      AppPageRoute<void>(builder: (_) => const NewSubjectScreen()),
    );
    ref.invalidate(materialsProvider);
  }

  Future<void> _startFlow() async {
    final List<MaterialOverview>? all = ref.read(materialsProvider).value;
    if (all == null || all.isEmpty) {
      await _createSubject();
      return;
    }
    await Navigator.of(context).push<void>(
      AppPageRoute<void>(builder: (_) => const ChooseSubjectScreen()),
    );
    ref.invalidate(materialsProvider);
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
    ref.invalidate(materialsProvider);
  }
}
