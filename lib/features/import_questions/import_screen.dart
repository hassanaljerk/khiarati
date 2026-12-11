import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bidi_text.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/section_header.dart';
import '../../domain/services/import_examples.dart';
import '../../domain/services/import_models.dart';
import '../../domain/services/import_parser.dart';
import '../../l10n/app_localizations.dart';

/// Parses on a background isolate when possible. The parser is pure and the
/// result is plain data, so a failure to send it across isolates falls back to
/// the same parser on the main isolate.
ImportPreview parseImportPayload(String raw) => const ImportParser().parse(raw);

/// The import experience: paste, validate, preview and commit.
class ImportScreen extends ConsumerStatefulWidget {
  const ImportScreen({super.key, this.existingBankId, this.existingBankTitle});

  final int? existingBankId;
  final String? existingBankTitle;

  @override
  ConsumerState<ImportScreen> createState() => _ImportScreenState();
}

class _ImportScreenState extends ConsumerState<ImportScreen> {
  final TextEditingController _json = TextEditingController();
  ImportPreview? _preview;
  ImportReport? _report;
  bool _busy = false;
  String? _validationError;

  @override
  void dispose() {
    _json.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.importTitle),
        actions: <Widget>[
          IconButton(
            tooltip: l10n.importClear,
            onPressed: _busy ? null : _clear,
            icon: const Icon(Icons.delete_sweep_outlined),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppTheme.pagePadding,
          12,
          AppTheme.pagePadding,
          40,
        ),
        children: <Widget>[
          Text(
            l10n.importIntro,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
          if (widget.existingBankTitle != null) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              widget.existingBankTitle!,
              style: Theme.of(context)
                  .textTheme
                  .titleSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
          ],
          const SizedBox(height: 16),
          TextField(
            controller: _json,
            minLines: 8,
            maxLines: 14,
            keyboardType: TextInputType.multiline,
            style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
            onChanged: (_) {
              if (_preview != null ||
                  _report != null ||
                  _validationError != null) {
                setState(() {
                  _preview = null;
                  _report = null;
                  _validationError = null;
                });
              }
            },
            decoration: InputDecoration(
              hintText: l10n.importHint,
              filled: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : _paste,
                  icon: const Icon(Icons.content_paste_outlined),
                  label: Text(l10n.importPaste),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : _clear,
                  icon: const Icon(Icons.clear),
                  label: Text(l10n.importClear),
                ),
              ),
            ],
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: _busy ? null : _insertExample,
              icon: const Icon(Icons.auto_fix_high_outlined),
              label: Text(l10n.importInsertExample),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : _validate,
                  icon: const Icon(Icons.fact_check_outlined),
                  label: Text(l10n.importValidate),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  onPressed: (_busy || !(_preview?.canImport ?? false))
                      ? null
                      : _commit,
                  icon: _busy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.save_alt),
                  label: Text(_busy ? l10n.importImporting : l10n.importImport),
                ),
              ),
            ],
          ),
          if (_validationError != null) ...<Widget>[
            const SizedBox(height: 12),
            _ErrorBanner(message: _validationError!),
          ],
          if (_preview != null) ...<Widget>[
            const SizedBox(height: AppTheme.sectionGap),
            _PreviewCard(preview: _preview!),
            const SizedBox(height: 12),
            _IssuesCard(preview: _preview!),
          ],
          if (_report != null) ...<Widget>[
            const SizedBox(height: AppTheme.sectionGap),
            _ReportCard(
              report: _report!,
              onDone: () => Navigator.of(context).pop(),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _paste() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ClipboardData? data = await Clipboard.getData(Clipboard.kTextPlain);
    final String? text = data?.text;
    if (text == null || text.trim().isEmpty) {
      if (!mounted) return;
      showAppSnack(context, l10n.importPasteEmpty);
      return;
    }
    _json.text = text;
    setState(() {
      _preview = null;
      _report = null;
      _validationError = null;
    });
    await _validate();
  }

  void _clear() {
    _json.clear();
    setState(() {
      _preview = null;
      _report = null;
      _validationError = null;
    });
  }

  void _insertExample() {
    _json.text = khiaratiImportExample;
    setState(() {
      _preview = null;
      _report = null;
      _validationError = null;
    });
  }

  Future<void> _validate() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    FocusScope.of(context).unfocus();
    if (_json.text.trim().isEmpty) {
      setState(() {
        _preview = null;
        _report = null;
        _validationError = l10n.importPasteEmpty;
      });
      return;
    }
    setState(() {
      _busy = true;
      _report = null;
      _validationError = null;
    });
    ImportPreview preview;
    try {
      preview = await compute(parseImportPayload, _json.text);
    } catch (_) {
      // If the payload cannot be sent to an isolate, parse it here with the
      // same pure parser. Correctness is identical; only the thread differs.
      preview = _json.text.isEmpty
          ? ImportPreview.fatal(
              const ImportIssue(
                code: ImportIssueCode.emptyInput,
                severity: ImportIssueSeverity.error,
              ),
            )
          : ref.read(importParserProvider).parse(_json.text);
    }
    if (!mounted) return;
    setState(() {
      _preview = preview;
      _busy = false;
    });
  }

  Future<void> _commit() async {
    final ImportPreview? preview = _preview;
    if (preview == null || !preview.canImport) return;
    final AppLocalizations l10n = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      final ImportReport report = await ref
          .read(importServiceProvider)
          .commit(preview, existingBankId: widget.existingBankId);
      ref.invalidate(banksControllerProvider);
      ref.invalidate(statisticsProvider);
      if (widget.existingBankId != null) {
        ref.invalidate(studyPlanProvider(widget.existingBankId!));
      }
      if (!mounted) return;
      setState(() {
        _report = report;
        _busy = false;
      });
      showAppSnack(context, l10n.importSuccessTitle);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _validationError = l10n.errorUnexpected;
      });
    }
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.errorContainer.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: <Widget>[
          Icon(Icons.error_outline, color: scheme.error),
          const SizedBox(width: 10),
          Expanded(child: Text(message)),
        ],
      ),
    );
  }
}

