import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_page.dart';
import '../../core/widgets/app_section.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/dialogs.dart';
import '../../domain/entities/question_difficulty.dart';
import '../../domain/services/import_examples.dart';
import '../../domain/services/prompt_templates.dart';
import '../../l10n/app_localizations.dart';

/// Builds the complete external prompt for the selected content type and
/// settings from the same [PromptTemplateLibrary] used by internal Gemini
/// generation.
class PromptScreen extends StatefulWidget {
  const PromptScreen({super.key});

  @override
  State<PromptScreen> createState() => _PromptScreenState();
}

class _PromptScreenState extends State<PromptScreen> {
  final TextEditingController _count = TextEditingController(text: '20');
  final TextEditingController _sourceText = TextEditingController();
  final TextEditingController _lectureTitle = TextEditingController();
  PromptContentType _contentType = PromptContentType.multipleChoice;
  QuestionDifficulty _difficulty = QuestionDifficulty.medium;
  String _outputLanguage = 'en';

  @override
  void dispose() {
    _count.dispose();
    _sourceText.dispose();
    _lectureTitle.dispose();
    super.dispose();
  }

  int get _questionCount {
    final int parsed = int.tryParse(_count.text.trim()) ?? 20;
    return parsed.clamp(
      AppConstants.aiMinQuestionCount,
      AppConstants.aiMaxQuestionCount,
    );
  }

  String _buildPrompt() {
    return const PromptTemplateLibrary().buildExternalPrompt(
      contentType: _contentType,
      questionCount: _questionCount,
      outputLanguage: _outputLanguage,
      difficulty: _difficulty,
      lectureTitle: _lectureTitle.text,
      sourceText: _sourceText.text,
      sourceKind: 'text',
      sourceLanguage: 'ar',
      targetLanguage: 'en',
    );
  }

