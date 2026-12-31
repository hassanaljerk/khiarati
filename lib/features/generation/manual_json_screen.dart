import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_page.dart';
import '../../core/widgets/app_section.dart';
import '../../core/widgets/bidi_text.dart';
import '../../core/widgets/dialogs.dart';
import '../../domain/entities/ai_question_type.dart';
import '../../domain/entities/bank_overview.dart';
import '../../domain/entities/material.dart';
import '../../domain/entities/question_difficulty.dart';
import '../../domain/services/import_models.dart';
import '../../domain/services/prompt_templates.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';
import '../question_banks/bank_study_screen.dart';
import '../subjects/new_subject_screen.dart';

String manualContentTypeLabel(
  BuildContext context,
  AppLocalizations l10n,
  PromptContentType type,
) {
  switch (type) {
    case PromptContentType.multipleChoice:
      return l10n.aiTypeMultipleChoice;
    case PromptContentType.trueFalse:
      return l10n.aiTypeTrueFalse;
    case PromptContentType.fillBlank:
      return l10n.aiTypeFillBlank;
    case PromptContentType.questionAnswer:
      return l10n.aiTypeQuestionAnswer;
    case PromptContentType.englishTerminology:
      return l10n.promptTypeEnglishTerminology;
    case PromptContentType.definitions:
      return l10n.aiTypeDefinitions;
    case PromptContentType.understandingAnalysis:
      return l10n.aiTypeUnderstanding;
    case PromptContentType.flashcards:
      return l10n.aiTypeFlashcards;
  }
}

