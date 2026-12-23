import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/segmented_progress_bar.dart';
import '../../domain/entities/ai_question_type.dart';
import '../../domain/entities/bank_overview.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';

/// The single-type question banks that belong to one material.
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
    final AsyncValue<List<BankOverview>> banks =
        ref.watch(materialBanksProvider(materialId));
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(materialTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(
              l10n.materialsBanksTitle,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ],
        ),
      ),
      body: banks.when(
        loading: () => const AppSkeletonList(),
        error: (Object error, StackTrace stack) => EmptyState(
          icon: LucideIcons.circleAlert,
          title: l10n.commonError,
          body: l10n.errorUnexpected,
          action: FilledButton(
            onPressed: () => ref.invalidate(materialBanksProvider(materialId)),
            child: Text(l10n.commonRetry),
          ),
        ),
        data: (List<BankOverview> allRaw) {
          final List<BankOverview> all = allRaw
              .where((BankOverview b) => b.resourceKind != 'flashcards')
              .toList(growable: false);
          if (all.isEmpty) {
            return EmptyState(
              icon: LucideIcons.library,
              title: l10n.materialsNoBanksTitle,
              body: l10n.materialsNoBanksBody,
              action: FilledButton.icon(
                onPressed: () => _createBank(context, ref, all),
                icon: const Icon(LucideIcons.plus, size: 18),
                label: Text(l10n.banksCreate),
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(
              AppTheme.pagePadding,
              12,
              AppTheme.pagePadding,
              24,
            ),
            children: <Widget>[
              for (int i = 0; i < all.length; i++)
                Reveal(
                  order: i,
                  press: true,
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
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppTheme.pagePadding,
            8,
            AppTheme.pagePadding,
            12,
          ),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () async {
                final List<BankOverview> current = (ref
                            .read(materialBanksProvider(materialId))
                            .value ??
                        const <BankOverview>[])
                    .where((BankOverview b) => b.resourceKind != 'flashcards')
                    .toList(growable: false);
                await _createBank(context, ref, current);
              },
              icon: const Icon(LucideIcons.plus, size: 18),
              label: Text(l10n.banksCreate),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _createBank(
    BuildContext context,
    WidgetRef ref,
    List<BankOverview> existing,
  ) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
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
                    decoration: InputDecoration(
                      labelText: l10n.banksNameLabel,
                      errorText: error,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    l10n.aiQuestionType,
                    style: TextStyle(
                      fontSize: 13,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 4),
                  DropdownButton<AiQuestionType>(
                    isExpanded: true,
                    value: type,
                    underline: const SizedBox.shrink(),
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
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        bank.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    PopupMenuButton<String>(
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
                const SizedBox(height: 2),
                Text(
                  '$typeLabel · ${l10n.banksQuestionCount(bank.totalQuestions)}',
                  style: TextStyle(
                    fontSize: 13,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 10),
                LearningProgressSummary(
                  breakdown: bank.progressBreakdown,
                  height: 7,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
