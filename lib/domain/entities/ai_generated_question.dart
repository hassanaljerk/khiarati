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

  Map<String, Object?> toJson() => <String, Object?>{
        'question': question,
        'correctAnswer': correctAnswer,
        'questionType': questionType.name,
        'difficulty': difficulty.name,
        'options': options,
        'explanation': explanation,
        'acceptedAnswers': acceptedAnswers,
        'term': term,
        'learningObjective': learningObjective,
        'sourceLanguage': sourceLanguage,
        'targetLanguage': targetLanguage,
        'correctAnswerIndex': correctAnswerIndex,
        'sourcePage': sourcePage,
        'sourceReference': sourceReference,
        'sourceItemId': sourceItemId,
      };

  static AiGeneratedQuestion? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final Map<String, Object?> json = raw.cast<String, Object?>();
    final Object? question = json['question'];
    final Object? answer = json['correctAnswer'];
    if (question is! String || question.trim().isEmpty) return null;
    if (answer is! String || answer.trim().isEmpty) return null;
    final List<String> options = <String>[
      for (final Object? item
          in (json['options'] as List<Object?>? ?? const <Object?>[]))
        if (item is String) item,
    ];
    final List<String> accepted = <String>[
      for (final Object? item
          in (json['acceptedAnswers'] as List<Object?>? ?? const <Object?>[]))
        if (item is String) item,
    ];
    final String typeName = (json['questionType'] as String?) ?? '';
    AiQuestionType type = AiQuestionType.multipleChoice;
    for (final AiQuestionType candidate in AiQuestionType.values) {
      if (candidate.name == typeName) type = candidate;
    }
    final String difficultyName = (json['difficulty'] as String?) ?? '';
    QuestionDifficulty difficulty = QuestionDifficulty.unspecified;
    for (final QuestionDifficulty candidate in QuestionDifficulty.values) {
      if (candidate.name == difficultyName) difficulty = candidate;
    }
    return AiGeneratedQuestion(
      question: question,
      correctAnswer: answer,
      questionType: type,
      difficulty: difficulty,
      options: options,
      explanation: (json['explanation'] as String?) ?? '',
      acceptedAnswers: accepted,
      term: (json['term'] as String?) ?? '',
      learningObjective: (json['learningObjective'] as String?) ?? '',
      sourceLanguage: (json['sourceLanguage'] as String?) ?? '',
      targetLanguage: (json['targetLanguage'] as String?) ?? '',
      correctAnswerIndex: (json['correctAnswerIndex'] as int?) ?? 0,
      sourcePage: (json['sourcePage'] as int?) ?? 0,
      sourceReference: (json['sourceReference'] as String?) ?? '',
      sourceItemId: (json['sourceItemId'] as String?) ?? '',
    );
  }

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
