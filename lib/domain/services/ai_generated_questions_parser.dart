import 'dart:convert';

import '../entities/ai_generated_question.dart';
import '../entities/ai_generation_request.dart';
import '../entities/ai_question_type.dart';
import 'generated_questions_parser.dart';
import 'question_deduplicator.dart';

/// Validates one type-specific AI batch before anything can be saved.
///
/// The application never trusts the prompt for correctness: required fields,
/// exactly four balanced MCQ options, one exact correct option, True/False
/// classification, and answer presence are all checked again here.
class AiGeneratedQuestionsParser {
  const AiGeneratedQuestionsParser();

  AiBatchParseResult parse({
    required String raw,
    required AiGenerationRequest request,
  }) {
    final Object? decoded;
    try {
      decoded = jsonDecode(extractJsonObject(raw));
    } on FormatException {
      return const AiBatchParseResult(
        questions: <AiGeneratedQuestion>[],
        issues: <String>['Response was not valid JSON.'],
      );
    }
    if (decoded is! Map) {
      return const AiBatchParseResult(
        questions: <AiGeneratedQuestion>[],
        issues: <String>['Response JSON was not an object.'],
      );
    }
    final Object? rawQuestions = decoded['questions'];
    if (rawQuestions is! List || rawQuestions.isEmpty) {
      return AiBatchParseResult(
        questions: const <AiGeneratedQuestion>[],
        issues: const <String>[
          'Response did not contain a non-empty questions array.'
        ],
        sourceExhausted: rawQuestions is List && rawQuestions.isEmpty,
      );
    }

    final List<AiGeneratedQuestion> valid = <AiGeneratedQuestion>[];
    final List<String> issues = <String>[];
    for (int i = 0; i < rawQuestions.length; i++) {
      final Object? item = rawQuestions[i];
      final int number = i + 1;
      if (item is! Map) {
        issues.add('Question $number is not an object.');
        continue;
      }
      final Map<String, Object?> row = item.map(
        (Object? key, Object? value) =>
            MapEntry<String, Object?>('$key', value),
      );
      final _Result result = _parseQuestion(row, request, number);
      if (result.question != null) {
        valid.add(result.question!);
      }
      issues.addAll(result.issues);
    }
    return AiBatchParseResult(questions: valid, issues: issues);
  }

  /// Validates one flashcard batch: front/back required, learning objective
  /// preserved for duplicate prevention, explanation optional.
  AiFlashcardParseResult parseFlashcards(String raw) {
    final Object? decoded;
    try {
      decoded = jsonDecode(extractJsonObject(raw));
    } on FormatException {
      return const AiFlashcardParseResult(
        cards: <AiGeneratedFlashcard>[],
        issues: <String>['Response was not valid JSON.'],
      );
    }
    if (decoded is! Map) {
      return const AiFlashcardParseResult(
        cards: <AiGeneratedFlashcard>[],
        issues: <String>['Response JSON was not an object.'],
      );
    }
    final Object? rawCards = decoded['cards'];
    if (rawCards is! List || rawCards.isEmpty) {
      return const AiFlashcardParseResult(
        cards: <AiGeneratedFlashcard>[],
        issues: <String>['Response did not contain a non-empty cards array.'],
      );
    }
    final List<AiGeneratedFlashcard> cards = <AiGeneratedFlashcard>[];
    final List<String> issues = <String>[];
    for (int i = 0; i < rawCards.length; i++) {
      final Object? item = rawCards[i];
      final int number = i + 1;
      if (item is! Map) {
        issues.add('Card $number is not an object.');
        continue;
      }
      final String front = _text(item['front']);
      final String back = _text(item['back']);
      if (front.isEmpty || back.isEmpty) {
        issues.add('Card $number must have front and back text.');
        continue;
      }
      final String learningObjective = _text(item['learning_objective']);
      if (learningObjective.isEmpty) {
        issues.add('Card $number must include a learning_objective.');
        continue;
      }
      cards.add(
        AiGeneratedFlashcard(
          front: front,
          back: back,
          explanation: _text(item['explanation']),
          learningObjective: learningObjective,
        ),
      );
    }
    return AiFlashcardParseResult(cards: cards, issues: issues);
  }