  String _typeLabel(AppLocalizations l10n, PromptContentType type) {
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

  String _difficultyLabel(
      AppLocalizations l10n, QuestionDifficulty difficulty) {
    switch (difficulty) {
      case QuestionDifficulty.easy:
        return l10n.difficultyEasy;
      case QuestionDifficulty.medium:
        return l10n.difficultyMedium;
      case QuestionDifficulty.hard:
        return l10n.difficultyHard;
      case QuestionDifficulty.unspecified:
        return l10n.difficultyMedium;
    }
  }

  Widget _dropdownSurface({required Widget child}) {
    final AppPalette palette = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    final String prompt = _buildPrompt();
    final bool isMcq = _contentType == PromptContentType.multipleChoice;

    return AppPage(
      children: <Widget>[
        AppHeader(title: l10n.promptTitle),
        const SizedBox(height: 12),
        Text(
          l10n.promptIntro,
          style: TextStyle(color: palette.sub, fontSize: 14, height: 1.5),
        ),
        const SizedBox(height: 12),
        Text(
          l10n.promptNote,
          style: TextStyle(color: palette.sub, fontSize: 13, height: 1.5),
        ),
        AppSectionTitle(l10n.aiQuestionType),
        _dropdownSurface(
          child: DropdownButton<PromptContentType>(
            key: const ValueKey<String>('prompt-type'),
            isExpanded: true,
            value: _contentType,
            underline: const SizedBox.shrink(),
            dropdownColor: palette.surface,
            style: TextStyle(color: palette.text, fontSize: 14),
            onChanged: (PromptContentType? value) {
              if (value != null) setState(() => _contentType = value);
            },
            items: <DropdownMenuItem<PromptContentType>>[
              for (final PromptContentType item in PromptContentType.values)
                DropdownMenuItem<PromptContentType>(
                  value: item,
                  child: Text(_typeLabel(l10n, item)),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        AppSectionTitle(l10n.aiQuestionCount),
        AppTextField(
          l10n.aiQuestionCount,
          key: const ValueKey<String>('prompt-count'),
          controller: _count,
          keyboardType: TextInputType.number,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        AppSectionTitle(l10n.aiDifficulty),
        _dropdownSurface(
          child: DropdownButton<QuestionDifficulty>(
            key: const ValueKey<String>('prompt-difficulty'),
            isExpanded: true,
            value: _difficulty,
            underline: const SizedBox.shrink(),
            dropdownColor: palette.surface,
            style: TextStyle(color: palette.text, fontSize: 14),
            onChanged: (QuestionDifficulty? value) {
              if (value != null) setState(() => _difficulty = value);
            },
            items: <DropdownMenuItem<QuestionDifficulty>>[
              for (final QuestionDifficulty item in const <QuestionDifficulty>[
                QuestionDifficulty.easy,
                QuestionDifficulty.medium,
                QuestionDifficulty.hard,
              ])
                DropdownMenuItem<QuestionDifficulty>(
                  value: item,
                  child: Text(_difficultyLabel(l10n, item)),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        AppSectionTitle(l10n.aiOutputLanguage),
        _dropdownSurface(
          child: DropdownButton<String>(
            key: const ValueKey<String>('prompt-language'),
            isExpanded: true,
            value: _outputLanguage,
            underline: const SizedBox.shrink(),
            dropdownColor: palette.surface,
            style: TextStyle(color: palette.text, fontSize: 14),
            onChanged: (String? value) {
              if (value != null) setState(() => _outputLanguage = value);
            },
            items: <DropdownMenuItem<String>>[
              DropdownMenuItem<String>(
                value: 'ar',
                child: Text(l10n.settingsLanguageArabic),
              ),
              DropdownMenuItem<String>(
                value: 'en',
                child: Text(l10n.settingsLanguageEnglish),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        AppSectionTitle(l10n.aiStudySource),
        AppTextField(
          l10n.aiPasteContent,
          key: const ValueKey<String>('prompt-source-content'),
          controller: _sourceText,
          lines: 4,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        AppSectionTitle(l10n.aiLectureTitle),
        AppTextField(
          l10n.aiLectureTitleHint,
          key: const ValueKey<String>('prompt-lecture-title'),
          controller: _lectureTitle,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 16),
        AppButton(l10n.promptCopy, onPressed: () => _copy(context)),
        const SizedBox(height: 12),
        if (isMcq) ...<Widget>[
          AppSectionTitle(l10n.promptFormatTitle),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  l10n.promptFormatIntro,
                  style: TextStyle(color: palette.sub, fontSize: 13),
                ),
                const SizedBox(height: 12),
                _FieldRow(keyLabel: 'f', description: l10n.promptFieldF),
                _FieldRow(keyLabel: 'n', description: l10n.promptFieldN),
                _FieldRow(keyLabel: 'l', description: l10n.promptFieldL),
                _FieldRow(keyLabel: 'q', description: l10n.promptFieldQ),
                _FieldRow(keyLabel: 'i', description: l10n.promptFieldI),
                _FieldRow(keyLabel: 't', description: l10n.promptFieldT),
                _FieldRow(keyLabel: 'o', description: l10n.promptFieldO),
                _FieldRow(keyLabel: 'a', description: l10n.promptFieldA),
                _FieldRow(keyLabel: 'e', description: l10n.promptFieldE),
                const SizedBox(height: 14),
                Text(
                  l10n.promptExampleTitle,
                  style: TextStyle(
                    color: palette.sub,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 8),
                _CodeBlock(text: kq2ImportExample.trim()),
              ],
            ),
          ),
        ] else ...<Widget>[
          AppSectionTitle(l10n.promptJsonOutputTitle),
          Text(
            l10n.promptJsonOutputIntro,
            style: TextStyle(color: palette.sub, fontSize: 13),
          ),
          const SizedBox(height: 8),
          AppCard(
            child: _CodeBlock(
              text: PromptTemplateLibrary.exampleFor(
                _contentType,
                manualImportKq2: false,
              ),
            ),
          ),
        ],
        AppSectionTitle(l10n.promptFullPromptTitle),
        AppCard(
          child: _CodeBlock(text: prompt),
        ),
      ],
    );
  }

  Future<void> _copy(BuildContext context) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String prompt = _buildPrompt();
    await Clipboard.setData(ClipboardData(text: prompt));
    if (!context.mounted) return;
    showAppSnack(context, l10n.promptCopied);
  }
}

class _FieldRow extends StatelessWidget {
  const _FieldRow({required this.keyLabel, required this.description});

  final String keyLabel;
  final String description;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 34,
            padding: const EdgeInsets.symmetric(vertical: 4),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: palette.tint(palette.primary),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                keyLabel,
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontWeight: FontWeight.w700,
                  color: palette.primary,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(
                description,
                style: TextStyle(
                  color: palette.text,
                  fontSize: 14,
                  height: 1.4,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A monospace block for JSON and machine-readable prompt text. Its content is
/// forced LTR even in the Arabic RTL interface.
class _CodeBlock extends StatelessWidget {
  const _CodeBlock({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.soft,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: SelectableText(
          text,
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.left,
          style: TextStyle(
            fontFamily: 'monospace',
            fontSize: 12.5,
            height: 1.55,
            color: palette.text,
          ),
        ),
      ),
    );
  }
}
