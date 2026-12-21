/// The kind of educational question stored in the questions table.
///
/// Existing imported questions are multiple-choice (`mcq`). True/False
/// questions are a distinct type (`trueFalse`) with their own creation flow and
/// dedicated practice screen; they store their two canonical options as
/// True/False so they still share identity, history, favorites and statistics.
enum QuestionType {
  mcq,
  trueFalse;

  static QuestionType fromName(String? value) {
    for (final QuestionType type in QuestionType.values) {
      if (type.name == value) return type;
    }
    return QuestionType.mcq;
  }
}