  _Result _parseQuestion(
    Map<String, Object?> row,
    AiGenerationRequest request,
    int number,
  ) {
    final List<String> issues = <String>[];
    final AiQuestionType type = request.questionType;
    final String question = _text(row['question']);
    if (question.isEmpty) {
      issues.add('Question $number has no question text.');
    }
    final Object? rawAnswer = row['correct_answer'];
    final String answer = _text(rawAnswer);
    final bool? trueFalseAnswer =
        type == AiQuestionType.trueFalse ? _parseTruthValue(rawAnswer) : null;
    if (type == AiQuestionType.trueFalse && trueFalseAnswer != null) {
      // Boolean and localized truth values are normalized below; accept them
      // here as a single unambiguous answer instead of rejecting them as a
      // non-string field.
    } else if (rawAnswer == null || (rawAnswer is String && answer.isEmpty)) {
      issues.add('Question $number has no correct answer.');
    } else if (rawAnswer is! String) {
      issues.add(
        rawAnswer is List && rawAnswer.isEmpty
            ? 'Question $number has no correct answer.'
            : 'Question $number must have exactly one correct answer.',
      );
    }
    if (type == AiQuestionType.multipleChoice) {
      final Object? extraCorrect = row['correct_answers'];
      if (extraCorrect is List && extraCorrect.isNotEmpty) {
        issues.add('MCQ $number must have exactly one correct answer.');
      }
    }
    final String objective = _text(row['learning_objective']);
    if (objective.isEmpty) {
      issues.add('Question $number must include a learning_objective.');
    }
    final String explanation = _text(row['explanation']);
    List<String> accepted = const <String>[];
    final Object? rawAccepted = row['accepted_answers'];
    if (rawAccepted != null) {
      if (rawAccepted is! List) {
        issues.add(
          'Question $number accepted_answers must be an array of strings.',
        );
      } else if (rawAccepted.any(
        (Object? item) => item is! String || item.trim().isEmpty,
      )) {
        issues.add(
          'Question $number accepted_answers must contain only non-empty '
          'strings.',
        );
      } else {
        accepted = <String>[
          for (final Object? item in rawAccepted) (item! as String).trim(),
        ];
      }
    } else if (type == AiQuestionType.translationWriting) {
      issues.add(
        'English terminology $number must include an accepted_answers array.',
      );
    }

    List<String> options = const <String>[];
    int correctIndex = 0;
    if (type == AiQuestionType.multipleChoice) {
      final Object? rawOptions = row['options'];
      if (rawOptions is! List || rawOptions.length != 4) {
        issues.add('MCQ $number must have exactly four options.');
      } else {
        final List<String>? parsedOptions = _strictOptions(rawOptions);
        if (parsedOptions == null) {
          issues.add('MCQ $number has empty or malformed options.');
        } else {
          options = parsedOptions;
          if (options.toSet().length != 4) {
            issues.add('MCQ $number has duplicate options.');
          } else if (_hasEquivalentOptions(options)) {
            issues.add('MCQ $number has duplicate or equivalent options.');
          } else if (_hasForbiddenOption(options)) {
            issues.add('MCQ $number contains an ambiguous all/none option.');
          } else {
            final int match =
                options.indexWhere((String option) => option == answer);
            if (answer.isNotEmpty && match == -1) {
              issues.add(
                'MCQ $number correct_answer must exactly match one option.',
              );
            } else if (answer.isNotEmpty) {
              correctIndex = match;
            }
            final String? balanceError = _optionBalanceError(options);
            if (balanceError != null) {
              issues.add('MCQ $number $balanceError');
            }
          }
        }
      }
      if (issues.isEmpty && explanation.isEmpty) {
        issues.add('MCQ $number must include an explanation.');
      }
    } else if (type == AiQuestionType.fillBlank) {
      if (question.isNotEmpty) {
        final Iterable<RegExpMatch> blanks =
            RegExp(r'_{3,}').allMatches(question);
        if (blanks.length != 1) {
          issues.add(
            'Fill-in-the-blank $number must contain exactly one clearly '
            'marked blank (______).',
          );
        }
      }
    } else if (type == AiQuestionType.trueFalse) {
      final bool? truth = trueFalseAnswer;
      if (truth == null) {
        issues.add('True/False $number correct_answer must be True or False.');
      } else {
        options = const <String>['True', 'False'];
        correctIndex = truth ? 0 : 1;
      }
      if (issues.isEmpty && explanation.isEmpty) {
        issues.add('True/False $number must include an explanation.');
      }
    }

    final List<String> verificationSources = <String>[
      if (request.sourceText.trim().isNotEmpty) request.sourceText,
      for (final String quote in request.sourceQuotes)
        if (quote.trim().isNotEmpty) quote,
    ];
    if (type == AiQuestionType.definitions) {
      final String term = _text(row['term']);
      if (term.isEmpty) {
        issues.add('Definitions $number must include a term.');
      } else if (verificationSources.isEmpty) {
        issues.add(
          'Definitions $number term cannot be verified without source text or source quotes.',
        );
      } else if (!verificationSources.any(
        (String source) => _sourceContainsTerm(source, term),
      )) {
        issues.add(
          'Definitions $number term must be present in the supplied source.',
        );
      }
    }
    if (type == AiQuestionType.understandingAnalysis &&
        issues.isEmpty &&
        explanation.isEmpty) {
      issues.add(
        'Understanding and analysis $number must include an explanation.',
      );
    }
    if (type == AiQuestionType.translationWriting) {
      final String sourceLanguage = _text(row['source_language']);
      final String targetLanguage = _text(row['target_language']);
      if (sourceLanguage != 'ar' || targetLanguage != 'en') {
        issues.add(
          'English terminology $number must use source_language "ar" and '
          'target_language "en".',
        );
      }
      if (answer.isNotEmpty) {
        final String? answerShape = _terminologyAnswerIssue(answer);
        if (answerShape != null) {
          issues.add(
            'English terminology $number correct_answer $answerShape.',
          );
        } else if (!RegExp(r'[A-Za-z]').hasMatch(answer)) {
          issues.add(
            'English terminology $number correct_answer must be an English '
            'term, not a translation.',
          );
        } else if (verificationSources.isEmpty) {
          issues.add(
            'English terminology $number cannot be verified without source '
            'text or source quotes.',
          );
        } else if (!verificationSources.any(
          (String source) => _sourceContainsTerm(source, answer),
        )) {
          issues.add(
            'English terminology $number correct_answer must appear literally '
            'in the supplied source.',
          );
        }
        for (final String alternative in accepted) {
          if (alternative.isEmpty) continue;
          final String? alternativeShape = _terminologyAnswerIssue(alternative);
          if (alternativeShape != null) {
            issues.add(
              'English terminology $number accepted_answers $alternativeShape.',
            );
            break;
          }
          if (!RegExp(r'[A-Za-z]').hasMatch(alternative)) {
            issues.add(
              'English terminology $number accepted_answers must contain only '
              'English terms from the source.',
            );
            break;
          }
          if (!verificationSources.any(
            (String source) => _sourceContainsTerm(source, alternative),
          )) {
            issues.add(
              'English terminology $number accepted_answers must appear '
              'literally in the supplied source.',
            );
            break;
          }
        }
      }
    }

    if (issues.isNotEmpty) {
      return _Result(question: null, issues: issues);
    }

    return _Result(
      question: AiGeneratedQuestion(
        question: question,
        correctAnswer: answer,
        options: options,
        correctAnswerIndex: correctIndex,
        explanation: explanation,
        acceptedAnswers: accepted,
        term: _text(row['term']),
        learningObjective: objective,
        sourceLanguage: _text(row['source_language']).isEmpty
            ? request.sourceLanguage
            : _text(row['source_language']),
        targetLanguage: _text(row['target_language']).isEmpty
            ? request.targetLanguage
            : _text(row['target_language']),
        questionType: type,
        difficulty: request.difficulty,
      ),
      issues: issues,
    );
  }

