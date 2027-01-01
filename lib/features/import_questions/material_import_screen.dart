import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_page.dart';
import '../../core/widgets/app_section.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/bidi_text.dart';
import '../../core/widgets/dialogs.dart';
import '../../data/services/ai_service.dart';
import '../../data/services/material_import_service.dart';
import '../../domain/entities/ai_config.dart';
import '../../domain/entities/ai_question_type.dart';
import '../../domain/entities/material.dart';
import '../../domain/entities/question_bank.dart';
import '../../domain/services/material_import.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/app_page_route.dart';
import '../question_banks/bank_routing.dart';
import '../subjects/subject_source_actions.dart';
import 'import_screen.dart';

/// Dedicated entry screen for importing questions from a material. It clearly
/// separates the AI-assisted page-by-page path from manual JSON import.
class MaterialImportScreen extends ConsumerStatefulWidget {
  const MaterialImportScreen({super.key, this.initialMaterialId});

  final int? initialMaterialId;

  @override
  ConsumerState<MaterialImportScreen> createState() =>
      _MaterialImportScreenState();
}

class _MaterialImportScreenState extends ConsumerState<MaterialImportScreen> {
  int? _materialId;

  @override
  void initState() {
    super.initState();
    _materialId = widget.initialMaterialId;
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    final List<MaterialOverview> materials =
        ref.watch(materialsProvider).value ?? const <MaterialOverview>[];
    MaterialOverview? selected;
    for (final MaterialOverview item in materials) {
      if (item.material.id == _materialId) selected = item;
    }
    if (_materialId == null && materials.isNotEmpty) {
      selected = materials.first;
    }
    final bool hasUsableSource = selected != null &&
        (selected.sourceCount > 0 ||
            selected.material.sourceText.trim().isNotEmpty ||
            selected.material.sourceKind == 'pdf');
    return AppPage(
      children: <Widget>[
        AppHeader(title: l10n.materialImportTitle),
        Text(
          l10n.materialImportIntro,
          style: TextStyle(color: palette.sub, fontSize: 14, height: 1.5),
        ),
        const SizedBox(height: 14),
        if (materials.isEmpty)
          AppCard(child: Text(l10n.materialImportNoMaterials))
        else ...<Widget>[
          Text(
            l10n.materialImportChooseMaterial,
            style: TextStyle(
              color: palette.sub,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(16),
            ),
            child: DropdownButton<int>(
              key: const ValueKey<String>('material-import-material'),
              isExpanded: true,
              value: selected?.material.id,
              underline: const SizedBox.shrink(),
              dropdownColor: palette.surface,
              items: <DropdownMenuItem<int>>[
                for (final MaterialOverview item in materials)
                  if (item.material.id != null)
                    DropdownMenuItem<int>(
                      value: item.material.id,
                      child: Text(item.material.title),
                    ),
              ],
              onChanged: (int? value) => setState(() => _materialId = value),
            ),
          ),
          const SizedBox(height: 14),
          AppCard(
            padding: const EdgeInsets.all(4),
            child: Column(
              children: <Widget>[
                AppActionRow(
                  icon: LucideIcons.sparkles,
                  title: l10n.materialImportAiTitle,
                  subtitle: l10n.materialImportAiSubtitle,
                  onTap: selected == null
                      ? null
                      : () => Navigator.of(context).push<void>(
                            AppPageRoute<void>(
                              builder: (_) => MaterialAiImportScreen(
                                material: selected!.material,
                              ),
                            ),
                          ),
                ),
                if (!hasUsableSource)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: Text(
                      l10n.materialImportAddSource,
                      style: TextStyle(color: palette.danger, fontSize: 12),
                    ),
                  ),
                AppActionRow(
                  icon: LucideIcons.braces,
                  title: l10n.materialImportManualTitle,
                  subtitle: l10n.materialImportManualSubtitle,
                  onTap: () => Navigator.of(context).push<void>(
                    AppPageRoute<void>(builder: (_) => const ImportScreen()),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// AI-assisted page-by-page importer for one selected material/source.
class MaterialAiImportScreen extends ConsumerStatefulWidget {
  const MaterialAiImportScreen({super.key, required this.material});

  final StudyMaterial material;

  @override
  ConsumerState<MaterialAiImportScreen> createState() =>
      _MaterialAiImportScreenState();
}

class _MaterialAiImportScreenState
    extends ConsumerState<MaterialAiImportScreen> {
  final TextEditingController _count = TextEditingController(text: '10');
  final TextEditingController _bankName = TextEditingController();
  AiQuestionType _type = AiQuestionType.multipleChoice;
  int _sourceIndex = 0;
  bool _generating = false;
  bool _saving = false;
  int _currentPage = 0;
  int _totalPages = 0;
  String? _error;
  MaterialImportResult? _result;
  MaterialImportCancellation? _cancellation;
  AiQuestionType? _generatedType;

  @override
  void initState() {
    super.initState();
    _bankName.text = widget.material.title;
  }

  @override
  void dispose() {
    _count.dispose();
    _bankName.dispose();
    super.dispose();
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

  Future<void> _generate() async {
    if (_generating || _saving) return;
    final AppLocalizations l10n = AppLocalizations.of(context);
    final int materialId = widget.material.id ?? 0;
    final List<SubjectSource> sources =
        ref.read(sourcesProvider(materialId)).value ?? const <SubjectSource>[];
    final SubjectSource? source =
        sources.isEmpty ? null : sources[_sourceIndex];
    if (source != null && source.isPdf) {
      final String path = source.filePath.trim();
      if (path.isNotEmpty && File(path).existsSync()) {
        try {
          triggerSourceTextExtraction(
            context,
            source,
            File(path).readAsBytesSync(),
          );
        } catch (_) {
          // The PDF fallback is still available when reading fails.
        }
      }
    }
    final int count = (int.tryParse(_count.text.trim()) ?? 10).clamp(1, 50);
    final MaterialImportCancellation cancellation =
        MaterialImportCancellation();
    setState(() {
      _generating = true;
      _error = null;
      _result = null;
      _generatedType = null;
      _cancellation = cancellation;
      _currentPage = 0;
      _totalPages = 0;
    });
    try {
      final AiConfig config = await ref.read(aiConfigProvider.future);
      final String? key = await ref
          .read(aiSettingsRepositoryProvider)
          .readApiKey(config.provider);
      if (key == null || key.trim().isEmpty) {
        if (!mounted) return;
        setState(() {
          _generating = false;
          _cancellation = null;
          _error = l10n.materialAiMissingKey;
        });
        return;
      }
      final MaterialImportResult result =
          await ref.read(materialImportServiceProvider).generate(
                material: widget.material,
                source: source,
                config: config,
                apiKey: key,
                questionType: _type,
                totalCount: count,
                cancellation: cancellation,
                onProgress: (int current, int total) {
                  if (!mounted) return;
                  setState(() {
                    _currentPage = current;
                    _totalPages = total;
                  });
                },
              );
      if (!mounted) return;
      setState(() {
        _result = result;
        _generatedType = result.questionType ?? _type;
        _generating = false;
        _cancellation = null;
        if (result.cancelled) {
          _error = l10n.materialAiStopped;
        } else if (result.fatalErrorCode.isNotEmpty) {
          _error = result.fatalErrorCode == 'dailyQuota'
              ? l10n.aiErrorDailyQuota
              : '${l10n.materialAiFailed}: ${result.fatalErrorCode}';
        } else {
          _error = null;
        }
      });
    } on MaterialImportException catch (error) {
      if (!mounted) return;
      setState(() {
        _generating = false;
        _cancellation = null;
        _error = error.code == 'sourceFileMissing'
            ? l10n.materialAiNoSource
            : l10n.materialAiNoSource;
      });
    } on AiException catch (error) {
      if (!mounted) return;
      setState(() {
        _generating = false;
        _cancellation = null;
        _error = '${l10n.materialAiFailed}: ${error.code}';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _generating = false;
        _cancellation = null;
        _error = l10n.materialAiFailed;
      });
    }
  }

  Future<void> _save() async {
    if (_saving || _generating) return;
    final AppLocalizations l10n = AppLocalizations.of(context);
    final MaterialImportResult? result = _result;
    final int? materialId = widget.material.id;
    if (result == null || result.questions.isEmpty || materialId == null) {
      return;
    }
    final String title = _bankName.text.trim();
    if (title.isEmpty) {
      setState(() => _error = l10n.materialAiBankNameRequired);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final AiQuestionType savedType = _generatedType ?? _type;
      final report = await ref.read(materialImportServiceProvider).save(
            materialId: materialId,
            bankTitle: title,
            questionType: savedType,
            language: 'mixed',
            result: result,
          );
      if (!mounted) return;
      ref.invalidateLibraryCaches();
      final QuestionBank? bank =
          await ref.read(bankRepositoryProvider).getById(report.bankId);
      if (!mounted) return;
      showAppSnack(context, l10n.materialAiSaved(result.questions.length));
      await Navigator.of(context).pushReplacement<void, void>(
        AppPageRoute<void>(
          builder: (_) => bankDestinationForDetails(
            bankId: report.bankId,
            title: bank?.title ?? report.bankTitle,
            resourceKind: bank?.resourceKind ?? 'questions',
            questionType: bank?.questionType ?? _generatedType ?? _type,
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = l10n.materialAiFailed;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    final int materialId = widget.material.id ?? 0;
    final List<SubjectSource> sources =
        ref.watch(sourcesProvider(materialId)).value ?? const <SubjectSource>[];
    if (_sourceIndex >= sources.length && sources.isNotEmpty) {
      _sourceIndex = 0;
    }
    final MaterialImportResult? result = _result;
    final List<MaterialImportQuestion> questions =
        result?.questions ?? const <MaterialImportQuestion>[];
    return AppPage(
      children: <Widget>[
        AppHeader(title: l10n.materialAiTitle),
        Text(
          widget.material.title,
          style: TextStyle(
            color: palette.text,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 12),
        if (sources.isNotEmpty) ...<Widget>[
          Text(
            l10n.materialAiSourceLabel,
            style: TextStyle(color: palette.sub, fontSize: 12),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(16),
            ),
            child: DropdownButton<int>(
              isExpanded: true,
              value: _sourceIndex,
              underline: const SizedBox.shrink(),
              dropdownColor: palette.surface,
              items: <DropdownMenuItem<int>>[
                for (int i = 0; i < sources.length; i++)
                  DropdownMenuItem<int>(
                    value: i,
                    child: Text(
                      sources[i].title.isEmpty
                          ? l10n.materialAiSourceLabel
                          : sources[i].title,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: _generating || _saving
                  ? null
                  : (int? value) {
                      if (value != null) setState(() => _sourceIndex = value);
                    },
            ),
          ),
          const SizedBox(height: 12),
        ] else
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              l10n.materialAiNoSource,
              style: TextStyle(color: palette.sub, fontSize: 13),
            ),
          ),
        Text(
          l10n.materialAiQuestionType,
          style: TextStyle(color: palette.sub, fontSize: 12),
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(16),
          ),
          child: DropdownButton<AiQuestionType>(
            key: const ValueKey<String>('material-ai-type'),
            isExpanded: true,
            value: _type,
            underline: const SizedBox.shrink(),
            dropdownColor: palette.surface,
            items: <DropdownMenuItem<AiQuestionType>>[
              for (final AiQuestionType type in AiQuestionType.values)
                DropdownMenuItem<AiQuestionType>(
                  value: type,
                  child: Text(_typeLabel(l10n, type)),
                ),
            ],
            onChanged: _generating || _saving || _result != null
                ? null
                : (AiQuestionType? value) {
                    if (value != null) setState(() => _type = value);
                  },
          ),
        ),
        if (_result != null) ...<Widget>[
          const SizedBox(height: 6),
          Text(
            l10n.materialAiTypeLocked,
            style: TextStyle(color: palette.sub, fontSize: 12),
          ),
        ],
        const SizedBox(height: 12),
        AppTextField(
          l10n.aiQuestionCount,
          controller: _count,
          keyboardType: TextInputType.number,
        ),
        const SizedBox(height: 12),
        if (_generating) ...<Widget>[
          LinearProgressIndicator(color: palette.primary),
          const SizedBox(height: 8),
          Text(
            l10n.materialAiRunning(_currentPage, _totalPages),
            style: TextStyle(color: palette.sub, fontSize: 13),
          ),
          const SizedBox(height: 12),
          AppButton(
            l10n.materialAiStop,
            key: const ValueKey<String>('material-ai-stop'),
            color: palette.danger,
            foregroundColor: palette.onPrimary,
            onPressed:
                _cancellation == null ? null : () => _cancellation!.cancel(),
          ),
        ] else
          AppButton(
            l10n.materialAiStart,
            onPressed: _generate,
          ),
        if (_error != null) ...<Widget>[
          const SizedBox(height: 10),
          Text(_error!, style: TextStyle(color: palette.danger)),
        ],
        if (result != null) ...<Widget>[
          const SizedBox(height: 18),
          AppSectionTitle(l10n.materialAiPagesTitle),
          for (final MaterialImportPageResult page in result.pages)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                page.status == MaterialImportPageStatus.completed
                    ? l10n.materialAiPageCompleted(
                        page.pageNumber,
                        page.questions.length,
                      )
                    : page.status == MaterialImportPageStatus.skipped
                        ? l10n.materialAiPageSkipped(
                            page.pageNumber,
                            page.reason,
                          )
                        : l10n.materialAiPageFailed(
                            page.pageNumber,
                            page.reason,
                          ),
                style: TextStyle(
                  color: page.status == MaterialImportPageStatus.failed
                      ? palette.danger
                      : palette.sub,
                  fontSize: 13,
                ),
              ),
            ),
          if (result.failedPageCount > 0)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                l10n.materialAiIncompleteWarning(result.failedPageCount),
                style: TextStyle(color: palette.danger, fontSize: 13),
              ),
            ),
          const SizedBox(height: 14),
          AppSectionTitle(l10n.materialAiQuestionsTitle),
          if (questions.isEmpty)
            Text(
              l10n.materialAiNoQuestions,
              style: TextStyle(color: palette.danger),
            )
          else ...<Widget>[
            for (final MaterialImportQuestion item in questions)
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    if (item.uncertain)
                      Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: palette.danger.withAlpha(30),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          l10n.materialAiUncertain,
                          style: TextStyle(
                            color: palette.danger,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    BidiText(
                      item.question.question,
                      style: TextStyle(
                        color: palette.text,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    BidiText(
                      item.question.correctAnswer,
                      style: TextStyle(color: palette.primary, fontSize: 13),
                    ),
                    if (item.uncertain) ...<Widget>[
                      const SizedBox(height: 6),
                      Text(
                        l10n.materialAiReviewNote(item.uncertaintyReason),
                        style: TextStyle(color: palette.danger, fontSize: 12),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Text(
                      '${l10n.materialAiSourcePage(item.sourcePage)} · '
                      '${l10n.materialAiSourceQuote(item.sourceQuote)}',
                      style: TextStyle(color: palette.sub, fontSize: 12),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            AppSectionTitle(l10n.materialAiSaveTitle),
            AppTextField(l10n.materialAiBankName, controller: _bankName),
            const SizedBox(height: 10),
            AppButton(
              _saving ? l10n.commonSave : l10n.materialAiSave,
              onPressed: _saving ? null : _save,
            ),
          ],
        ],
        const SizedBox(height: 20),
      ],
    );
  }
}
