import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';

import '../../core/theme/app_palette.dart';
import '../../core/widgets/app_page.dart';
import '../../core/widgets/app_section.dart';
import '../../core/widgets/app_tile.dart';
import '../../domain/entities/material.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';
import 'setup_screen.dart';
import 'source_pick_screen.dart';
import 'subject_style.dart';

/// AI generation flow step 2: choose the question type from a staggered grid
/// of icon tiles. The selected type is carried into the subject's source
/// picker and then generation settings.
class TypeGridScreen extends StatelessWidget {
  const TypeGridScreen({
    super.key,
    required this.material,
    this.selectedSources = const <SubjectSource>[],
  });

  final StudyMaterial material;
  final List<SubjectSource> selectedSources;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    return AppPage(
      children: <Widget>[
        AppHeader(title: l10n.v2WhatGenerate),
        Text(
          '${material.title} · ${l10n.v2SelectedSources(selectedSources.length)}',
          style: TextStyle(color: palette.sub, fontSize: 14),
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints box) {
            final int columns = box.maxWidth < 320 ? 1 : 2;
            return StaggeredGrid.count(
              crossAxisCount: columns,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              children: <Widget>[
                for (int i = 0; i < kGenerationKinds.length; i++)
                  Reveal(
                    order: i,
                    child: AppTile(
                      key: ValueKey<String>(
                        'generation-type-${kGenerationKinds[i].kind.name}',
                      ),
                      icon: kGenerationKinds[i].icon,
                      title: subjectKindLabelFor(
                        context,
                        l10n,
                        kGenerationKinds[i].kind,
                      ),
                      info: l10n.v2GenerateAction,
                      color: kGenerationKinds[i].color,
                      onTap: () => Navigator.of(context).push<void>(
                        AppPageRoute<void>(
                          builder: (_) => selectedSources.isEmpty
                              ? SourcePickScreen(
                                  material: material,
                                  kind: kGenerationKinds[i].kind,
                                )
                              : SetupScreen(
                                  material: material,
                                  kind: kGenerationKinds[i].kind,
                                  selectedSources: selectedSources,
                                ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
