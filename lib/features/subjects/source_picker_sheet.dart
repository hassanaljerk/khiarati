import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:smooth_sheets/smooth_sheets.dart';

import '../../app/providers.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/source_card.dart';
import '../../domain/entities/material.dart';
import '../../l10n/app_localizations.dart';
import 'subject_source_actions.dart';

/// Bottom sheet that lets the student pick existing sources of one material or
/// import a new one, without leaving the configuration screen.
Future<List<SubjectSource>?> showSourcePickerSheet(
  BuildContext context, {
  required StudyMaterial material,
  required List<SubjectSource> initialSelected,
}) {
  return Navigator.of(context).push<List<SubjectSource>>(
    ModalSheetRoute<List<SubjectSource>>(
      barrierDismissible: true,
      swipeDismissible: true,
      builder: (BuildContext sheetContext) {
        final AppPalette palette = AppPalette.of(sheetContext);
        return Sheet(
          decoration: MaterialSheetDecoration(
            size: SheetSize.fit,
            color: palette.ground,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            clipBehavior: Clip.antiAlias,
          ),
          child: Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
            ),
            child: SizedBox(
              height: MediaQuery.sizeOf(sheetContext).height * 0.78,
              child: _SourcePickerSheet(
                material: material,
                initialSelected: initialSelected,
              ),
            ),
          ),
        );
      },
    ),
  );
}

class _SourcePickerSheet extends ConsumerStatefulWidget {
  const _SourcePickerSheet({
    required this.material,
    required this.initialSelected,
  });

  final StudyMaterial material;
  final List<SubjectSource> initialSelected;

  @override
  ConsumerState<_SourcePickerSheet> createState() => _SourcePickerSheetState();
}

class _SourcePickerSheetState extends ConsumerState<_SourcePickerSheet> {
  late final Set<int> _selected = <int>{
    for (final SubjectSource source in widget.initialSelected)
      if (source.id != null) source.id!,
  };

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
        if (source.id != null && _selected.contains(source.id)) source,
    ];
    return Material(
      color: palette.ground,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 8, 8),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    l10n.sourceSelect,
                    style: TextStyle(
                      color: palette.text,
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: l10n.commonClose,
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(LucideIcons.x, color: palette.text),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              children: <Widget>[
                if (sources.isLoading)
                  const LinearProgressIndicator(minHeight: 2)
                else if (all.isEmpty)
                  EmptyState(
                    icon: LucideIcons.fileText,
                    title: l10n.v2NoSources,
                    body: l10n.materialEmptyHint,
                  )
                else
                  for (final SubjectSource source in all)
                    if (source.id != null)
                      SourceCard(
                        source: source,
                        selectable: true,
                        selected: _selected.contains(source.id),
                        onTap: () {
                          final int id = source.id!;
                          setState(() {
                            if (!_selected.add(id)) _selected.remove(id);
                          });
                        },
                      ),
                const SizedBox(height: 8),
                AppCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  onTap: () async {
                    final SubjectSource? added = await pickAndAddSource(
                      context,
                      ref,
                      widget.material,
                    );
                    if (!mounted) return;
                    if (added?.id != null) {
                      setState(() => _selected.add(added!.id!));
                    }
                    ref.invalidate(sourcesProvider(materialId));
                  },
                  child: Row(
                    children: <Widget>[
                      Icon(LucideIcons.upload,
                          color: palette.primary, size: 20),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              l10n.v2ImportSource,
                              style: TextStyle(
                                color: palette.text,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              l10n.v2ImportSourceSubtitle,
                              style: TextStyle(
                                color: palette.sub,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              width: double.infinity,
              child: AppButton(
                l10n.commonDone,
                key: const ValueKey<String>('source-picker-done'),
                onPressed: selected.isEmpty
                    ? null
                    : () => Navigator.of(context).pop(selected),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
