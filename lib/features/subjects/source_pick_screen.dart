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
import '../../domain/entities/material.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';
import 'setup_screen.dart';
import 'subject_source_actions.dart';
import 'subject_style.dart';
import 'type_grid_screen.dart';

/// Step 2 of the v2 flow: list the subject's sources, let the student add
/// more, and pick one or more sources for generation.
class SourcePickScreen extends ConsumerStatefulWidget {
  const SourcePickScreen({
    super.key,
    required this.material,
    this.kind,
  });

  final StudyMaterial material;
  final SubjectKind? kind;

  @override
  ConsumerState<SourcePickScreen> createState() => _SourcePickScreenState();
}

class _SourcePickScreenState extends ConsumerState<SourcePickScreen> {
  final Set<int> _picked = <int>{};

  Future<void> _import() async {
    final SubjectSource? added =
        await pickAndAddSource(context, ref, widget.material);
    if (!mounted) return;
    if (added?.id != null) {
      setState(() => _picked.add(added!.id!));
    }
    ref.invalidate(sourcesProvider(widget.material.id ?? 0));
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    final int materialId = widget.material.id ?? 0;
    final AsyncValue<List<SubjectSource>> sources =
        ref.watch(sourcesProvider(materialId));
    final List<SubjectSource> all = sources.value ?? const <SubjectSource>[];
    final List<SubjectSource> selected = <SubjectSource>[
      for (final SubjectSource source in all)
        if (source.id != null && _picked.contains(source.id)) source,
    ];
    return AppPage(
      bottom: AppButton(
        l10n.v2Next,
        key: const ValueKey<String>('source-pick-next'),
        onPressed: selected.isEmpty
            ? null
            : () {
                final SubjectKind? kind = widget.kind;
                final Widget next = kind == null
                    ? TypeGridScreen(
                        material: widget.material,
                        selectedSources: selected,
                      )
                    : SetupScreen(
                        material: widget.material,
                        kind: kind,
                        selectedSources: selected,
                      );
                Navigator.of(context).push<void>(
                  AppPageRoute<void>(builder: (_) => next),
                );
              },
      ),
      children: <Widget>[
        AppHeader(title: l10n.v2SourcesTitle),
        Text(
          '${widget.material.title} · ${l10n.v2SourcesHint}',
          style: TextStyle(color: palette.sub, fontSize: 14),
        ),
        const SizedBox(height: 16),
        ...sources.when(
          loading: () => <Widget>[const AppSkeleton(height: 72)],
          error: (Object error, StackTrace stack) => <Widget>[
            Text(
              l10n.errorUnexpected,
              style: TextStyle(color: palette.danger),
            ),
          ],
          data: (List<SubjectSource> list) {
            if (list.isEmpty) {
              return <Widget>[
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    l10n.v2NoSources,
                    style: TextStyle(color: palette.sub),
                  ),
                ),
              ];
            }
            return <Widget>[
              for (int i = 0; i < list.length; i++)
                if (list[i].id != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Reveal(
                      order: i,
                      child: AppCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        onTap: () {
                          final int id = list[i].id!;
                          setState(() {
                            if (!_picked.add(id)) _picked.remove(id);
                          });
                        },
                        child: Row(
                          children: <Widget>[
                            Icon(
                              list[i].isPdf
                                  ? LucideIcons.fileUp
                                  : LucideIcons.fileText,
                              size: 20,
                              color: palette.primary,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    list[i].title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: palette.text,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    list[i].isPdf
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
                            Checkbox(
                              value: _picked.contains(list[i].id),
                              onChanged: (bool? value) {
                                final int id = list[i].id!;
                                setState(() {
                                  if (value == true) {
                                    _picked.add(id);
                                  } else {
                                    _picked.remove(id);
                                  }
                                });
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
            ];
          },
        ),
        const SizedBox(height: 4),
        AppTile(
          icon: LucideIcons.upload,
          title: l10n.v2ImportSource,
          info: l10n.v2ImportSourceSubtitle,
          color: const Color(0xFF0F766E),
          onTap: _import,
        ),
      ],
    );
  }
}
