import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_page.dart';
import '../../core/widgets/app_section.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/segmented_progress_bar.dart';
import '../../domain/entities/ai_question_type.dart';
import '../../domain/entities/bank_overview.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';

/// The single-type question banks that belong to one material in the approved
/// design.
class MaterialBanksScreen extends ConsumerWidget {
  const MaterialBanksScreen({
    super.key,
    required this.materialId,
    required this.materialTitle,
  });

  final int materialId;
  final String materialTitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    final AsyncValue<List<BankOverview>> banks =
        ref.watch(materialBanksProvider(materialId));
    return banks.when(
      loading: () => Scaffold(
        backgroundColor: palette.ground,
        body: const SafeArea(child: AppSkeletonList()),
      ),
      error: (Object error, StackTrace stack) => AppPage(
        children: <Widget>[
          AppHeader(title: materialTitle),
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
      ),
      data: (List<BankOverview> allRaw) {
        final List<BankOverview> all = allRaw
            .where((BankOverview b) => b.resourceKind != 'flashcards')
            .toList(growable: false);
        return AppPage(
          bottom: AppButton(
            l10n.banksCreate,
            onPressed: () async {
              final List<BankOverview> current =
                  (ref.read(materialBanksProvider(materialId)).value ??
                          const <BankOverview>[])
                      .where((BankOverview b) => b.resourceKind != 'flashcards')
                      .toList(growable: false);
              await _createBank(context, ref, current);
            },
          ),
          children: <Widget>[
            AppHeader(title: materialTitle),
            const SizedBox(height: 4),
            Text(
              l10n.materialsBanksTitle,
              style: TextStyle(color: palette.sub, fontSize: 13),
            ),
            const SizedBox(height: 16),
            if (all.isEmpty)
              EmptyState(
                icon: LucideIcons.library,
                title: l10n.materialsNoBanksTitle,
                body: l10n.materialsNoBanksBody,
                action: AppButton(
                  l10n.banksCreate,
                  onPressed: () => _createBank(context, ref, all),
                ),
              )
            else
              for (int i = 0; i < all.length; i++)
                Reveal(
                  order: i,
                  child: _BankTypeCard(
                    bank: all[i],
                    typeLabel: _typeLabel(l10n, all[i].questionType),
                    onOpen: () => context.push<void>(
                      '/bank/${all[i].bankId}',
                      extra: all[i].title,
                    ),
                    onRename: () => _renameBank(context, ref, all[i]),
                    onDelete: () => _deleteBank(context, ref, all[i]),
                  ),
                ),
          ],
        );
      },
    );
  }

