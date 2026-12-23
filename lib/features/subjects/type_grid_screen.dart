import 'package:flutter/material.dart';

import '../../core/theme/app_palette.dart';
import '../../core/widgets/app_page.dart';
import '../../core/widgets/app_section.dart';
import '../../core/widgets/app_tile.dart';
import '../../domain/entities/material.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';
import 'setup_screen.dart';
import 'subject_style.dart';

/// Step 3 of the v2 flow after a new subject: choose what to generate.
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
                      info: l10n.v2GenerateAction,
                      color: info.color,
                      onTap: () => Navigator.of(context).push<void>(
                        AppPageRoute<void>(
                          builder: (_) => SetupScreen(
                            material: material,
                            kind: info.kind,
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
