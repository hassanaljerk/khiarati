import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_fab.dart';
import '../../core/widgets/app_page.dart';
import '../../core/widgets/app_section.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/segmented_progress_bar.dart';
import '../../domain/entities/ai_generation_operation.dart';
import '../../domain/entities/bank_overview.dart';
import '../../domain/entities/material.dart';
import '../../domain/entities/progress_breakdown.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';
import '../ai_generation/generation_progress_screen.dart';
import '../question_banks/bank_routing.dart';
import 'source_pick_screen.dart';
import 'subject_style.dart';
import 'subject_widgets.dart';

/// Dedicated list of question banks belonging to one subject and question type
/// only, with contextual rename/delete and a compact "+" action that carries
/// the subject+type context into the generation flow.
class KindBanksScreen extends ConsumerWidget {
  const KindBanksScreen({
    super.key,
    required this.material,
    required this.kind,
  });

  final StudyMaterial material;
  final SubjectKind kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    final int materialId = material.id ?? 0;
    final AsyncValue<List<BankOverview>> banks =
        ref.watch(materialBanksProvider(materialId));
    final SubjectKindInfo info = subjectKindInfo(kind);
    return AppPage(
      floatingActionButton: AppFab(
        key: const ValueKey<String>('kind-create-bank-fab'),
        label: l10n.v2CreateQuestions,
        onPressed: () => _openSourcePick(context, ref),
      ),
      children: <Widget>[
        AppHeader(
          title: subjectKindLabelFor(context, l10n, kind),
          leading: Hero(
            tag: 'kind-icon-$materialId-${kind.name}',
            child: Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: palette.tint(info.color),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(info.icon, color: info.color, size: 22),
            ),
          ),
        ),
        Text(
          '${material.title} · ${subjectKindDescription(context, l10n, kind)}',
          style: TextStyle(color: palette.sub, fontSize: 13, height: 1.5),
        ),
        const SizedBox(height: 12),
        ...banks.when(
          loading: () => <Widget>[const AppSkeleton(height: 120)],
          error: (Object error, StackTrace stack) => <Widget>[
            EmptyState(
              icon: LucideIcons.circleAlert,
              title: l10n.commonError,
              body: l10n.errorUnexpected,
              action: AppButton(
                l10n.commonRetry,
                onPressed: () =>
                    ref.invalidate(materialBanksProvider(materialId)),
              ),
            ),
          ],
          data: (List<BankOverview> all) {
            final List<BankOverview> list = all
                .where(
                  (BankOverview bank) => SubjectKind.fromBank(bank) == kind,
                )
                .toList(growable: false);
            if (list.isEmpty) {
              return <Widget>[
                AppCard(
                  child: Column(
                    children: <Widget>[
                      Container(
                        width: 56,
                        height: 56,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: palette.tint(info.color),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Icon(info.icon, color: info.color, size: 28),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        l10n.v2NoBankYet,
                        style: TextStyle(
                          color: palette.text,
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        l10n.v2CreateFirstBank,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: palette.sub, fontSize: 13),
                      ),
                      const SizedBox(height: 14),
                      AppButton(
                        l10n.v2CreateQuestions,
                        key: const ValueKey<String>('kind-empty-create'),
                        onPressed: () => _openSourcePick(context, ref),
                      ),
                    ],
                  ),
                ),
              ];
            }
            final ProgressBreakdown overallBreakdown =
                ProgressBreakdown.fromCounts(
              total: list.fold<int>(
                0,
                (int sum, BankOverview bank) => sum + bank.totalQuestions,
              ),
              mastered: list.fold<int>(
                0,
                (int sum, BankOverview bank) => sum + bank.masteredQuestions,
              ),
              initialMastery: list.fold<int>(
                0,
                (int sum, BankOverview bank) =>
                    sum + bank.initialMasteryQuestions,
              ),
            );
            return <Widget>[
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: AppCard(
                  key: const ValueKey<String>('kind-banks-overall-progress'),
                  child: LearningProgressSummary(
                    breakdown: overallBreakdown,
                    title: l10n.homeOverallProgress,
                    height: 8,
                  ),
                ),
              ),
              for (int i = 0; i < list.length; i++)
                Reveal(
                  order: i,
                  child: SubjectBankTile(
                    bank: list[i],
                    onTap: () => _openBank(context, ref, list[i]),
                    onRename: () => _renameBank(context, ref, list[i]),
                    onDelete: () => _deleteBank(context, ref, list[i]),
                  ),
                ),
            ];
          },
        ),
      ],
    );
  }

  Future<void> _openSourcePick(BuildContext context, WidgetRef ref) async {
    await Navigator.of(context).push<void>(
      AppPageRoute<void>(
        builder: (_) => SourcePickScreen(material: material, kind: kind),
      ),
    );
    ref.invalidate(materialBanksProvider(material.id ?? 0));
    ref.invalidate(materialsProvider);
  }

  Future<void> _openBank(
    BuildContext context,
    WidgetRef ref,
    BankOverview bank,
  ) async {
    if (bank.isIncomplete) {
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
        ref.invalidateLibraryCaches();
        return;
      }
    }
    if (!context.mounted) return;
    await Navigator.of(context).push<void>(
      AppPageRoute<void>(
        builder: (_) => bankDestinationFor(bank),
      ),
    );
    ref.invalidateLibraryCaches();
  }

  Future<void> _renameBank(
    BuildContext context,
    WidgetRef ref,
    BankOverview bank,
  ) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextEditingController controller =
        TextEditingController(text: bank.title);
    final String? name = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: Text(l10n.banksRenameTitle),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(labelText: l10n.banksNameLabel),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () {
              final String value = controller.text.trim();
              if (value.isEmpty) return;
              Navigator.of(dialogContext).pop(value);
            },
            child: Text(l10n.commonSave),
          ),
        ],
      ),
    );
    if (name == null || !context.mounted) return;
    await ref
        .read(banksControllerProvider.notifier)
        .renameBank(bank.bankId, name);
    ref.invalidate(materialBanksProvider(material.id ?? 0));
    ref.invalidate(materialsProvider);
  }

  Future<void> _deleteBank(
    BuildContext context,
    WidgetRef ref,
    BankOverview bank,
  ) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool confirmed = await showConfirmDialog(
      context,
      title: l10n.banksDeleteTitle,
      message: l10n.banksDeleteBody(bank.title),
      confirmLabel: l10n.commonDelete,
    );
    if (!confirmed || !context.mounted) return;
    await ref.read(banksControllerProvider.notifier).deleteBank(bank.bankId);
    ref.invalidate(materialBanksProvider(material.id ?? 0));
    ref.invalidate(materialsProvider);
    if (!context.mounted) return;
    showAppSnack(context, l10n.banksDeleted);
  }
}
