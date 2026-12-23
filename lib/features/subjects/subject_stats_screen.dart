import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/app_page.dart';
import '../../core/widgets/app_section.dart';
import '../../core/widgets/app_tile.dart';
import '../../domain/entities/material.dart';
import '../../domain/entities/statistics.dart';
import '../../l10n/app_localizations.dart';

/// Subject-scoped statistics from the v2 design: correct/wrong answers,
/// accuracy and saved questions, all computed from real stored history.
class SubjectStatsScreen extends ConsumerWidget {
  const SubjectStatsScreen({super.key, required this.material});

  final StudyMaterial material;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    final int materialId = material.id ?? 0;
    final AsyncValue<GlobalStatistics> totals =
        ref.watch(materialTotalsProvider(materialId));
    return AppPage(
      children: <Widget>[
        AppHeader(title: l10n.v2SubjectStats),
        Text(material.title,
            style: TextStyle(color: palette.sub, fontSize: 14)),
        const SizedBox(height: 16),
        ...totals.when(
          loading: () => <Widget>[const LinearProgressIndicator(minHeight: 2)],
          error: (Object error, StackTrace stack) => <Widget>[
            Text(l10n.errorUnexpected, style: TextStyle(color: palette.danger)),
          ],
          data: (GlobalStatistics stats) {
            final int wrong = stats.incorrectAttempts;
            final int correct = stats.correctAttempts;
            final int accuracy = stats.totalAttempts == 0
                ? 0
                : ((correct * 100) / stats.totalAttempts).round();
            return <Widget>[
              LayoutBuilder(
                builder: (BuildContext context, BoxConstraints box) {
                  final double width = box.maxWidth < 320
                      ? box.maxWidth
                      : (box.maxWidth - 12) / 2;
                  return Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: <Widget>[
                      SizedBox(
                        width: width,
                        child: AppTile(
                          icon: LucideIcons.circleCheck,
                          title: '$correct',
                          info: l10n.v2StatsCorrect,
                          color: const Color(0xFF15803D),
                        ),
                      ),
                      SizedBox(
                        width: width,
                        child: AppTile(
                          icon: LucideIcons.circleX,
                          title: '$wrong',
                          info: l10n.v2StatsWrong,
                          color: const Color(0xFFB91C1C),
                        ),
                      ),
                      SizedBox(
                        width: width,
                        child: AppTile(
                          icon: LucideIcons.target,
                          title: '$accuracy%',
                          info: l10n.v2StatsSubjectAccuracy,
                          color: const Color(0xFF4F46E5),
                        ),
                      ),
                      SizedBox(
                        width: width,
                        child: AppTile(
                          icon: LucideIcons.sparkles,
                          title: '${stats.totalQuestions}',
                          info: l10n.v2StatsSaved,
                          color: const Color(0xFF0F766E),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ];
          },
        ),
      ],
    );
  }
}
