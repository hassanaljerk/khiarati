import 'import_models.dart';

/// Hard limits applied to imported question payloads before persistence.
class ImportLimits {
  const ImportLimits._();

  static const int maxPayloadCharacters = 2 * 1024 * 1024;
  static const int maxQuestions = 2000;
  static const int maxExternalIdLength = 256;
  static const int maxTitleLength = 500;
  static const int maxDescriptionLength = 40000;
  static const int maxQuestionTextLength = 20000;
  static const int maxOptionTextLength = 4000;
  static const int maxExplanationLength = 40000;
  static const int maxTopicLength = 2000;
}

/// Shared validation for [ParsedQuestion] values at persistence boundaries.
///
/// The parser performs format-specific validation (for example KQ2 requires an
/// explanation while legacy payloads do not). This validator is the last line
/// of defence used by import services and review flows so a hand-built or
/// edited preview cannot bypass the basic question invariants.
class ParsedQuestionValidator {
  const ParsedQuestionValidator._();

  /// Returns a list of invalid field descriptions. Empty means valid.
  static List<String> errors(
    ParsedQuestion question, {
    bool requireExplanation = false,
  }) {
    final List<String> errors = <String>[];
    final String id = question.externalId;
    if (id.trim().isEmpty) errors.add('question id');
    if (id.trim().length > ImportLimits.maxExternalIdLength) {
      errors.add('question id');
    }

    final String text = question.text;
    if (text.trim().isEmpty) errors.add('question text');
    if (text.trim().length > ImportLimits.maxQuestionTextLength) {
      errors.add('question text');
    }

    if (question.options.length < 2) errors.add('options');
    final Set<String> seenOptions = <String>{};
    for (final String option in question.options) {
      final String trimmed = option.trim();
      if (trimmed.isEmpty) {
        errors.add('options');
        continue;
      }
      if (trimmed.length > ImportLimits.maxOptionTextLength) {
        errors.add('options');
      }
      if (!seenOptions.add(trimmed)) errors.add('options');
    }

    if (question.correctAnswerIndex < 0 ||
        question.correctAnswerIndex >= question.options.length) {
      errors.add('correct answer');
    }
    if (requireExplanation && question.explanation.trim().isEmpty) {
      errors.add('explanation');
    }
    if (question.explanation.trim().length >
        ImportLimits.maxExplanationLength) {
      errors.add('explanation');
    }
    if (question.topic.trim().length > ImportLimits.maxTopicLength) {
      errors.add('topic');
    }
    return errors;
  }

  /// Throws an [ArgumentError] when [question] is invalid.
  static void requireValid(
    ParsedQuestion question, {
    int? index,
    bool requireExplanation = false,
  }) {
    final List<String> issues = errors(
      question,
      requireExplanation: requireExplanation,
    );
    if (issues.isEmpty) return;
    final String position = index == null ? '' : ' ${index + 1}';
    throw ArgumentError(
      'Invalid question$position: ${issues.toSet().join(', ')}',
    );
  }
}