  /// Normalizes typographic punctuation and whitespace for deterministic
  /// literal-source containment checks. The generated term itself is never
  /// rewritten; this only avoids false rejections when a PDF/text extraction
  /// splits a term across line breaks or uses curly apostrophes.
  String _normalizeLiteral(String value) => value
      .replaceAll('\u00A0', ' ')
      .replaceAll('\u200B', '')
      .replaceAll('\u200C', '')
      .replaceAll('\u200D', '')
      .replaceAll('\uFEFF', '')
      .replaceAll(RegExp('[\u2018\u2019\u02BC]'), "'")
      .replaceAll(RegExp('[\u201C\u201D]'), '"')
      .replaceAll(RegExp('[\u2010\u2011\u2012\u2013\u2014\u2212]'), '-')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim()
      .toLowerCase();

  bool _sourceContainsTerm(String source, String term) {
    final String normalizedTerm = _normalizeLiteral(term);
    if (normalizedTerm.isEmpty) return false;
    return _normalizeLiteral(source).contains(normalizedTerm);
  }

  /// Parses canonical and common localized truth values. Only unambiguous
  /// truth tokens are accepted; anything else remains invalid.
  bool? _parseTruthValue(Object? raw) {
    if (raw is bool) return raw;
    if (raw is! String) return null;
    String normalized = raw
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[\u0610-\u061A\u064B-\u065F\u0670\u0640]'), '')
        .replaceAll(RegExp(r'[.!?؟؛;:،,\s]+$'), '')
        .replaceAll(RegExp(r'''^[\s"'“”‘’]+'''), '')
        .replaceAll(RegExp(r'''[\s"'“”‘’]+$'''), '')
        .trim();
    normalized = normalized
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ى', 'ي')
        .replaceAll('ة', 'ه');
    if (normalized == 'true' ||
        normalized == 'صح' ||
        normalized == 'صحيح' ||
        normalized == 'صحيحه' ||
        normalized == 't') {
      return true;
    }
    if (normalized == 'false' ||
        normalized == 'خطا' ||
        normalized == 'خطأ' ||
        normalized == 'خاطئ' ||
        normalized == 'خاطئه' ||
        normalized == 'f') {
      return false;
    }
    return null;
  }

