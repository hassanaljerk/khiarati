import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_page.dart';
import '../../core/widgets/app_section.dart';
import '../../core/widgets/app_tile.dart';
import '../../domain/entities/material.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';
import 'new_subject_screen.dart';
import 'subject_style.dart';
import 'subject_view_screen.dart';

/// Subject chooser shown before generating questions when subjects already
/// exist.
class ChooseSubjectScreen extends ConsumerWidget {
  const ChooseSubjectScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    final AsyncValue<List<MaterialOverview>> materials =
        ref.watch(materialsProvider);
    return AppPage(
      bottom: AppButton(
        l10n.v2NewSubject,
        onPressed: () => Navigator.of(context).push<void>(
          AppPageRoute<void>(builder: (_) => const NewSubjectScreen()),
        ),
      ),
      children: <Widget>[
        AppHeader(title: l10n.v2ChooseSubject),
        const SizedBox(height: 16),
        ...materials.when(
          loading: () => <Widget>[const AppSkeleton(height: 120)],
          error: (Object error, StackTrace stack) => <Widget>[
            Text(l10n.errorUnexpected, style: TextStyle(color: palette.danger)),
          ],
          data: (List<MaterialOverview> all) => <Widget>[
            for (final MaterialOverview item in all)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: AppTile(
                  icon: subjectIconData(item.material.icon),
                  title: item.material.title,
                  info: l10n.v2SubjectInfoSource(item.sourceCount),
                  color: AppPalette.subjectColor,
                  onTap: () async {
                    final int? id = item.material.id;
                    if (id == null) return;
                    await Navigator.of(context).push<void>(
                      AppPageRoute<void>(
                        builder: (_) => SubjectViewScreen(
                          materialId: id,
                          initialTitle: item.material.title,
                        ),
                      ),
                    );
                    ref.invalidate(materialsProvider);
                  },
                ),
              ),
          ],
        ),
      ],
    );
  }
}
