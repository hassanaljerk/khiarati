import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../l10n/app_localizations.dart';
import '../../domain/entities/ai_question_type.dart';
import '../../domain/entities/bank_overview.dart';

/// The eight question/resource kinds from the v2 design. They map one-to-one
/// onto the stored [AiQuestionType] values plus the flashcard resource kind.
enum SubjectKind {
  multipleChoice,
  trueFalse,
  flashcards,
  fillBlank,
  questionAnswer,
  translationWriting,
  definitions,
  understandingAnalysis;

  static SubjectKind fromAiType(AiQuestionType type) {
    switch (type) {
      case AiQuestionType.multipleChoice:
        return SubjectKind.multipleChoice;
      case AiQuestionType.trueFalse:
        return SubjectKind.trueFalse;
      case AiQuestionType.fillBlank:
        return SubjectKind.fillBlank;
      case AiQuestionType.questionAnswer:
        return SubjectKind.questionAnswer;
      case AiQuestionType.translationWriting:
        return SubjectKind.translationWriting;
      case AiQuestionType.definitions:
        return SubjectKind.definitions;
      case AiQuestionType.understandingAnalysis:
        return SubjectKind.understandingAnalysis;
    }
  }

  AiQuestionType get aiType {
    switch (this) {
      case SubjectKind.multipleChoice:
      case SubjectKind.flashcards:
        return AiQuestionType.multipleChoice;
      case SubjectKind.trueFalse:
        return AiQuestionType.trueFalse;
      case SubjectKind.fillBlank:
        return AiQuestionType.fillBlank;
      case SubjectKind.questionAnswer:
        return AiQuestionType.questionAnswer;
      case SubjectKind.translationWriting:
        return AiQuestionType.translationWriting;
      case SubjectKind.definitions:
        return AiQuestionType.definitions;
      case SubjectKind.understandingAnalysis:
        return AiQuestionType.understandingAnalysis;
    }
  }

  bool get isFlashcards => this == SubjectKind.flashcards;

  String get resourceKind => isFlashcards ? 'flashcards' : 'questions';

  static SubjectKind fromBank(BankOverview bank) {
    if (bank.resourceKind == 'flashcards') return SubjectKind.flashcards;
    return fromAiType(bank.questionType);
  }
}

class SubjectKindInfo {
  const SubjectKindInfo(
      this.kind, this.icon, this.color, this.labelAr, this.labelEn);

  final SubjectKind kind;
  final IconData icon;
  final Color color;
  final String labelAr;
  final String labelEn;
}

const List<SubjectKindInfo> kSubjectKinds = <SubjectKindInfo>[
  SubjectKindInfo(
    SubjectKind.multipleChoice,
    LucideIcons.listChecks,
    Color(0xFF4F46E5),
    'اختيار من متعدد',
    'Multiple Choice',
  ),
  SubjectKindInfo(
    SubjectKind.trueFalse,
    LucideIcons.toggleLeft,
    Color(0xFF15803D),
    'صح وخطأ',
    'True or False',
  ),
  SubjectKindInfo(
    SubjectKind.flashcards,
    LucideIcons.layers,
    Color(0xFFB45309),
    'البطاقات',
    'Flashcards',
  ),
  SubjectKindInfo(
    SubjectKind.fillBlank,
    LucideIcons.textCursorInput,
    Color(0xFF0F766E),
    'املأ الفراغ',
    'Fill in the Blanks',
  ),
  SubjectKindInfo(
    SubjectKind.questionAnswer,
    LucideIcons.messagesSquare,
    Color(0xFF7C3AED),
    'سؤال وجواب',
    'Question and Answer',
  ),
  SubjectKindInfo(
    SubjectKind.translationWriting,
    LucideIcons.languages,
    Color(0xFF0369A1),
    'الكتابة الإنكليزية',
    'English Writing',
  ),
  SubjectKindInfo(
    SubjectKind.definitions,
    LucideIcons.bookA,
    Color(0xFFBE185D),
    'التعاريف',
    'Definitions',
  ),
  SubjectKindInfo(
    SubjectKind.understandingAnalysis,
    LucideIcons.brain,
    Color(0xFFB91C1C),
    'الفهم والتحليل',
    'Understanding and Analysis',
  ),
];

SubjectKindInfo subjectKindInfo(SubjectKind kind) => kSubjectKinds.firstWhere(
      (SubjectKindInfo info) => info.kind == kind,
    );

/// Localized kind label. The v2 Arabic labels are used in Arabic; the
/// existing localized type names are used in English for consistency with the
/// rest of the app.
String subjectKindLabelFor(
  BuildContext context,
  AppLocalizations l10n,
  SubjectKind kind,
) {
  final String code = Localizations.localeOf(context).languageCode;
  if (code == 'ar') return subjectKindInfo(kind).labelAr;
  switch (kind) {
    case SubjectKind.multipleChoice:
      return l10n.aiTypeMultipleChoice;
    case SubjectKind.trueFalse:
      return l10n.aiTypeTrueFalse;
    case SubjectKind.flashcards:
      return l10n.toolFlashcards;
    case SubjectKind.fillBlank:
      return l10n.aiTypeFillBlank;
    case SubjectKind.questionAnswer:
      return l10n.aiTypeQuestionAnswer;
    case SubjectKind.translationWriting:
      return l10n.aiTypeTranslation;
    case SubjectKind.definitions:
      return l10n.aiTypeDefinitions;
    case SubjectKind.understandingAnalysis:
      return l10n.aiTypeUnderstanding;
  }
}

class SubjectIconChoice {
  const SubjectIconChoice(this.key, this.icon);

  final String key;
  final IconData icon;
}

const List<SubjectIconChoice> kSubjectIcons = <SubjectIconChoice>[
  SubjectIconChoice('flaskConical', LucideIcons.flaskConical),
  SubjectIconChoice('dna', LucideIcons.dna),
  SubjectIconChoice('atom', LucideIcons.atom),
  SubjectIconChoice('calculator', LucideIcons.calculator),
  SubjectIconChoice('heartPulse', LucideIcons.heartPulse),
  SubjectIconChoice('pill', LucideIcons.pill),
  SubjectIconChoice('languages', LucideIcons.languages),
  SubjectIconChoice('cpu', LucideIcons.cpu),
  SubjectIconChoice('landmark', LucideIcons.landmark),
  SubjectIconChoice('scale', LucideIcons.scale),
  SubjectIconChoice('globe', LucideIcons.globe),
  SubjectIconChoice('microscope', LucideIcons.microscope),
];

IconData subjectIconData(String key) {
  for (final SubjectIconChoice choice in kSubjectIcons) {
    if (choice.key == key) return choice.icon;
  }
  return LucideIcons.flaskConical;
}

/// Mastery colour scale from the v2 design: slate for untested, red below
/// 40%, amber below 70%, green at or above 70%.
Color masteryColor(double? mastery) {
  if (mastery == null) return const Color(0xFF64748B);
  if (mastery < 0.4) return const Color(0xFFB91C1C);
  if (mastery < 0.7) return const Color(0xFFB45309);
  return const Color(0xFF15803D);
}