  /// English terminology extraction must return one literal English term, not
  /// a translated/Arabic mixed gloss or an explanatory sentence.
  String? _terminologyAnswerIssue(String value) {
    final String trimmed = value.trim();
    if (trimmed.isEmpty) return null;
    if (RegExp(r'[\u0600-\u06FF]').hasMatch(trimmed)) {
      return 'must contain only the exact English term, not Arabic text or a '
          'bilingual translation';
    }
    if (RegExp(r'[!?؟؛;\n\r]').hasMatch(trimmed)) {
      return 'must be an individual English term, not an explanatory sentence '
          'or definition';
    }
    // Internal periods are valid in terms such as "E. coli" (period followed
    // by lowercase continuation), but trailing periods and sentence boundaries
    // still indicate an explanatory sentence/definition.
    if (trimmed.endsWith('.') ||
        RegExp(r'\.{2,}').hasMatch(trimmed) ||
        RegExp(r'\.\s+[A-Z\u0600-\u06FF]').hasMatch(trimmed)) {
      return 'must be an individual English term, not an explanatory sentence '
          'or definition';
    }
    if (trimmed.split(RegExp(r'\s+')).length > 8) {
      return 'must be an individual English term or complete multi-word term, '
          'not an explanatory phrase or sentence';
    }
    return null;
  }

  /// Multiple-choice options must be comparable in length. This is a hard
  /// validation rule, not a prompt suggestion: a visually long correct answer
  /// or a much shorter distractor is rejected so the student cannot guess by
  /// length. Both character and word counts are checked.
  String? _optionBalanceError(List<String> options) {
    final List<int> chars = options.map((String o) => o.trim().length).toList();
    final List<int> words = options
        .map((String o) => o.trim().split(RegExp(r'\s+')).length)
        .toList();
    final int minChars = chars.reduce((int a, int b) => a < b ? a : b);
    final int maxChars = chars.reduce((int a, int b) => a > b ? a : b);
    final int minWords = words.reduce((int a, int b) => a < b ? a : b);
    final int maxWords = words.reduce((int a, int b) => a > b ? a : b);
    final int allowedChars = (minChars * 0.5).round().clamp(8, 40);
    final int allowedWords = minWords.clamp(1, 4);
    if (maxChars - minChars > allowedChars) {
      return 'options are not similar in length (characters).';
    }
    if (maxWords - minWords > allowedWords) {
      return 'options are not similar in length (words).';
    }
    return null;
  }

  /// MCQ options are parsed strictly: all four raw entries must be non-empty
  /// strings. Invalid entries are never silently dropped to make a shorter
  /// list look valid.
  List<String>? _strictOptions(Object? value) {
    if (value is! List) return null;
    final List<String> options = <String>[];
    for (final Object? item in value) {
      if (item is! String) return null;
      final String trimmed = item.trim();
      if (trimmed.isEmpty) return null;
      options.add(trimmed);
    }
    return options;
  }

  /// Deterministic duplicate check after case, whitespace, punctuation and
  /// Arabic-variant normalization. This catches mechanically equivalent
  /// options; true semantic equivalence still requires model review.
  bool _hasEquivalentOptions(List<String> options) {
    const QuestionDeduplicator deduplicator = QuestionDeduplicator();
    final Set<String> normalized = <String>{};
    for (final String option in options) {
      final String key = deduplicator.normalize(option);
      if (key.isEmpty) return true;
      normalized.add(key);
    }
    return normalized.length != options.length;
  }

  bool _hasForbiddenOption(List<String> options) {
    const Set<String> forbidden = <String>{
      'all of the above',
      'none of the above',
      'all the above',
      'none the above',
      'كل ما سبق',
      'لا شيء مما سبق',
    };
    for (final String option in options) {
      final String key =
          option.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
      if (forbidden.contains(key)) return true;
    }
    return false;
  }

  String _text(Object? value) => value is String ? value.trim() : '';
}

class _Result {
  const _Result({required this.question, required this.issues});

  final AiGeneratedQuestion? question;
  final List<String> issues;
}
