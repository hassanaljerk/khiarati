import 'question_difficulty.dart';
import 'question_type.dart';

/// A single answer choice belonging to a [Question].
class QuestionOption {
  const QuestionOption({
    this.id,
    this.questionId,
    required this.position,
    required this.text,
  });

  final int? id;
  final int? questionId;

  /// Zero-based canonical order, also the index stored as the selected answer.
  /// Study sessions may display options in a different order; history always
  /// uses this canonical position.
  final int position;
  final String text;

  @override
  bool operator ==(Object other) =>
      other is QuestionOption &&
      other.position == position &&
      other.text == text;

  @override
  int get hashCode => Object.hash(position, text);
}

/// A multiple-choice question.
///
/// [externalId] is the stable identity supplied by the importer (the AI tool).
/// [id] is the local row id. The learning history is keyed on the local row id
/// and is never discarded as long as [externalId] inside a bank is unchanged.
class Question {
  const Question({
    this.id,
    required this.bankId,
    required this.externalId,
    required this.text,
    this.options = const <QuestionOption>[],
    this.correctAnswerIndex = 0,
    this.explanation = '',
    this.answerText = '',
    this.acceptedAnswers = const <String>[],
    this.learningObjective = '',
    this.sourceLanguage = '',
    this.targetLanguage = '',
    this.dedupeKey = '',
    this.topic = '',
    this.difficulty = QuestionDifficulty.unspecified,
    this.lectureId,
    this.type = QuestionType.mcq,
    this.isDeleted = false,
    this.createdAt,
    this.updatedAt,
  });

  final int? id;
  final int bankId;
  final String externalId;
  final String text;
  final List<QuestionOption> options;
  final int correctAnswerIndex;
  final String explanation;

  /// Model answer for answer-based generated types (fill in the blanks,
  /// question and answer, translation, definitions, understanding). For
  /// multiple choice it mirrors the correct option text.
  final String answerText;

  /// Additional acceptable answers for fill-in-the-blank and translation
  /// exercises. Empty for other types.
  final List<String> acceptedAnswers;

  /// The learning objective used by duplicate prevention. Optional for legacy
  /// and manually imported questions.
  final String learningObjective;

  /// Translation/source metadata for the English information writing type.
  final String sourceLanguage;
  final String targetLanguage;

  /// Normalized fingerprint used for duplicate prevention. Empty for legacy
  /// and manually imported questions.
  final String dedupeKey;

  final String topic;
  final QuestionDifficulty difficulty;

  /// The lecture this question belongs to, or null when it is not assigned to
  /// a lecture yet. Lecture assignment is organizational: the question stays
  /// owned by the bank and keeps its learning history.
  final int? lectureId;

  /// Multiple-choice (default) or the distinct True/False type.
  final QuestionType type;

  /// Soft-deleted questions are hidden from active lists but retain their ids,
  /// statistics, attempts and references for history preservation.
  final bool isDeleted;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// The text of the option at [correctAnswerIndex], or null when the index is
  /// out of range (which validation prevents, but the UI must survive).
  String? get correctAnswerText {
    if (correctAnswerIndex < 0 || correctAnswerIndex >= options.length) {
      return null;
    }
    return options[correctAnswerIndex].text;
  }

  Question copyWith({
    int? id,
    int? bankId,
    String? externalId,
    String? text,
    List<QuestionOption>? options,
    int? correctAnswerIndex,
    String? explanation,
    String? answerText,
    List<String>? acceptedAnswers,
    String? learningObjective,
    String? sourceLanguage,
    String? targetLanguage,
    String? dedupeKey,
    String? topic,
    QuestionDifficulty? difficulty,
    int? lectureId,
    bool clearLecture = false,
    QuestionType? type,
    bool? isDeleted,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Question(
      id: id ?? this.id,
      bankId: bankId ?? this.bankId,
      externalId: externalId ?? this.externalId,
      text: text ?? this.text,
      options: options ?? this.options,
      correctAnswerIndex: correctAnswerIndex ?? this.correctAnswerIndex,
      explanation: explanation ?? this.explanation,
      answerText: answerText ?? this.answerText,
      acceptedAnswers: acceptedAnswers ?? this.acceptedAnswers,
      learningObjective: learningObjective ?? this.learningObjective,
      sourceLanguage: sourceLanguage ?? this.sourceLanguage,
      targetLanguage: targetLanguage ?? this.targetLanguage,
      dedupeKey: dedupeKey ?? this.dedupeKey,
      topic: topic ?? this.topic,
      difficulty: difficulty ?? this.difficulty,
      lectureId: clearLecture ? null : (lectureId ?? this.lectureId),
      type: type ?? this.type,
      isDeleted: isDeleted ?? this.isDeleted,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
