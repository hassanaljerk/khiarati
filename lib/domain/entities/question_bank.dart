import 'ai_question_type.dart';

/// A named collection of questions with its own independent learning history.
///
/// `id` is null until the bank is persisted. `language` is the content language
/// of the imported questions (e.g. `ar`, `en`) and is independent of the
/// interface language.
class QuestionBank {
  const QuestionBank({
    this.id,
    required this.title,
    this.materialId,
    this.questionType = AiQuestionType.multipleChoice,
    this.resourceKind = 'questions',
    this.description = '',
    this.language = 'en',
    this.createdAt,
    this.updatedAt,
  });

  final int? id;
  final String title;

  /// The material (highest level) this bank belongs to. Null is only possible
  /// for a transient, not-yet-persisted bank.
  final int? materialId;

  /// One bank holds exactly one question type.
  final AiQuestionType questionType;

  /// 'questions' or 'flashcards'. Flashcard collections are stored as banks
  /// so existing bank-scoped flashcards, backups and UI keep working.
  final String resourceKind;

  final String description;
  final String language;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// Equality is defined by identity, not content: two banks with the same
  /// title are still different banks.
  @override
  bool operator ==(Object other) =>
      other is QuestionBank && other.id == id && id != null;

  @override
  int get hashCode => id?.hashCode ?? identityHashCode(this);

  QuestionBank copyWith({
    int? id,
    String? title,
    int? materialId,
    AiQuestionType? questionType,
    String? resourceKind,
    String? description,
    String? language,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return QuestionBank(
      id: id ?? this.id,
      title: title ?? this.title,
      materialId: materialId ?? this.materialId,
      questionType: questionType ?? this.questionType,
      resourceKind: resourceKind ?? this.resourceKind,
      description: description ?? this.description,
      language: language ?? this.language,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
