import 'question_type.dart';

/// The seven question types supported by the dedicated AI generation flow.
///
/// One bank holds exactly one type. The first two map to the existing practice
/// types; the answer-based types are stored in the same questions table with
/// their model answer in `answer_text` and are excluded from the multiple-choice
/// practice selector until a dedicated practice surface exists.
enum AiQuestionType {
  multipleChoice,
  trueFalse,
  fillBlank,
  questionAnswer,
  translationWriting,
  definitions,
  understandingAnalysis;

  static AiQuestionType fromName(String? value) {
    for (final AiQuestionType type in AiQuestionType.values) {
      if (type.name == value) return type;
    }
    return AiQuestionType.multipleChoice;
  }

  /// A stable English label used for automatic bank names and diagnostics.
  /// The localized UI label is provided by the localization layer.
  String get englishLabel {
    switch (this) {
      case AiQuestionType.multipleChoice:
        return 'Multiple Choice';
      case AiQuestionType.trueFalse:
        return 'True or False';
      case AiQuestionType.fillBlank:
        return 'Fill in the Blanks';
      case AiQuestionType.questionAnswer:
        return 'Question and Answer';
      case AiQuestionType.translationWriting:
        return 'English Terminology Extraction';
      case AiQuestionType.definitions:
        return 'Definitions and Terminology';
      case AiQuestionType.understandingAnalysis:
        return 'Understanding and Analysis';
    }
  }

  QuestionType get storedType {
    switch (this) {
      case AiQuestionType.multipleChoice:
        return QuestionType.mcq;
      case AiQuestionType.trueFalse:
        return QuestionType.trueFalse;
      case AiQuestionType.fillBlank:
        return QuestionType.fillBlank;
      case AiQuestionType.questionAnswer:
        return QuestionType.questionAnswer;
      case AiQuestionType.translationWriting:
        return QuestionType.translationWriting;
      case AiQuestionType.definitions:
        return QuestionType.definitions;
      case AiQuestionType.understandingAnalysis:
        return QuestionType.understandingAnalysis;
    }
  }

  bool get usesOptions => this == AiQuestionType.multipleChoice;

  bool get usesTrueFalseOptions => this == AiQuestionType.trueFalse;

  bool get acceptsFreeText =>
      this != AiQuestionType.multipleChoice && this != AiQuestionType.trueFalse;
}
