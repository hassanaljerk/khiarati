/// The kind of educational question stored in the questions table.
///
/// Existing imported questions are multiple-choice (`mcq`). True/False
/// questions are a distinct type (`trueFalse`) with their own creation flow and
/// dedicated practice screen; they store their two canonical options as
/// True/False so they still share identity, history, favorites and statistics.
/// The remaining values are used by the dedicated AI generation flow for
/// answer-based exercises; they keep their model answer in `answer_text` and
/// are intentionally excluded from the multiple-choice quiz selector.
enum QuestionType {
  mcq,
  trueFalse,
  fillBlank,
  questionAnswer,
  translationWriting,
  definitions,
  understandingAnalysis;

  static QuestionType fromName(String? value) {
    for (final QuestionType type in QuestionType.values) {
      if (type.name == value) return type;
    }
    return QuestionType.mcq;
  }
}
