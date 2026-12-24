import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../domain/entities/material.dart';
import '../../features/subjects/subject_style.dart';
import '../../l10n/app_localizations.dart';
import '../utils/formatters.dart';
import 'app_card.dart';
import 'progress_bar.dart';

/// Rich material container used on the Materials screen and selectors. It
/// communicates real counts, progress and last activity instead of looking
/// empty, and exposes contextual rename/delete menu actions.
class MaterialCard extends StatelessWidget {
  const MaterialCard({
    super.key,
    required this.overview,
    this.accent = const Color(0xFF3F51A3),
    required this.onTap,
    this.onRename,
    this.onDelete,
  });

  final MaterialOverview overview;
  final Color accent;
  final VoidCallback onTap;
  final VoidCallback? onRename;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final MaterialOverview item = overview;
    final bool isEmpty = item.bankCount == 0 && item.sourceCount == 0;
    final int? id = item.material.id;
    return AppCard(
      color: accent,
      borderRadius: 22,
      padding: const EdgeInsets.all(16),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Hero(
                tag: id == null ? 'material-icon-none' : 'material-icon-$id',
                child: Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    subjectIconData(item.material.icon),
                    color: Colors.white,
                    size: 24,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      item.material.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n.materialLastActivity(
                        formatRelativeTime(context, l10n, item.updatedAt),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              if (onRename != null || onDelete != null)
                PopupMenuButton<String>(
                  tooltip: l10n.materialMenu,
                  padding: EdgeInsets.zero,
                  icon: const Icon(
                    LucideIcons.moreVertical,
                    color: Colors.white,
                    size: 20,
                  ),
                  onSelected: (String value) {
                    if (value == 'rename') onRename?.call();
                    if (value == 'delete') onDelete?.call();
                  },
                  itemBuilder: (BuildContext context) =>
                      <PopupMenuEntry<String>>[
                    if (onRename != null)
                      PopupMenuItem<String>(
                        value: 'rename',
                        child: Text(l10n.banksRename),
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
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            l10n.materialActivityLine(
              item.sourceCount,
              item.bankCount,
              item.totalQuestions,
            ),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              height: 1.4,
            ),
          ),
          if (isEmpty) ...<Widget>[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: <Widget>[
                  const Icon(
                    LucideIcons.lightbulb,
                    color: Colors.white,
                    size: 16,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.materialEmptyHint,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ] else if (item.totalQuestions > 0) ...<Widget>[
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    l10n.banksStatsLine(
                      item.masteredQuestions,
                      item.totalQuestions,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                    ),
                  ),
                ),
                Text(
                  formatPercent(context, item.progress),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            AppProgressBar(
              value: item.progress,
              height: 6,
              color: Colors.white,
              backgroundColor: Colors.white24,
            ),
          ],
        ],
      ),
    );
  }
}
