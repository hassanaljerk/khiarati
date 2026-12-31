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
import '../../domain/entities/ai_generation_operation.dart';
import '../../domain/entities/bank_overview.dart';
import '../../domain/entities/statistics.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';
import '../ai_generation/generation_progress_screen.dart';
import '../question_banks/bank_routing.dart';
import '../subjects/subject_style.dart';

/// Central recovery destination for every unfinished generation operation and
/// incomplete bank. Home exposes one compact entry point to this screen so the
/// simplified Home layout stays focused while multiple unfinished items remain
/// easy to discover and resume.
class UnfinishedWorkScreen extends ConsumerWidget {
  const UnfinishedWorkScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    final AsyncValue<StatisticsSnapshot> statistics =
        ref.watch(statisticsProvider);
    final AsyncValue<List<AiGenerationOperation>> incomplete =
        ref.watch(incompleteAiOperationsProvider);

    if (statistics.isLoading) {
      return Scaffold(
        backgroundColor: palette.ground,
        body: const SafeArea(child: AppSkeletonList(rows: 3)),
      );
    }
    if (statistics.hasError) {
      return AppPage(
        children: <Widget>[
          AppHeader(title: l10n.unfinishedWorkTitle),
          EmptyState(
            icon: LucideIcons.circleAlert,
            title: l10n.commonError,
            body: l10n.errorUnexpected,
            action: AppButton(
              l10n.commonRetry,
              onPressed: () {
                ref.invalidate(statisticsProvider);
                ref.invalidate(incompleteAiOperationsProvider);
              },
            ),
          ),
        ],
      );
    }

    final StatisticsSnapshot snapshot = statistics.requireValue;
    final List<AiGenerationOperation> operations =
        incomplete.value ?? const <AiGenerationOperation>[];
    final List<BankOverview> unfinishedBanks = snapshot.banks
        .where((BankOverview bank) => bank.isIncomplete)
        .toList(growable: false);
    final bool operationError = incomplete.hasError;

    return AppPage(
      onRefresh: () async {
        ref.invalidateLibraryCaches();
        try {
          await ref.read(statisticsProvider.future);
        } catch (_) {
          // Rendered by the error branch.
        }
      },
      children: <Widget>[
        AppHeader(title: l10n.unfinishedWorkTitle),
        if (operations.isEmpty &&
            unfinishedBanks.isEmpty &&
            !operationError) ...<Widget>[
          const SizedBox(height: 48),
          EmptyState(
            icon: LucideIcons.checkCheck,
            title: l10n.unfinishedWorkEmptyTitle,
            body: l10n.unfinishedWorkEmptyBody,
          ),
        ],
        if (operationError && operations.isEmpty) ...<Widget>[
          const SizedBox(height: 8),
          AppCard(
            color: palette.tint(palette.danger),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    l10n.errorUnexpected,
                    style: TextStyle(color: palette.danger),
                  ),
                ),
                TextButton(
                  onPressed: () =>
                      ref.invalidate(incompleteAiOperationsProvider),
                  child: Text(l10n.commonRetry),
                ),
              ],
            ),
          ),
        ],
        if (operations.isNotEmpty) ...<Widget>[
          AppSectionTitle(l10n.unfinishedWorkGenerations),
          for (int i = 0; i < operations.length; i++)
            Reveal(
              order: i,
              child: _UnfinishedOperationTile(
                key: ValueKey<String>(
                  'unfinished-operation-${operations[i].id}',
                ),
                operation: operations[i],
                onResume: () async {
                  await Navigator.of(context).push<void>(
                    AppPageRoute<void>(
                      builder: (_) => GenerationProgressScreen(
                        operationId: operations[i].id,
                        returnToRoot: true,
                      ),
                    ),
                  );
                  if (context.mounted) ref.invalidateLibraryCaches();
                },
              ),
            ),
        ],
        if (unfinishedBanks.isNotEmpty) ...<Widget>[
          AppSectionTitle(l10n.unfinishedWorkBanks),
          for (int i = 0; i < unfinishedBanks.length; i++)
            Reveal(
              order: i,
              child: _UnfinishedBankTile(
                key: ValueKey<String>(
                  'unfinished-bank-${unfinishedBanks[i].bankId}',
                ),
                bank: unfinishedBanks[i],
                onTap: () => _openBank(context, ref, unfinishedBanks[i]),
              ),
            ),
        ],
      ],
    );
  }

  Future<void> _openBank(
    BuildContext context,
    WidgetRef ref,
    BankOverview bank,
  ) async {
    final AiGenerationOperation? operation = await ref
        .read(aiGenerationOperationRepositoryProvider)
        .latestForBank(bank.bankId);
    if (!context.mounted) return;
    if (operation != null) {
      await Navigator.of(context).push<void>(
        AppPageRoute<void>(
          builder: (_) => GenerationProgressScreen(
            operationId: operation.id,
            returnToRoot: true,
          ),
        ),
      );
    } else {
      await Navigator.of(context).push<void>(
        AppPageRoute<void>(builder: (_) => bankDestinationFor(bank)),
      );
    }
    if (!context.mounted) return;
    ref.invalidateLibraryCaches();
  }
}

class _UnfinishedOperationTile extends StatelessWidget {
  const _UnfinishedOperationTile({
    super.key,
    required this.operation,
    required this.onResume,
  });

  final AiGenerationOperation operation;
  final VoidCallback onResume;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    final String title = operation.bankTitle.isEmpty
        ? operation.materialTitle
        : operation.bankTitle;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        color: palette.tint(const Color(0xFFB45309)),
        child: Row(
          children: <Widget>[
            const Icon(
              LucideIcons.rotateCcw,
              color: Color(0xFFB45309),
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.text,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    '${operation.materialTitle} · '
                    '${l10n.homeUnfinishedBody(operation.generatedCount, operation.requestedCount)}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: palette.sub, fontSize: 12),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            TextButton(
              onPressed: onResume,
              child: Text(l10n.homeResume),
            ),
          ],
        ),
      ),
    );
  }
}

class _UnfinishedBankTile extends StatelessWidget {
  const _UnfinishedBankTile({
    super.key,
    required this.bank,
    required this.onTap,
  });

  final BankOverview bank;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    final SubjectKind kind = SubjectKind.fromBank(bank);
    final SubjectKindInfo info = subjectKindInfo(kind);
    final bool rtl = Directionality.of(context) == TextDirection.rtl;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        onTap: onTap,
        child: Row(
          children: <Widget>[
            Container(
              width: 42,
              height: 42,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: palette.tint(info.color),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(info.icon, color: info.color, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    bank.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.text,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${bank.materialTitle} · ${subjectKindLabelFor(context, l10n, kind)}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: palette.sub, fontSize: 12),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    l10n.v2BankIncomplete(
                      bank.totalQuestions,
                      bank.targetCount,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFFB45309),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              rtl ? LucideIcons.chevronLeft : LucideIcons.chevronRight,
              color: palette.sub,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}