  Future<void> _createBank(
    BuildContext context,
    WidgetRef ref,
    List<BankOverview> existing,
  ) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    final TextEditingController title = TextEditingController();
    AiQuestionType type = AiQuestionType.multipleChoice;
    String? error;
    final _NewBankDraft? draft = await showDialog<_NewBankDraft>(
      context: context,
      builder: (BuildContext dialogContext) => StatefulBuilder(
        builder: (BuildContext context, StateSetter setDialogState) {
          void submit() {
            final String name = title.text.trim();
            if (name.isEmpty) {
              setDialogState(() => error = l10n.banksNameRequired);
              return;
            }
            final bool used = existing.any(
              (BankOverview bank) => bank.questionType == type,
            );
            if (used) {
              setDialogState(() => error = l10n.materialsTypeBankExists);
              return;
            }
            Navigator.of(dialogContext).pop(_NewBankDraft(name, type));
          }

          return AlertDialog(
            title: Text(l10n.banksCreateTitle),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  TextField(
                    controller: title,
                    autofocus: true,
                    style: TextStyle(color: palette.text, fontSize: 15),
                    decoration: InputDecoration(
                      labelText: l10n.banksNameLabel,
                      errorText: error,
                      filled: true,
                      fillColor: palette.soft,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    l10n.aiQuestionType,
                    style: TextStyle(color: palette.sub, fontSize: 13),
                  ),
                  const SizedBox(height: 4),
                  DropdownButton<AiQuestionType>(
                    isExpanded: true,
                    value: type,
                    underline: const SizedBox.shrink(),
                    dropdownColor: palette.surface,
                    items: <DropdownMenuItem<AiQuestionType>>[
                      for (final AiQuestionType item in AiQuestionType.values)
                        DropdownMenuItem<AiQuestionType>(
                          value: item,
                          child: Text(_typeLabel(l10n, item)),
                        ),
                    ],
                    onChanged: (AiQuestionType? value) {
                      if (value != null) setDialogState(() => type = value);
                    },
                  ),
                ],
              ),
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: Text(l10n.commonCancel),
              ),
              FilledButton(onPressed: submit, child: Text(l10n.commonSave)),
            ],
          );
        },
      ),
    );
    if (draft == null || !context.mounted) return;
    final int id = await ref.read(banksControllerProvider.notifier).createBank(
          draft.title,
          materialId: materialId,
          questionType: draft.type,
        );
    ref.invalidate(materialsProvider);
    ref.invalidate(materialBanksProvider(materialId));
    if (!context.mounted) return;
    await context.push<void>('/bank/$id', extra: draft.title);
    ref.invalidate(materialsProvider);
    ref.invalidate(materialBanksProvider(materialId));
  }

  Future<void> _renameBank(
    BuildContext context,
    WidgetRef ref,
    BankOverview bank,
  ) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    final TextEditingController controller =
        TextEditingController(text: bank.title);
    final String? name = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: Text(l10n.banksRenameTitle),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: TextStyle(color: palette.text, fontSize: 15),
          decoration: InputDecoration(
            labelText: l10n.banksNameLabel,
            filled: true,
            fillColor: palette.soft,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none,
            ),
          ),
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
    ref.invalidate(materialBanksProvider(materialId));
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
    ref.invalidate(materialBanksProvider(materialId));
    ref.invalidate(materialsProvider);
    if (!context.mounted) return;
    showAppSnack(context, l10n.banksDeleted);
  }

  String _typeLabel(AppLocalizations l10n, AiQuestionType type) {
    switch (type) {
      case AiQuestionType.multipleChoice:
        return l10n.aiTypeMultipleChoice;
      case AiQuestionType.trueFalse:
        return l10n.aiTypeTrueFalse;
      case AiQuestionType.fillBlank:
        return l10n.aiTypeFillBlank;
      case AiQuestionType.questionAnswer:
        return l10n.aiTypeQuestionAnswer;
      case AiQuestionType.translationWriting:
        return l10n.aiTypeTranslation;
      case AiQuestionType.definitions:
        return l10n.aiTypeDefinitions;
      case AiQuestionType.understandingAnalysis:
        return l10n.aiTypeUnderstanding;
    }
  }
}

class _NewBankDraft {
  const _NewBankDraft(this.title, this.type);

  final String title;
  final AiQuestionType type;
}

class _BankTypeCard extends StatelessWidget {
  const _BankTypeCard({
    required this.bank,
    required this.typeLabel,
    required this.onOpen,
    required this.onRename,
    required this.onDelete,
  });

  final BankOverview bank;
  final String typeLabel;
  final VoidCallback onOpen;
  final VoidCallback onRename;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        onTap: onOpen,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(LucideIcons.folder, size: 20, color: palette.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        bank.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: palette.text,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          height: 1.5,
                        ),
                      ),
                      Text(
                        '$typeLabel · ${l10n.banksQuestionCount(bank.totalQuestions)}',
                        style: TextStyle(color: palette.sub, fontSize: 13),
                      ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  icon: Icon(LucideIcons.moreVertical, color: palette.sub),
                  onSelected: (String value) {
                    if (value == 'rename') onRename();
                    if (value == 'delete') onDelete();
                  },
                  itemBuilder: (BuildContext context) =>
                      <PopupMenuEntry<String>>[
                    PopupMenuItem<String>(
                      value: 'rename',
                      child: Text(l10n.banksRename),
                    ),
                    PopupMenuItem<String>(
                      value: 'delete',
                      child: Text(l10n.commonDelete),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),
            LearningProgressSummary(
              breakdown: bank.progressBreakdown,
              height: 7,
            ),
          ],
        ),
      ),
    );
  }
}