class _PreviewCard extends StatelessWidget {
  const _PreviewCard({required this.preview});

  final ImportPreview preview;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      color: scheme.surfaceContainerHighest.withValues(alpha: 0.35),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            SectionHeader(title: l10n.importOverviewTitle),
            const SizedBox(height: 12),
            if (preview.title.isNotEmpty)
              Text(
                preview.title,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            if (preview.description.isNotEmpty) ...<Widget>[
              const SizedBox(height: 4),
              Text(
                preview.description,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
            const SizedBox(height: 12),
            _KeyValue(label: l10n.importLanguage, value: preview.language),
            _KeyValue(
              label: l10n.importQuestionsDetected,
              value: '${preview.totalQuestions}',
            ),
            _KeyValue(
              label: l10n.importValidQuestions,
              value: '${preview.validCount}',
            ),
            _KeyValue(
              label: l10n.importInvalidQuestions,
              value: '${preview.invalidCount}',
            ),
            _KeyValue(
              label: l10n.importDuplicateQuestions,
              value: '${preview.duplicateCount}',
            ),
            const SizedBox(height: 12),
            Text(
              l10n.importTopics,
              style: Theme.of(context)
                  .textTheme
                  .labelLarge
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 8),
            if (preview.topics.isEmpty)
              Text(
                l10n.importNoTopics,
                style: Theme.of(context).textTheme.bodySmall,
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: preview.topics
                    .map(
                      (String topic) => Chip(
                        label: Text(topic),
                        visualDensity: VisualDensity.compact,
                      ),
                    )
                    .toList(),
              ),
            if (preview.validQuestions.isNotEmpty) ...<Widget>[
              const SizedBox(height: 16),
              Text(
                l10n.importExamples,
                style: Theme.of(context)
                    .textTheme
                    .labelLarge
                    ?.copyWith(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 8),
              for (final ParsedQuestion question in preview.validQuestions.take(
                2,
              ))
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      BidiText(
                        question.text,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 2),
                      BidiText(
                        question.options[question.correctAnswerIndex],
                        style: const TextStyle(
                          color: AppTheme.success,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
            if (!preview.canImport) ...<Widget>[
              const SizedBox(height: 6),
              Text(
                l10n.importCannotImport,
                style: TextStyle(color: scheme.error),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _IssuesCard extends StatelessWidget {
  const _IssuesCard({required this.preview});

  final ImportPreview preview;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (preview.issues.isEmpty) return const SizedBox.shrink();
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      color: scheme.surfaceContainerHighest.withValues(alpha: 0.25),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            SectionHeader(title: l10n.importErrorTitle),
            const SizedBox(height: 4),
            Text(
              l10n.importSummary(
                preview.validCount,
                preview.invalidCount,
                preview.duplicateCount,
              ),
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            for (final ImportIssue issue in preview.issues)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Icon(
                      issue.isError
                          ? Icons.error_outline
                          : Icons.warning_amber_rounded,
                      size: 20,
                      color: issue.isError ? scheme.error : AppTheme.accent,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            issue.questionIndex != null
                                ? l10n.importIssueQuestion(issue.questionIndex!)
                                : l10n.importIssuePayload,
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(color: scheme.onSurfaceVariant),
                          ),
                          Text(_messageFor(l10n, issue)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _messageFor(AppLocalizations l10n, ImportIssue issue) {
    switch (issue.code) {
      case ImportIssueCode.emptyInput:
        return l10n.importIssueEmptyInput;
      case ImportIssueCode.syntax:
        return l10n.importIssueSyntax;
      case ImportIssueCode.notAnObject:
        return l10n.importIssueNotAnObject;
      case ImportIssueCode.formatId:
        return l10n.importIssueFormatId(issue.detail);
      case ImportIssueCode.missingTitle:
        return l10n.importIssueMissingTitle;
      case ImportIssueCode.noQuestions:
        return l10n.importIssueNoQuestions;
      case ImportIssueCode.questionNotObject:
        return l10n.importIssueQuestionNotObject;
      case ImportIssueCode.missingQuestionId:
        return l10n.importIssueMissingQuestionId;
      case ImportIssueCode.missingQuestionText:
        return l10n.importIssueMissingQuestionText;
      case ImportIssueCode.tooFewOptions:
        return l10n.importIssueTooFewOptions;
      case ImportIssueCode.emptyOption:
        return l10n.importIssueEmptyOption;
      case ImportIssueCode.badCorrectIndex:
        return l10n.importIssueBadCorrectIndex;
      case ImportIssueCode.badDifficulty:
        return l10n.importIssueBadDifficulty(issue.detail);
      case ImportIssueCode.duplicateId:
        return l10n.importIssueDuplicateId(issue.detail);
    }
  }
}

class _KeyValue extends StatelessWidget {
  const _KeyValue({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

class _ReportCard extends StatelessWidget {
  const _ReportCard({required this.report, required this.onDone});

  final ImportReport report;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      color: AppTheme.success.withValues(alpha: 0.12),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Icon(Icons.check_circle, color: AppTheme.success),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.importSuccessTitle,
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              l10n.importSuccessBody(
                report.bankTitle,
                report.inserted,
                report.updated,
                report.skipped,
              ),
            ),
            const SizedBox(height: 16),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: FilledButton(
                onPressed: onDone,
                child: Text(l10n.commonClose),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
