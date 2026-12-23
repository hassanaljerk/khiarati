import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_page.dart';
import '../../core/widgets/app_section.dart';
import '../../core/widgets/app_tile.dart';
import '../../domain/entities/bank_overview.dart';
import '../../domain/entities/ai_generation_operation.dart';
import '../../domain/entities/material.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';
import '../ai_generation/generation_progress_screen.dart';
import '../question_banks/bank_study_screen.dart';
import 'source_pick_screen.dart';
import 'subject_style.dart';
import 'subject_widgets.dart';

/// Lists the banks of one kind inside a subject, with a create-new action.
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
      bottom: AppButton(
        l10n.v2CreateNew,
        onPressed: () => _openSourcePick(context, ref),
      ),
      children: <Widget>[
        AppHeader(title: subjectKindLabelFor(context, l10n, kind)),
        Text(
          material.title,
          style: TextStyle(color: palette.sub, fontSize: 14),
        ),
        const SizedBox(height: 16),
        ...banks.when(
          loading: () => <Widget>[const AppSkeleton(height: 120)],
          error: (Object error, StackTrace stack) => <Widget>[
            Text(l10n.errorUnexpected, style: TextStyle(color: palette.danger)),
          ],
          data: (List<BankOverview> all) {
            final List<BankOverview> list = all
                .where(
                    (BankOverview bank) => SubjectKind.fromBank(bank) == kind)
                .toList(growable: false);
            if (list.isEmpty) {
              return <Widget>[
                AppTile(
                  icon: info.icon,
                  title: l10n.v2NoBankYet,
                  info: l10n.v2CreateFirstBank,
                  color: info.color,
                  onTap: () => _openSourcePick(context, ref),
                ),
              ];
            }
            return <Widget>[
              for (int i = 0; i < list.length; i++)
                Reveal(
                  order: i,
                  child: SubjectBankTile(
                    bank: list[i],
                    onTap: () => _openBank(context, ref, list[i]),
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
      final AiGenerationOperation? operation =
          await ref.read(aiGenerationOperationRepositoryProvider).latestForBank(
                bank.bankId,
              );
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
        ref.invalidate(materialBanksProvider(material.id ?? 0));
        ref.invalidate(materialsProvider);
        return;
      }
    }
    if (!context.mounted) return;
    await Navigator.of(context).push<void>(
      AppPageRoute<void>(
        builder: (_) => BankStudyScreen(
          bankId: bank.bankId,
          bankTitle: bank.title,
        ),
      ),
    );
    ref.invalidate(materialBanksProvider(material.id ?? 0));
    ref.invalidate(materialsProvider);
  }
}
