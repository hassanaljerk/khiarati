/// A named collection of questions with its own independent learning history.
///
/// `id` is null until the bank is persisted. `language` is the content language
/// of the imported questions (e.g. `ar`, `en`) and is independent of the
/// interface language.
class QuestionBank {
  const QuestionBank({
    this.id,
    required this.title,
    this.description = '',
    this.language = 'en',
    this.createdAt,
    this.updatedAt,
  });

  final int? id;
  final String title;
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
    String? description,
    String? language,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return QuestionBank(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      language: language ?? this.language,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
