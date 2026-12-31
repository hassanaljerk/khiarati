import 'ai_question_type.dart';
import 'question_difficulty.dart';

/// A normalized question produced by the prompt engine, independent of the
/// storage row. Validation, duplicate prevention and review all operate on
/// this type.
class AiGeneratedQuestion {
  const AiGeneratedQuestion({
    required this.question,
    required this.correctAnswer,
    required this.questionType,
    required this.difficulty,
    this.options = const <String>[],
    this.explanation = '',
    this.acceptedAnswers = const <String>[],
    this.term = '',
    this.learningObjective = '',
    this.sourceLanguage = '',
    this.targetLanguage = '',
    this.correctAnswerIndex = 0,
    this.sourcePage = 0,
    this.sourceReference = '',
    this.sourceItemId = '',
  });

  final String question;
  final String correctAnswer;

  /// Exactly four options for multiple choice; True/False stores its two
  /// canonical options; answer-based types leave this empty.
  final List<String> options;
  final int correctAnswerIndex;
  final String explanation;
  final List<String> acceptedAnswers;
  final String term;
  final String learningObjective;
  final String sourceLanguage;
  final String targetLanguage;
  final AiQuestionType questionType;
  final QuestionDifficulty difficulty;

  /// One-based source page number when page-by-page processing supplied it.
  final int sourcePage;

  /// Stable source identity/reference for page-level traceability.
  final String sourceReference;

  /// Phase 3 knowledge-map item id used to generate this candidate.
  final String sourceItemId;

  bool get isMultipleChoice => questionType == AiQuestionType.multipleChoice;

  bool get isTrueFalse => questionType == AiQuestionType.trueFalse;

  /// The text used for duplicate comparison: the model answer for answer-based
  /// types, the correct option for option-based types.
  String get answerText => correctAnswer.trim();

  AiGeneratedQuestion copyWith({
    String? question,
    String? correctAnswer,
    List<String>? options,
    int? correctAnswerIndex,
    String? explanation,
    List<String>? acceptedAnswers,
    String? term,
    String? learningObjective,
    String? sourceLanguage,
    String? targetLanguage,
    QuestionDifficulty? difficulty,
    int? sourcePage,
    String? sourceReference,
    String? sourceItemId,
  }) {
    return AiGeneratedQuestion(
      question: question ?? this.question,
      correctAnswer: correctAnswer ?? this.correctAnswer,
      options: options ?? this.options,
      correctAnswerIndex: correctAnswerIndex ?? this.correctAnswerIndex,
      explanation: explanation ?? this.explanation,
      acceptedAnswers: acceptedAnswers ?? this.acceptedAnswers,
      term: term ?? this.term,
      learningObjective: learningObjective ?? this.learningObjective,
      sourceLanguage: sourceLanguage ?? this.sourceLanguage,
      targetLanguage: targetLanguage ?? this.targetLanguage,
      questionType: questionType,
      difficulty: difficulty ?? this.difficulty,
      sourcePage: sourcePage ?? this.sourcePage,
      sourceReference: sourceReference ?? this.sourceReference,
      sourceItemId: sourceItemId ?? this.sourceItemId,
    );
  }
}

/// The result of validating one raw model batch.
class AiBatchParseResult {
  const AiBatchParseResult({
    required this.questions,
    required this.issues,
    this.sourceExhausted = false,
  });

  final List<AiGeneratedQuestion> questions;
  final List<String> issues;

  /// True when the model returned a valid JSON envelope with an explicit empty
  /// questions array, meaning the supplied source cannot support more items.
  final bool sourceExhausted;

  bool get hasQuestions => questions.isNotEmpty;
}

/// A validated AI-generated flashcard candidate.
class AiGeneratedFlashcard {
  const AiGeneratedFlashcard({
    required this.front,
    required this.back,
    this.explanation = '',
    this.learningObjective = '',
  });

  final String front;
  final String back;
  final String explanation;
  final String learningObjective;
}

/// Validation result for one flashcard batch.
class AiFlashcardParseResult {
  const AiFlashcardParseResult({required this.cards, required this.issues});

  final List<AiGeneratedFlashcard> cards;
  final List<String> issues;
}
