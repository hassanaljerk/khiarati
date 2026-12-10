import '../entities/question_difficulty.dart';

/// Severity of a single validation finding.
///
/// An [error] excludes the offending question from the import. A [warning]
/// keeps the question but tells the student something was cleaned up or
/// ignored (for example an unrecognised difficulty label).
enum ImportIssueSeverity { error, warning }

/// Machine-readable reasons. The interface localises these; the parser never
/// embeds user-facing prose, so the report is translatable.
enum ImportIssueCode {
  emptyInput,
  syntax,
  notAnObject,
  formatId,
  missingTitle,
  noQuestions,
  questionNotObject,
  missingQuestionId,
  missingQuestionText,
  tooFewOptions,
  emptyOption,
  badCorrectIndex,
  badDifficulty,
  duplicateId,
}

/// One validation finding tied to a payload as a whole or to a question.
class ImportIssue {
  const ImportIssue({
    required this.code,
    required this.severity,
    this.questionIndex,
    this.questionId,
    this.detail = '',
  });

  final ImportIssueCode code;
  final ImportIssueSeverity severity;

  /// 1-based position of the question in the payload, or null for payload-wide
  /// findings.
  final int? questionIndex;
  final String? questionId;

  /// Optional raw detail (a field name, an invalid value) appended to the
  /// localised message.
  final String detail;

  bool get isError => severity == ImportIssueSeverity.error;
}

/// A single question that passed validation and is ready to be persisted.
class ParsedQuestion {
  const ParsedQuestion({
    required this.externalId,
    required this.text,
    required this.options,
    required this.correctAnswerIndex,
    this.explanation = '',
    this.topic = '',
    this.difficulty = QuestionDifficulty.unspecified,
    required this.sourceIndex,
  });

  final String externalId;
  final String text;
  final List<String> options;
  final int correctAnswerIndex;
  final String explanation;
  final String topic;
  final QuestionDifficulty difficulty;

  /// 1-based position in the original payload, kept for the report.
  final int sourceIndex;
}

/// Everything the import screen needs to render a preview before committing.
class ImportPreview {
  const ImportPreview({
    required this.title,
    required this.language,
    required this.description,
    required this.totalQuestions,
    required this.validQuestions,
    required this.issues,
    required this.duplicateIds,
    required this.hasFatal,
  });

  /// A preview that cannot be imported because the payload itself is invalid.
  factory ImportPreview.fatal(ImportIssue issue) {
    return ImportPreview(
      title: '',
      language: 'en',
      description: '',
      totalQuestions: 0,
      validQuestions: const <ParsedQuestion>[],
      issues: <ImportIssue>[issue],
      duplicateIds: const <String>[],
      hasFatal: true,
    );
  }

  final String title;
  final String language;
  final String description;
  final int totalQuestions;
  final List<ParsedQuestion> validQuestions;
  final List<ImportIssue> issues;

  /// External ids repeated more than once inside this payload. Later
  /// occurrences are excluded; the first is kept.
  final List<String> duplicateIds;

  /// True when the payload could not be read at all (syntax, wrong format id,
  /// missing title, no questions). Nothing can be imported.
  final bool hasFatal;

  /// True when at least one question is ready to import.
  bool get canImport => !hasFatal && validQuestions.isNotEmpty;

  int get validCount => validQuestions.length;

  /// Questions rejected by an error, including duplicates.
  int get invalidCount =>
      totalQuestions - validQuestions.length < 0
          ? 0
          : totalQuestions - validQuestions.length;

  int get duplicateCount => duplicateIds.length;

  int get errorCount =>
      issues.where((ImportIssue i) => i.isError).length;

  int get warningCount =>
      issues.where((ImportIssue i) => i.severity == ImportIssueSeverity.warning).length;

  /// Distinct non-empty topics, in first-seen order.
  List<String> get topics {
    final List<String> seen = <String>[];
    for (final ParsedQuestion question in validQuestions) {
      final String topic = question.topic.trim();
      if (topic.isNotEmpty && !seen.contains(topic)) seen.add(topic);
    }
    return seen;
  }
}

/// The outcome of committing an [ImportPreview] to the database.
class ImportReport {
  const ImportReport({
    required this.bankId,
    required this.bankTitle,
    required this.inserted,
    required this.updated,
    required this.skipped,
  });

  final int bankId;
  final String bankTitle;

  /// New questions added.
  final int inserted;

  /// Existing questions whose content changed; learning history preserved.
  final int updated;

  /// Existing questions whose content was identical; nothing changed.
  final int skipped;

  int get total => inserted + updated + skipped;
}
