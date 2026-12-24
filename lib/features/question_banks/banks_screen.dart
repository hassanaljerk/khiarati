import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/segmented_progress_bar.dart';
import '../../domain/entities/bank_overview.dart';
import '../../l10n/app_localizations.dart';
import '../import_questions/import_screen.dart';
import 'bank_study_screen.dart';

/// The library of question banks with search, sort, create, rename and delete.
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

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.banksTitle),
        actions: <Widget>[
          IconButton(
            tooltip: l10n.homeImportQuestions,
            onPressed: _openImport,
            icon: const Icon(Icons.download_outlined),
          ),
          IconButton(
            tooltip: l10n.banksCreate,
            onPressed: _createBank,
            icon: const Icon(Icons.add),
          ),
          const SizedBox(width: 4),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _createBank,
        icon: const Icon(Icons.add),
        label: Text(l10n.banksCreate),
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
                prefixIcon: const Icon(Icons.search),
                hintText: l10n.banksSearchHint,
                filled: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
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
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (Object error, StackTrace stack) => EmptyState(
                icon: Icons.error_outline,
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
                    icon: Icons.library_add_outlined,
                    title: l10n.banksEmptyTitle,
                    body: l10n.banksEmptyBody,
                    action: FilledButton.icon(
                      onPressed: _openImport,
                      icon: const Icon(Icons.download_outlined),
                      label: Text(l10n.homeImportQuestions),
                    ),
                  );
                }
                if (visible.isEmpty) {
                  return EmptyState(
                    icon: Icons.search_off,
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
                      100,
                    ),
                    itemCount: visible.length,
                    itemBuilder: (BuildContext context, int index) => _BankCard(
                      bank: visible[index],
                      onOpen: () => _openBank(visible[index]),
                      onRename: () => _renameBank(visible[index]),
                      onDelete: () => _deleteBank(visible[index]),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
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
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const ImportScreen()));
    ref.invalidate(banksControllerProvider);
    ref.invalidate(statisticsProvider);
  }

  void _openBank(BankOverview bank) {
    Navigator.of(context)
        .push(
      MaterialPageRoute<void>(
        builder: (_) =>
            BankStudyScreen(bankId: bank.bankId, bankTitle: bank.title),
      ),
    )
        .then((_) {
      ref.invalidate(banksControllerProvider);
      ref.invalidate(statisticsProvider);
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
      Navigator.of(context)
          .push(
        MaterialPageRoute<void>(
          builder: (_) => BankStudyScreen(bankId: id, bankTitle: draft.title),
        ),
      )
          .then((_) {
        ref.invalidate(banksControllerProvider);
        ref.invalidate(statisticsProvider);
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
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      color: scheme.surfaceContainerHighest.withValues(alpha: 0.35),
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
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
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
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
                        child: Text(l10n.banksDelete),
                      ),
                    ],
                  ),
                ],
              ),
              Row(
                children: <Widget>[
                  Icon(
                    Icons.help_outline,
                    size: 16,
                    color: scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    l10n.banksQuestionCount(bank.totalQuestions),
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              LearningProgressSummary(
                breakdown: bank.progressBreakdown,
                title: l10n.homeOverallProgress,
                height: 8,
              ),
              const SizedBox(height: 10),
              Text(
                l10n.banksStatsLine(
                  bank.masteredQuestions,
                  bank.totalQuestions,
                ),
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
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
