import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_page.dart';
import '../../core/widgets/app_section.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/material_card.dart';
import '../../domain/entities/material.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';
import 'new_subject_screen.dart';
import 'subject_view_screen.dart';
import 'type_grid_screen.dart';

/// Subject chooser used by the canonical AI generation flow and compatible
/// non-generation selection paths.
class ChooseSubjectScreen extends ConsumerWidget {
  const ChooseSubjectScreen({super.key, this.generationFlow = false});

  /// When true, selecting a subject continues to question-type selection and
  /// then sources/settings within the AI generation flow. When false, it keeps
  /// the historical subject-detail destination.
  final bool generationFlow;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    final AsyncValue<List<MaterialOverview>> materials =
        ref.watch(materialsProvider);
    return AppPage(
      children: <Widget>[
        AppHeader(title: l10n.v2ChooseSubject),
        const SizedBox(height: 12),
        AppActionRow(
          key: const ValueKey<String>('choose-subject-new'),
          icon: LucideIcons.plus,
          title: l10n.v2NewSubject,
          subtitle: l10n.v2NewSubjectTitle,
          onTap: () => Navigator.of(context).push<void>(
            AppPageRoute<void>(
              builder: (_) => NewSubjectScreen(
                destination: generationFlow
                    ? NewSubjectDestination.typeSelection
                    : NewSubjectDestination.subject,
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        ...materials.when(
          loading: () => <Widget>[const AppSkeleton(height: 140)],
          error: (Object error, StackTrace stack) => <Widget>[
            AppCard(
              child: Text(
                l10n.errorUnexpected,
                style: TextStyle(color: palette.danger),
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
                ),
              ];
            }
            return <Widget>[
              for (int i = 0; i < all.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Reveal(
                    order: i,
                    child: MaterialCard(
                      overview: all[i],
                      accent: AppPalette.materialColor(
                        all[i].material.id ?? i,
                      ),
                      onTap: () async {
                        final int? id = all[i].material.id;
                        if (id == null) return;
                        await Navigator.of(context).push<void>(
                          AppPageRoute<void>(
                            builder: (_) => generationFlow
                                ? TypeGridScreen(material: all[i].material)
                                : SubjectViewScreen(
                                    materialId: id,
                                    initialTitle: all[i].material.title,
                                  ),
                          ),
                        );
                        ref.invalidate(materialsProvider);
                      },
                    ),
                  ),
                ),
            ];
          },
        ),
      ],
    );
  }
}
