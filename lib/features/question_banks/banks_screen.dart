import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/segmented_progress_bar.dart';
import '../../domain/entities/bank_overview.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';

/// The library of subjects (question banks) with search, sort, create, rename
/// and delete. Each subject opens the chapter > lecture screen.
class BanksScreen extends ConsumerStatefulWidget {
  const BanksScreen({super.key});

  @override
  ConsumerState<BanksScreen> createState() => _BanksScreenState();
}

enum _BankSort { recent, name, progress }

class _BanksScreenState extends ConsumerState<BanksScreen> {
  final TextEditingController _search = TextEditingController();
  _BankSort _sort = _BankSort.recent;
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AsyncValue<List<BankOverview>> banks = ref.watch(
      banksControllerProvider,
    );
    final int count = banks.value?.length ?? 0;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 74,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Text(
              l10n.banksTitle,
              style: Theme.of(context)
                  .textTheme
                  .headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 2),
            Text(
              l10n.subjectsCount(count),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ],
        ),
        actions: <Widget>[
          IconButton(
            tooltip: l10n.homeImportQuestions,
            onPressed: _openImport,
            icon: const Icon(LucideIcons.download),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppTheme.pagePadding,
              8,
              AppTheme.pagePadding,
              0,
            ),
            child: TextField(
              controller: _search,
              onChanged: (String value) =>
                  setState(() => _query = value.trim().toLowerCase()),
              decoration: InputDecoration(
                prefixIcon: const Icon(LucideIcons.search, size: 20),
                hintText: l10n.banksSearchHint,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppTheme.pagePadding,
              8,
              AppTheme.pagePadding,
              4,
            ),
            child: Row(
              children: <Widget>[
                Text(
                  l10n.banksSort,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
                const SizedBox(width: 8),
                DropdownButton<_BankSort>(
                  value: _sort,
                  underline: const SizedBox.shrink(),
                  onChanged: (_BankSort? value) {
                    if (value != null) setState(() => _sort = value);
                  },
                  items: <DropdownMenuItem<_BankSort>>[
                    DropdownMenuItem<_BankSort>(
                      value: _BankSort.recent,
                      child: Text(l10n.banksSortRecent),
                    ),
                    DropdownMenuItem<_BankSort>(
                      value: _BankSort.name,
                      child: Text(l10n.banksSortName),
                    ),
                    DropdownMenuItem<_BankSort>(
                      value: _BankSort.progress,
                      child: Text(l10n.banksSortProgress),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: banks.when(
              loading: () => const AppSkeletonList(),
              error: (Object error, StackTrace stack) => EmptyState(
                icon: LucideIcons.circleAlert,
                title: l10n.commonError,
                body: l10n.errorUnexpected,
                action: FilledButton(
                  onPressed: () => ref.invalidate(banksControllerProvider),
                  child: Text(l10n.commonRetry),
                ),
              ),
              data: (List<BankOverview> all) {
                final List<BankOverview> visible = _sorted(
                  all
                      .where(
                        (BankOverview bank) =>
                            _query.isEmpty ||
                            bank.title.toLowerCase().contains(_query),
                      )
                      .toList(),
                );
                if (all.isEmpty) {
                  return EmptyState(
                    icon: LucideIcons.library,
                    title: l10n.banksEmptyTitle,
                    body: l10n.banksEmptyBody,
                    action: FilledButton.icon(
                      onPressed: _openImport,
                      icon: const Icon(LucideIcons.download, size: 18),
                      label: Text(l10n.homeImportQuestions),
                    ),
                  );
                }
                if (visible.isEmpty) {
                  return EmptyState(
                    icon: LucideIcons.searchX,
                    title: l10n.banksNoResults,
                    body: l10n.banksSearchHint,
                  );
                }
                return RefreshIndicator(
                  onRefresh: () async {
                    ref.invalidate(banksControllerProvider);
                    try {
                      await ref.read(banksControllerProvider.future);
                    } catch (_) {
                      // Rendered by the error branch on rebuild.
                    }
                  },
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(
                      AppTheme.pagePadding,
                      8,
                      AppTheme.pagePadding,
                      16,
                    ),
                    itemCount: visible.length,
                    itemBuilder: (BuildContext context, int index) => Reveal(
                      order: index,
                      press: true,
                      child: _BankCard(
                        bank: visible[index],
                        onOpen: () => _openBank(visible[index]),
                        onRename: () => _renameBank(visible[index]),
                        onDelete: () => _deleteBank(visible[index]),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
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
            child: FilledButton(
              onPressed: _createBank,
              child: Text(l10n.banksCreate),
            ),
          ),
        ),
      ),
    );
  }

  List<BankOverview> _sorted(List<BankOverview> banks) {
    final List<BankOverview> copy = List<BankOverview>.of(banks);
    switch (_sort) {
      case _BankSort.recent:
        copy.sort(
          (BankOverview a, BankOverview b) =>
              b.updatedAt.compareTo(a.updatedAt),
        );
      case _BankSort.name:
        copy.sort(
          (BankOverview a, BankOverview b) =>
              a.title.toLowerCase().compareTo(b.title.toLowerCase()),
        );
      case _BankSort.progress:
        copy.sort(
          (BankOverview a, BankOverview b) => b.progress.compareTo(a.progress),
        );
    }
    return copy;
  }

  Future<void> _openImport() async {
    await context.push<void>('/import');
    ref.invalidate(banksControllerProvider);
    ref.invalidate(statisticsProvider);
    ref.invalidate(statisticsForBankProvider);
  }

  void _openBank(BankOverview bank) {
    context.push<void>('/bank/${bank.bankId}', extra: bank.title).then((_) {
      ref.invalidate(banksControllerProvider);
      ref.invalidate(statisticsProvider);
      ref.invalidate(statisticsForBankProvider);
    });
  }

  Future<void> _createBank() async {
    final _BankDraft? draft = await showDialog<_BankDraft>(
      context: context,
      builder: (_) => const _BankEditorDialog(),
    );
    if (draft == null || !mounted) return;
    try {
      final int id = await ref
          .read(banksControllerProvider.notifier)
          .createBank(draft.title, description: draft.description);
      if (!mounted) return;
      showAppSnack(context, AppLocalizations.of(context).banksCreated);
      if (!mounted) return;
      context.push<void>('/bank/$id', extra: draft.title).then((_) {
        ref.invalidate(banksControllerProvider);
        ref.invalidate(statisticsProvider);
        ref.invalidate(statisticsForBankProvider);
      });
    } catch (_) {
      if (!mounted) return;
      showAppSnack(context, AppLocalizations.of(context).errorUnexpected);
    }
  }

  Future<void> _renameBank(BankOverview bank) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String? name = await _promptForName(
      title: l10n.banksRenameTitle,
      initial: bank.title,
      label: l10n.banksNameLabel,
      confirm: l10n.commonSave,
    );
    if (name == null || name.isEmpty) return;
    await ref
        .read(banksControllerProvider.notifier)
        .renameBank(bank.bankId, name);
    if (!mounted) return;
    showAppSnack(context, l10n.banksRenamed);
  }

  Future<void> _deleteBank(BankOverview bank) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool confirmed = await showConfirmDialog(
      context,
      title: l10n.banksDeleteTitle,
      message: l10n.banksDeleteBody(bank.title),
      confirmLabel: l10n.commonDelete,
    );
    if (!confirmed) return;
    await ref.read(banksControllerProvider.notifier).deleteBank(bank.bankId);
    if (!mounted) return;
    showAppSnack(context, l10n.banksDeleted);
  }

  Future<String?> _promptForName({
    required String title,
    required String initial,
    required String label,
    required String confirm,
  }) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextEditingController controller = TextEditingController(
      text: initial,
    );
    return showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) {
        String? error;
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setDialogState) {
            void submit() {
              final String value = controller.text.trim();
              if (value.isEmpty) {
                setDialogState(() => error = l10n.banksNameRequired);
                return;
              }
              Navigator.of(dialogContext).pop(value);
            }

            return AlertDialog(
              title: Text(title),
              content: TextField(
                controller: controller,
                autofocus: true,
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(
                  labelText: label,
                  errorText: error,
                ),
                onSubmitted: (_) => submit(),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: Text(l10n.commonCancel),
                ),
                FilledButton(
                  onPressed: submit,
                  child: Text(confirm),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _BankCard extends StatelessWidget {
  const _BankCard({
    required this.bank,
    required this.onOpen,
    required this.onRename,
    required this.onDelete,
  });

  final BankOverview bank;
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
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 10, 16),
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
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    Text(
                      formatPercentText(bank.progress),
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: scheme.primary,
                      ),
                    ),
                    PopupMenuButton<String>(
                      icon: Icon(
                        LucideIcons.ellipsisVertical,
                        size: 20,
                        color: scheme.onSurfaceVariant,
                      ),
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
                          child: Text(l10n.banksDelete),
                        ),
                      ],
                    ),
                  ],
                ),
                Text(
                  '${l10n.subjectChaptersLectures(bank.chapterCount, bank.lectureCount)} · ${l10n.banksQuestionCount(bank.totalQuestions)}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                ),
                const SizedBox(height: 10),
                SegmentedProgressBar(
                  breakdown: bank.progressBreakdown,
                  height: 6,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BankDraft {
  const _BankDraft(this.title, this.description);

  final String title;
  final String description;
}

class _BankEditorDialog extends StatefulWidget {
  const _BankEditorDialog();

  @override
  State<_BankEditorDialog> createState() => _BankEditorDialogState();
}

class _BankEditorDialogState extends State<_BankEditorDialog> {
  final TextEditingController _title = TextEditingController();
  final TextEditingController _description = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.banksCreateTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          TextField(
            controller: _title,
            autofocus: true,
            decoration: InputDecoration(
              labelText: l10n.banksNameLabel,
              errorText: _error,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _description,
            decoration: InputDecoration(labelText: l10n.banksDescriptionLabel),
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          onPressed: () {
            final String title = _title.text.trim();
            if (title.isEmpty) {
              setState(() => _error = l10n.banksNameRequired);
              return;
            }
            Navigator.of(context)
                .pop(_BankDraft(title, _description.text.trim()));
          },
          child: Text(l10n.commonSave),
        ),
      ],
    );
  }
}

/// A locale-independent integer percentage for compact labels; the value is
/// always rendered in the LTR numeral form used across the mockups.
String formatPercentText(double fraction) {
  final int percent = (fraction.clamp(0, 1) * 100).round();
  return '$percent%';
}
