import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_logo.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/progress_bar.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/stat_tile.dart';
import '../../domain/entities/bank_overview.dart';
import '../../domain/entities/statistics.dart';
import '../../l10n/app_localizations.dart';
import '../import_questions/import_screen.dart';
import '../question_banks/bank_study_screen.dart';
import '../question_banks/banks_screen.dart';

/// The dashboard: overall progress, library counters and quick entry points.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AsyncValue<StatisticsSnapshot> statistics = ref.watch(
      statisticsProvider,
    );

    return Scaffold(
      appBar: AppBar(
        title: const AppLogo(size: 34),
        actions: <Widget>[
          IconButton(
            tooltip: l10n.homeImportQuestions,
            onPressed: () => _openImport(context, ref),
            icon: const Icon(Icons.add_circle_outline),
          ),
        ],
      ),
      body: statistics.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (Object error, StackTrace stack) => _HomeError(
          onRetry: () {
            ref.invalidate(banksControllerProvider);
            ref.invalidate(statisticsProvider);
          },
        ),
        data: (StatisticsSnapshot snapshot) => RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(banksControllerProvider);
            ref.invalidate(statisticsProvider);
            try {
              await ref.read(statisticsProvider.future);
            } catch (_) {
              // The error branch of the provider renders the failure.
            }
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppTheme.pagePadding,
              8,
              AppTheme.pagePadding,
              32,
            ),
            children: <Widget>[
              Text(
                l10n.homeWelcomeBack,
                style: Theme.of(context)
                    .textTheme
                    .headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                l10n.homeGreeting,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
              const SizedBox(height: 20),
              _OverallProgressCard(
                statistics: snapshot.global,
                onImport: () => _openImport(context, ref),
              ),
              const SizedBox(height: 20),
              _StatRow(
                children: <Widget>[
                  StatTile(
                    icon: Icons.help_outline_rounded,
                    label: l10n.homeTotalQuestions,
                    value: '${snapshot.global.totalQuestions}',
                  ),
                  StatTile(
                    icon: Icons.library_books_outlined,
                    label: l10n.homeTotalBanks,
                    value: '${snapshot.global.totalBanks}',
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _StatRow(
                children: <Widget>[
                  StatTile(
                    icon: Icons.verified_outlined,
                    label: l10n.homeMastered,
                    value: '${snapshot.global.masteredQuestions}',
                    accent: AppTheme.success,
                  ),
                  StatTile(
                    icon: Icons.pending_outlined,
                    label: l10n.homeRemaining,
                    value: '${snapshot.global.remainingQuestions}',
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                children: <Widget>[
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => _openImport(context, ref),
                      icon: const Icon(Icons.download_outlined),
                      label: Text(l10n.homeImportQuestions),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const BanksScreen(),
                        ),
                      ),
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: Text(l10n.homeQuickStudy),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppTheme.sectionGap),
              SectionHeader(
                title: l10n.homeRecentBanks,
                action: TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const BanksScreen(),
                    ),
                  ),
                  child: Text(l10n.homeSeeAll),
                ),
              ),
              const SizedBox(height: 12),
              if (snapshot.banks.isEmpty)
                EmptyState(
                  icon: Icons.library_add_outlined,
                  title: l10n.homeEmptyTitle,
                  body: l10n.homeEmptyBody,
                  action: FilledButton.icon(
                    onPressed: () => _openImport(context, ref),
                    icon: const Icon(Icons.download_outlined),
                    label: Text(l10n.homeImportQuestions),
                  ),
                )
              else
                _RecentBanks(banks: snapshot.banks.take(6).toList()),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openImport(BuildContext context, WidgetRef ref) async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const ImportScreen()));
    ref.invalidate(banksControllerProvider);
    ref.invalidate(statisticsProvider);
  }
}

class _OverallProgressCard extends StatelessWidget {
  const _OverallProgressCard({
    required this.statistics,
    required this.onImport,
  });

  final GlobalStatistics statistics;
  final VoidCallback onImport;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      color: scheme.primaryContainer.withValues(alpha: 0.55),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    l10n.homeOverallProgress,
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                Text(
                  formatPercent(context, statistics.masteryRate),
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: scheme.primary,
                      ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            AppProgressBar(value: statistics.masteryRate, height: 10),
            const SizedBox(height: 12),
            Text(
              '${statistics.masteredQuestions} / ${statistics.totalQuestions}',
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecentBanks extends StatelessWidget {
  const _RecentBanks({required this.banks});

  final List<BankOverview> banks;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: banks
          .map(
            (BankOverview bank) => Card(
              elevation: 0,
              margin: const EdgeInsets.only(bottom: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              color: Theme.of(context)
                  .colorScheme
                  .surfaceContainerHighest
                  .withValues(alpha: 0.35),
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                leading: CircleAvatar(
                  backgroundColor:
                      Theme.of(context).colorScheme.primaryContainer,
                  child: Icon(
                    Icons.library_books_rounded,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                title: Text(
                  bank.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const SizedBox(height: 6),
                    AppProgressBar(value: bank.progress, height: 5),
                    const SizedBox(height: 6),
                    Text(
                      AppLocalizations.of(context).banksStatsLine(
                        bank.masteredQuestions,
                        bank.totalQuestions,
                      ),
                    ),
                  ],
                ),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => BankStudyScreen(
                      bankId: bank.bankId,
                      bankTitle: bank.title,
                    ),
                  ),
                ),
              ),
            ),
          )
          .toList(),
    );
  }
}

class _HomeError extends StatelessWidget {
  const _HomeError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return EmptyState(
      icon: Icons.error_outline,
      title: l10n.commonError,
      body: l10n.errorUnexpected,
      action: FilledButton(onPressed: onRetry, child: Text(l10n.commonRetry)),
    );
  }
}

/// A pair of stat tiles stretched to equal height.
///
/// [IntrinsicHeight] lets the taller card (a wrapped label or a large system
/// text size) define the row height, so the value and label can never spill out
/// of their container.
class _StatRow extends StatelessWidget {
  const _StatRow({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final List<Widget> spaced = <Widget>[];
    for (int i = 0; i < children.length; i++) {
      if (i > 0) spaced.add(const SizedBox(width: 12));
      spaced.add(Expanded(child: children[i]));
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: spaced,
      ),
    );
  }
}
