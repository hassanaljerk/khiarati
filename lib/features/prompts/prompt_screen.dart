import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_page.dart';
import '../../core/widgets/app_section.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/dialogs.dart';
import '../../domain/entities/question_difficulty.dart';
import '../../domain/services/prompt_templates.dart';
import '../../l10n/app_localizations.dart';

/// Compact prompt library: every question type has its own full prompt built
/// from the same [PromptTemplateLibrary] used by internal Gemini generation.
class PromptScreen extends StatefulWidget {
  const PromptScreen({super.key});

  @override
  State<PromptScreen> createState() => _PromptScreenState();
}

class _PromptScreenState extends State<PromptScreen> {
  final TextEditingController _count = TextEditingController(text: '20');
  final TextEditingController _sourceText = TextEditingController();
  final TextEditingController _lectureTitle = TextEditingController();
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

  String _buildPrompt(PromptContentType type) {
    return const PromptTemplateLibrary().buildExternalPrompt(
      contentType: type,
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

  IconData _typeIcon(PromptContentType type) {
    switch (type) {
      case PromptContentType.multipleChoice:
        return LucideIcons.listChecks;
      case PromptContentType.trueFalse:
        return LucideIcons.circleCheck;
      case PromptContentType.fillBlank:
        return LucideIcons.textCursorInput;
      case PromptContentType.questionAnswer:
        return LucideIcons.messageCircleQuestion;
      case PromptContentType.englishTerminology:
        return LucideIcons.languages;
      case PromptContentType.definitions:
        return LucideIcons.bookOpen;
      case PromptContentType.understandingAnalysis:
        return LucideIcons.lightbulb;
      case PromptContentType.flashcards:
        return LucideIcons.layers;
    }
  }

  String _difficultyLabel(
    AppLocalizations l10n,
    QuestionDifficulty difficulty,
  ) {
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

    return AppPage(
      children: <Widget>[
        AppHeader(title: l10n.promptTitle),
        const SizedBox(height: 12),
        Text(
          l10n.promptIntro,
          style: TextStyle(color: palette.sub, fontSize: 14, height: 1.5),
        ),
        const SizedBox(height: 8),
        Text(
          l10n.promptNote,
          style: TextStyle(color: palette.sub, fontSize: 13, height: 1.5),
        ),
        AppSectionTitle(l10n.promptLibraryTitle),
        Text(
          l10n.promptLibraryHint,
          style: TextStyle(color: palette.sub, fontSize: 13, height: 1.4),
        ),
        const SizedBox(height: 8),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Column(
            children: <Widget>[
              for (int i = 0;
                  i < PromptContentType.values.length;
                  i++) ...<Widget>[
                if (i > 0) Divider(height: 1, color: palette.soft),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: <Widget>[
                      const SizedBox(width: 8),
                      Icon(
                        _typeIcon(PromptContentType.values[i]),
                        size: 19,
                        color: palette.primary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _typeLabel(l10n, PromptContentType.values[i]),
                          style: TextStyle(
                            color: palette.text,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      IconButton(
                        key: ValueKey<String>(
                          'prompt-copy-${PromptContentType.values[i].name}',
                        ),
                        tooltip: l10n.promptCopy,
                        onPressed: () => _copy(
                          context,
                          PromptContentType.values[i],
                        ),
                        icon: Icon(
                          LucideIcons.copy,
                          size: 19,
                          color: palette.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        AppSectionTitle(l10n.aiQuestionCount),
        AppTextField(
          l10n.aiQuestionCount,
          key: const ValueKey<String>('prompt-count'),
          controller: _count,
          keyboardType: TextInputType.number,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    l10n.aiDifficulty,
                    style: TextStyle(
                      color: palette.sub,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  _dropdownSurface(
                    child: DropdownButton<QuestionDifficulty>(
                      key: const ValueKey<String>('prompt-difficulty'),
                      isExpanded: true,
                      value: _difficulty,
                      underline: const SizedBox.shrink(),
                      dropdownColor: palette.surface,
                      style: TextStyle(color: palette.text, fontSize: 14),
                      onChanged: (QuestionDifficulty? value) {
                        if (value != null) {
                          setState(() => _difficulty = value);
                        }
                      },
                      items: <DropdownMenuItem<QuestionDifficulty>>[
                        for (final QuestionDifficulty item
                            in const <QuestionDifficulty>[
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
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    l10n.aiOutputLanguage,
                    style: TextStyle(
                      color: palette.sub,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  _dropdownSurface(
                    child: DropdownButton<String>(
                      key: const ValueKey<String>('prompt-language'),
                      isExpanded: true,
                      value: _outputLanguage,
                      underline: const SizedBox.shrink(),
                      dropdownColor: palette.surface,
                      style: TextStyle(color: palette.text, fontSize: 14),
                      onChanged: (String? value) {
                        if (value != null) {
                          setState(() => _outputLanguage = value);
                        }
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
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        AppSectionTitle(l10n.aiStudySource),
        AppTextField(
          l10n.aiPasteContent,
          key: const ValueKey<String>('prompt-source-content'),
          controller: _sourceText,
          lines: 3,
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
      ],
    );
  }

  Future<void> _copy(BuildContext context, PromptContentType type) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String label = _typeLabel(l10n, type);
    final String prompt = _buildPrompt(type);
    await Clipboard.setData(ClipboardData(text: prompt));
    if (!context.mounted) return;
    showAppSnack(context, l10n.promptCopiedType(label));
  }
}
