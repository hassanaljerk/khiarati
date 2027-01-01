import 'dart:io';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../domain/entities/material.dart';
import '../../l10n/app_localizations.dart';
import '../theme/app_palette.dart';
import '../utils/formatters.dart';
import 'app_card.dart';

/// Reusable source container with type, size/content length, processing
/// status, last update, optional selection indicator and contextual actions.
class SourceCard extends StatelessWidget {
  const SourceCard({
    super.key,
    required this.source,
    this.selectable = false,
    this.selected = false,
    this.onTap,
    this.onPreview,
    this.onRename,
    this.onReplace,
    this.onDelete,
  });

  final SubjectSource source;
  final bool selectable;
  final bool selected;
  final VoidCallback? onTap;
  final VoidCallback? onPreview;
  final VoidCallback? onRename;
  final VoidCallback? onReplace;
  final VoidCallback? onDelete;

  String _detail(AppLocalizations l10n) {
    if (source.isPdf) {
      final File file = File(source.filePath);
      if (source.filePath.trim().isEmpty || !file.existsSync()) {
        return l10n.sourceMissing;
      }
      try {
        final int bytes = file.lengthSync();
        final int kb = (bytes / 1024).ceil();
        return '${l10n.sourceReady} · ${l10n.sourceSizeKb(kb)}';
      } catch (_) {
        return l10n.sourceMissing;
      }
    }
    final int chars = source.text.trim().length;
    return '${l10n.sourceTextReady} · ${l10n.sourceChars(chars)}';
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    final bool hasMenu = onPreview != null ||
        onRename != null ||
        onReplace != null ||
        onDelete != null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        color: selected ? palette.tint(palette.primary) : null,
        padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
        onTap: onTap,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(
                source.isPdf ? LucideIcons.fileUp : LucideIcons.fileText,
                size: 22,
                color: palette.primary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    source.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.text,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${source.isPdf ? l10n.workspaceSourcePdfType : l10n.workspaceSourceTextType} · ${_detail(l10n)}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.sub,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                  if (source.updatedAt != null)
                    Text(
                      l10n.sourceUpdatedAt(
                        formatRelativeTime(context, l10n, source.updatedAt),
                      ),
                      style: TextStyle(color: palette.sub, fontSize: 11),
                    ),
                ],
              ),
            ),
            if (selectable)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Icon(
                  selected ? LucideIcons.circleCheck : LucideIcons.circle,
                  color: selected ? palette.primary : palette.sub,
                  size: 22,
                ),
              ),
            if (hasMenu)
              PopupMenuButton<String>(
                tooltip: l10n.sourceOptions,
                padding: EdgeInsets.zero,
                icon: Icon(
                  LucideIcons.moreVertical,
                  size: 18,
                  color: palette.sub,
                ),
                onSelected: (String value) {
                  if (value == 'preview') onPreview?.call();
                  if (value == 'rename') onRename?.call();
                  if (value == 'replace') onReplace?.call();
                  if (value == 'delete') onDelete?.call();
                },
                itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
                  if (onPreview != null)
                    PopupMenuItem<String>(
                      value: 'preview',
                      child: Text(
                        source.isPdf ? l10n.sourceViewText : l10n.sourcePreview,
                      ),
                    ),
                  if (onRename != null)
                    PopupMenuItem<String>(
                      value: 'rename',
                      child: Text(l10n.sourceRenameTitle),
                    ),
                  if (onReplace != null)
                    PopupMenuItem<String>(
                      value: 'replace',
                      child: Text(l10n.sourceReplace),
                    ),
                  if (onDelete != null)
                    PopupMenuItem<String>(
                      value: 'delete',
                      child: Text(
                        l10n.commonDelete,
                        style: const TextStyle(color: Color(0xFFB91C1C)),
                      ),
                    ),
                ],
              )
            else
              const SizedBox(width: 8),
          ],
        ),
      ),
    );
  }
}