/// Manual JSON step 1: choose only the question type. No AI source selection
/// or AI generation settings appear in this workflow.
class ManualJsonTypeScreen extends StatelessWidget {
  const ManualJsonTypeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    return AppPage(
      children: <Widget>[
        AppHeader(title: l10n.manualJsonTypeTitle),
        Text(
          l10n.manualJsonTypeIntro,
          style: TextStyle(color: palette.sub, fontSize: 13, height: 1.5),
        ),
        const SizedBox(height: 16),
        for (int i = 0; i < PromptContentType.values.length; i++)
          Reveal(
            order: i,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AppCard(
                key: ValueKey<String>(
                  'manual-type-${PromptContentType.values[i].name}',
                ),
                onTap: () => Navigator.of(context).push<void>(
                  AppPageRoute<void>(
                    builder: (_) => ManualJsonScreen(
                      contentType: PromptContentType.values[i],
                    ),
                  ),
                ),
                child: Row(
                  children: <Widget>[
                    Icon(
                      _typeIcon(PromptContentType.values[i]),
                      color: palette.primary,
                      size: 21,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        manualContentTypeLabel(
                          context,
                          l10n,
                          PromptContentType.values[i],
                        ),
                        style: TextStyle(
                          color: palette.text,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          height: 1.4,
                        ),
                      ),
                    ),
                    Icon(
                      Directionality.of(context) == TextDirection.rtl
                          ? LucideIcons.chevronLeft
                          : LucideIcons.chevronRight,
                      color: palette.sub,
                      size: 18,
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  IconData _typeIcon(PromptContentType type) {
    switch (type) {
      case PromptContentType.multipleChoice:
        return LucideIcons.listChecks;
      case PromptContentType.trueFalse:
        return LucideIcons.toggleLeft;
      case PromptContentType.fillBlank:
        return LucideIcons.textCursorInput;
      case PromptContentType.questionAnswer:
        return LucideIcons.messagesSquare;
      case PromptContentType.englishTerminology:
        return LucideIcons.languages;
      case PromptContentType.definitions:
        return LucideIcons.bookA;
      case PromptContentType.understandingAnalysis:
        return LucideIcons.brain;
      case PromptContentType.flashcards:
        return LucideIcons.layers;
    }
  }
}

/// Manual JSON step 2: real prompt + copy + JSON paste/validate/preview/import.
class ManualJsonScreen extends ConsumerStatefulWidget {
  const ManualJsonScreen({
    super.key,
    required this.contentType,
    this.existingBankId,
    this.existingBankTitle,
    this.initialMaterialId,
  });

  final PromptContentType contentType;
  final int? existingBankId;
  final String? existingBankTitle;
  final int? initialMaterialId;

  @override
  ConsumerState<ManualJsonScreen> createState() => _ManualJsonScreenState();
}

class _ManualJsonScreenState extends ConsumerState<ManualJsonScreen> {
  final TextEditingController _json = TextEditingController();
  final TextEditingController _bankName = TextEditingController();
  ImportPreview? _preview;
  ImportReport? _report;
  String? _validatedRaw;
  String? _error;
  bool _committing = false;
  int? _materialId;

  @override
  void initState() {
    super.initState();
    _materialId = widget.initialMaterialId;
  }

  @override
  void dispose() {
    _json.dispose();
    _bankName.dispose();
    super.dispose();
  }

  bool get _busy => _committing;

  /// The existing importer only accepts KQ2 and legacy multiple-choice
  /// payloads. Other content types keep their real prompts for external use,
  /// but cannot be silently converted into MCQ banks.
  bool get _supportsManualImport =>
      widget.contentType == PromptContentType.multipleChoice;

  String _prompt() {
    return const PromptTemplateLibrary().buildExternalPrompt(
      contentType: widget.contentType,
      questionCount: 20,
      outputLanguage: 'source',
      difficulty: QuestionDifficulty.medium,
    );
  }

  void _onJsonChanged(String value) {
    if (_preview != null ||
        _report != null ||
        _error != null ||
        _validatedRaw != null) {
      setState(() {
        _preview = null;
        _report = null;
        _validatedRaw = null;
        _error = null;
      });
    }
  }

  Future<void> _copyPrompt() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    await Clipboard.setData(ClipboardData(text: _prompt()));
    if (!mounted) return;
    showAppSnack(context, l10n.promptCopied);
  }

  Future<void> _paste() async {
    if (_busy) return;
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ClipboardData? data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    final String? text = data?.text;
    if (text == null || text.trim().isEmpty) {
      showAppSnack(context, l10n.importPasteEmpty);
      return;
    }
    _json.text = text;
    _onJsonChanged(text);
  }

  void _clear() {
    if (_busy) return;
    _json.clear();
    setState(() {
      _preview = null;
      _report = null;
      _validatedRaw = null;
      _error = null;
    });
  }

  void _validate() {
    if (_busy) return;
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (!_supportsManualImport) {
      setState(() => _error = l10n.manualJsonOnlyMultipleChoice);
      return;
    }
    final String raw = _json.text;
    if (raw.trim().isEmpty) {
      setState(() => _error = l10n.importPasteEmpty);
      return;
    }
    final ImportPreview preview = ref.read(importParserProvider).parse(raw);
    setState(() {
      _preview = preview;
      _validatedRaw = raw;
      _report = null;
      _error = null;
      if (preview.title.trim().isNotEmpty && _bankName.text.trim().isEmpty) {
        _bankName.text = preview.title.trim();
      }
    });
  }

  Future<void> _commit() async {
    if (_busy) return;
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (!_supportsManualImport) {
      setState(() => _error = l10n.manualJsonOnlyMultipleChoice);
      return;
    }
    final ImportPreview? preview = _preview;
    if (preview == null || !preview.canImport || _validatedRaw != _json.text) {
      setState(() => _error = l10n.importCannotImport);
      return;
    }
    if (widget.existingBankId == null && _materialId == null) {
      setState(() => _error = l10n.manualJsonSubjectRequired);
      return;
    }
    final AiQuestionType type =
        PromptTemplateLibrary.aiQuestionTypeFor(widget.contentType);
    final String resourceKind =
        widget.contentType == PromptContentType.flashcards
            ? 'flashcards'
            : 'questions';
    final List<BankOverview> banks =
        ref.read(banksControllerProvider).value ?? const <BankOverview>[];
    int? targetBankId = widget.existingBankId;
    if (targetBankId == null) {
      for (final BankOverview bank in banks) {
        if (bank.materialId == _materialId &&
            bank.questionType == type &&
            bank.resourceKind == resourceKind) {
          targetBankId = bank.bankId;
          break;
        }
      }
    } else {
      BankOverview? existing;
      for (final BankOverview bank in banks) {
        if (bank.bankId == targetBankId) {
          existing = bank;
          break;
        }
      }
      if (existing != null &&
          (existing.questionType != type ||
              existing.resourceKind != resourceKind)) {
        setState(() => _error = l10n.manualJsonDestinationTypeMismatch);
        return;
      }
    }
    String? newBankTitle;
    if (targetBankId == null) {
      final String title = _bankName.text.trim();
      if (title.isEmpty) {
        setState(() => _error = l10n.importBankNameRequired);
        return;
      }
      newBankTitle = title;
    }
    setState(() {
      _committing = true;
      _error = null;
    });
    try {
      final ImportReport report = await ref.read(importServiceProvider).commit(
            preview,
            existingBankId: targetBankId,
            newBankTitle: newBankTitle,
            materialId: targetBankId == null ? _materialId : null,
            questionType: type,
            resourceKind: resourceKind,
          );
      if (!mounted) return;
      ref.invalidateLibraryCaches();
      setState(() {
        _report = report;
        _preview = null;
        _validatedRaw = null;
        _committing = false;
      });
      showAppSnack(context, l10n.importSuccessTitle);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _committing = false;
        _error = l10n.importFailedBody;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    final AsyncValue<List<MaterialOverview>> materials =
        ref.watch(materialsProvider);
    final ImportPreview? preview = _preview;
    final bool canImport = !_busy &&
        preview != null &&
        preview.canImport &&
        _validatedRaw == _json.text;
    final Widget? bottom =
        preview != null && _report == null && preview.canImport
            ? AppButton(
                _committing ? l10n.importImporting : l10n.importImport,
                key: const ValueKey<String>('manual-json-import'),
                onPressed: canImport ? _commit : null,
              )
            : null;

    return AppPage(
      bottom: bottom,
      children: <Widget>[
        AppHeader(title: l10n.manualJsonTitle),
        Text(
          manualContentTypeLabel(context, l10n, widget.contentType),
          style: TextStyle(
            color: palette.primary,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
        if (!_supportsManualImport) ...<Widget>[
          const SizedBox(height: 10),
          AppCard(
            key: const ValueKey<String>('manual-json-type-notice'),
            color: palette.tint(const Color(0xFFB45309)),
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Icon(
                  LucideIcons.info,
                  color: Color(0xFFB45309),
                  size: 18,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.manualJsonOnlyMultipleChoice,
                    style: TextStyle(
                      color: palette.text,
                      fontSize: 12,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        if (_report != null) ...<Widget>[
          _ManualReportCard(
            report: _report!,
            onOpen: () {
              Navigator.of(context).pushReplacement<void, void>(
                AppPageRoute<void>(
                  builder: (_) => BankStudyScreen(
                    bankId: _report!.bankId,
                    bankTitle: _report!.bankTitle,
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 12),
        ],
        AppSectionTitle(l10n.manualJsonPromptTitle),
        Text(
          l10n.promptNote,
          style: TextStyle(color: palette.sub, fontSize: 12, height: 1.5),
        ),
        const SizedBox(height: 8),
        AppCard(
          color: palette.soft,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: SelectableText(
              _prompt(),
              key: const ValueKey<String>('manual-json-prompt'),
              style: TextStyle(
                color: palette.text,
                fontSize: 12,
                height: 1.5,
                fontFamily: 'monospace',
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        AppButton(
          l10n.promptCopy,
          key: const ValueKey<String>('manual-json-copy'),
          color: palette.soft,
          foregroundColor: palette.primary,
          onPressed: _busy ? null : _copyPrompt,
        ),
        AppSectionTitle(l10n.manualJsonJsonTitle),
        TextField(
          key: const ValueKey<String>('manual-json-input'),
          controller: _json,
          readOnly: _busy,
          minLines: 8,
          maxLines: 14,
          keyboardType: TextInputType.multiline,
          onChanged: _onJsonChanged,
          style: TextStyle(
            fontFamily: 'monospace',
            fontSize: 13,
            color: palette.text,
          ),
          decoration: InputDecoration(
            hintText: l10n.importHint,
            hintStyle: TextStyle(color: palette.sub),
            filled: true,
            fillColor: palette.soft,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none,
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: palette.primary, width: 2),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: <Widget>[
            Expanded(
              child: AppButton(
                l10n.importPaste,
                color: palette.soft,
                foregroundColor: palette.primary,
                onPressed: _busy ? null : _paste,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: AppButton(
                l10n.importClear,
                color: palette.soft,
                foregroundColor: palette.text,
                onPressed: _busy ? null : _clear,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        AppButton(
          l10n.importValidate,
          key: const ValueKey<String>('manual-json-validate'),
          onPressed: _busy || !_supportsManualImport ? null : _validate,
        ),
        if (_error != null) ...<Widget>[
          const SizedBox(height: 12),
          AppCard(
            color: palette.tint(palette.danger),
            padding: const EdgeInsets.all(14),
            child: Text(
              _error!,
              style: TextStyle(
                color: palette.danger,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
        if (preview != null) ...<Widget>[
          const SizedBox(height: 12),
          AppCard(
            color: palette.tint(
              preview.canImport ? palette.primary : palette.danger,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  l10n.importSummary(
                    preview.validCount,
                    preview.invalidCount,
                    preview.duplicateCount,
                  ),
                  style: TextStyle(
                    color: palette.text,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                if (preview.issues.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 8),
                  for (final ImportIssue issue in preview.issues.take(8))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        _issueText(l10n, issue),
                        style: TextStyle(
                          color: issue.isError ? palette.danger : palette.sub,
                          fontSize: 12,
                          height: 1.4,
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ),
          if (preview.canImport) ...<Widget>[
            if (widget.existingBankId == null) ...<Widget>[
              const SizedBox(height: 12),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      l10n.importDestinationTitle,
                      style: TextStyle(
                        color: palette.text,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 10),
                    ...materials.when(
                      loading: () => const <Widget>[
                        LinearProgressIndicator(minHeight: 2),
                      ],
                      error: (Object error, StackTrace stack) => <Widget>[
                        Text(
                          l10n.errorUnexpected,
                          style: TextStyle(color: palette.danger),
                        ),
                      ],
                      data: (List<MaterialOverview> all) {
                        final List<MaterialOverview> available = all
                            .where(
                              (MaterialOverview item) =>
                                  item.material.id != null,
                            )
                            .toList(growable: false);
                        if (available.isEmpty) {
                          return <Widget>[
                            Text(
                              l10n.manualJsonNoSubjects,
                              style:
                                  TextStyle(color: palette.sub, fontSize: 13),
                            ),
                            const SizedBox(height: 8),
                            AppButton(
                              l10n.v2NewSubject,
                              color: palette.soft,
                              foregroundColor: palette.primary,
                              onPressed: () async {
                                await Navigator.of(context).push<void>(
                                  AppPageRoute<void>(
                                    builder: (_) => const NewSubjectScreen(),
                                  ),
                                );
                                if (mounted) ref.invalidate(materialsProvider);
                              },
                            ),
                          ];
                        }
                        return <Widget>[
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              color: palette.surface,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: DropdownButton<int>(
                              key: const ValueKey<String>(
                                'manual-json-subject',
                              ),
                              isExpanded: true,
                              value: available.any(
                                (MaterialOverview item) =>
                                    item.material.id == _materialId,
                              )
                                  ? _materialId
                                  : null,
                              hint: Text(l10n.manualJsonSelectSubject),
                              underline: const SizedBox.shrink(),
                              dropdownColor: palette.surface,
                              style: TextStyle(color: palette.text),
                              items: <DropdownMenuItem<int>>[
                                for (final MaterialOverview item in available)
                                  DropdownMenuItem<int>(
                                    value: item.material.id,
                                    child: Text(
                                      item.material.title,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                              ],
                              onChanged: _busy
                                  ? null
                                  : (int? value) =>
                                      setState(() => _materialId = value),
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            key:
                                const ValueKey<String>('manual-json-bank-name'),
                            controller: _bankName,
                            enabled: !_busy,
                            onChanged: (_) => setState(() {}),
                            decoration: InputDecoration(
                              labelText: l10n.importBankNameLabel,
                              filled: true,
                              fillColor: palette.soft,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ];
                      },
                    ),
                  ],
                ),
              ),
            ] else ...<Widget>[
              const SizedBox(height: 8),
              Text(
                widget.existingBankTitle ?? '',
                style: TextStyle(
                  color: palette.text,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
            const SizedBox(height: 8),
            AppSectionTitle(l10n.importQuestionsPreview),
            for (int i = 0; i < preview.validQuestions.length; i++)
              _ManualQuestionPreview(
                key: ValueKey<String>('manual-json-preview-$i'),
                question: preview.validQuestions[i],
              ),
          ],
        ],
      ],
    );
  }

  String _issueText(AppLocalizations l10n, ImportIssue issue) {
    final String prefix = issue.questionIndex == null
        ? l10n.importIssuePayload
        : l10n.importIssueQuestion(issue.questionIndex!);
    final String detail;
    switch (issue.code) {
      case ImportIssueCode.emptyInput:
        detail = l10n.importIssueEmptyInput;
      case ImportIssueCode.syntax:
        detail = l10n.importIssueSyntax;
      case ImportIssueCode.notAnObject:
        detail = l10n.importIssueNotAnObject;
      case ImportIssueCode.formatId:
        detail = l10n.importIssueFormatId(issue.detail);
      case ImportIssueCode.unsupportedLanguage:
        detail = l10n.importIssueUnsupportedLanguage(issue.detail);
      case ImportIssueCode.invalidField:
        detail = l10n.importIssueInvalidField(issue.detail);
      case ImportIssueCode.missingTitle:
        detail = l10n.importIssueMissingTitle;
      case ImportIssueCode.noQuestions:
        detail = l10n.importIssueNoQuestions;
      case ImportIssueCode.questionNotObject:
        detail = l10n.importIssueQuestionNotObject;
      case ImportIssueCode.missingQuestionId:
        detail = l10n.importIssueMissingQuestionId;
      case ImportIssueCode.missingQuestionText:
        detail = l10n.importIssueMissingQuestionText;
      case ImportIssueCode.tooFewOptions:
        detail = l10n.importIssueTooFewOptions;
      case ImportIssueCode.emptyOption:
        detail = l10n.importIssueEmptyOption;
      case ImportIssueCode.duplicateOption:
        detail = l10n.importIssueDuplicateOption(issue.detail);
      case ImportIssueCode.badCorrectIndex:
        detail = l10n.importIssueBadCorrectIndex;
      case ImportIssueCode.badCorrectAnswer:
        detail = l10n.importIssueBadCorrectAnswer;
      case ImportIssueCode.missingExplanation:
        detail = l10n.importIssueMissingExplanation;
      case ImportIssueCode.badDifficulty:
        detail = l10n.importIssueBadDifficulty(issue.detail);
      case ImportIssueCode.duplicateId:
        detail = l10n.importIssueDuplicateId(issue.detail);
      case ImportIssueCode.limitExceeded:
        detail = l10n.importIssueLimitExceeded(issue.detail);
    }
    return '$prefix: $detail';
  }
}

class _ManualQuestionPreview extends StatelessWidget {
  const _ManualQuestionPreview({super.key, required this.question});

  final ParsedQuestion question;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            BidiText(
              question.text,
              style: TextStyle(
                color: palette.text,
                fontWeight: FontWeight.w600,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 6),
            for (int i = 0; i < question.options.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text(
                  '${i == question.correctAnswerIndex ? '✓' : '•'} ${question.options[i]}',
                  style: TextStyle(
                    color: i == question.correctAnswerIndex
                        ? palette.success
                        : palette.sub,
                    fontSize: 13,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ManualReportCard extends StatelessWidget {
  const _ManualReportCard({required this.report, required this.onOpen});

  final ImportReport report;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    return AppCard(
      color: palette.tint(palette.success),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(LucideIcons.circleCheck, color: palette.success),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.importSuccessTitle,
                  style: TextStyle(
                    color: palette.text,
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            l10n.importSuccessBody(
              report.bankTitle,
              report.inserted,
              report.updated,
              report.skipped,
            ),
            style: TextStyle(color: palette.sub, fontSize: 13, height: 1.5),
          ),
          const SizedBox(height: 12),
          AppButton(l10n.manualJsonOpenBank, onPressed: onOpen),
        ],
      ),
    );
  }
}
