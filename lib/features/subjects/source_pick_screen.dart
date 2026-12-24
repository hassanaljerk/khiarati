import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_page.dart';
import '../../core/widgets/app_section.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/source_card.dart';
import '../../domain/entities/material.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';
import 'setup_screen.dart';
import 'subject_source_actions.dart';
import 'subject_style.dart';
import 'type_grid_screen.dart';

/// Step 2 of the generation flow: choose one or more existing sources of the
/// current material, or import a new source without leaving the material.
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
            EmptyState(
              icon: LucideIcons.circleAlert,
              title: l10n.commonError,
              body: l10n.errorUnexpected,
              action: AppButton(
                l10n.commonRetry,
                onPressed: () => ref.invalidate(sourcesProvider(materialId)),
              ),
            ),
          ],
          data: (List<SubjectSource> list) {
            if (list.isEmpty) {
              return <Widget>[
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: EmptyState(
                    icon: LucideIcons.fileText,
                    title: l10n.v2NoSources,
                    body: l10n.materialEmptyHint,
                  ),
                ),
              ];
            }
            return <Widget>[
              for (int i = 0; i < list.length; i++)
                if (list[i].id != null)
                  Reveal(
                    order: i,
                    child: SourceCard(
                      source: list[i],
                      selectable: true,
                      selected: _picked.contains(list[i].id),
                      onTap: () {
                        final int id = list[i].id!;
                        setState(() {
                          if (!_picked.add(id)) _picked.remove(id);
                        });
                      },
                      onPreview: () => previewSource(context, list[i]),
                    ),
                  ),
            ];
          },
        ),
        const SizedBox(height: 4),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          onTap: _import,
          child: Row(
            children: <Widget>[
              Icon(LucideIcons.upload, color: palette.primary, size: 20),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      l10n.v2ImportSource,
                      style: TextStyle(
                        color: palette.text,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      l10n.v2ImportSourceSubtitle,
                      style: TextStyle(color: palette.sub, fontSize: 12),
                    ),
                  ],
                ),
              ),
              Icon(LucideIcons.chevronRight, color: palette.sub, size: 18),
            ],
          ),
        ),
      ],
    );
  }
}
