import 'dart:convert';

import '../../core/constants/app_constants.dart';
import '../entities/question_difficulty.dart';
import 'import_models.dart';

/// Reads and validates a KQ2 payload, with backward-compatible support for
/// legacy `KHIARATI_MCQ_V1` payloads.
///
/// KQ2 is the default compact format:
///
/// ```json
/// {"f":"KQ2","n":"Bank","l":"en","q":[
///   {"i":"1","t":"Question?","o":["A","B","C","D"],"a":"A","e":"Why."}
/// ]}
/// ```
///
/// The parser is deliberately strict: it never invents a correct answer, never
/// silently drops a malformed question, and never accepts an unknown protocol
/// id. Every finding is returned so the import screen can show a precise
/// report identifying the affected question.
class ImportParser {
  const ImportParser();

  /// Parses [raw]. Never throws for bad input; a malformed payload comes back
  /// as an [ImportPreview] with `hasFatal == true`.
  ImportPreview parse(String raw) {
    final String text = stripCodeFences(raw).trim();
    if (text.isEmpty) {
      return ImportPreview.fatal(
        const ImportIssue(
          code: ImportIssueCode.emptyInput,
          severity: ImportIssueSeverity.error,
        ),
      );
    }

    final Object? decoded;
    try {
      decoded = jsonDecode(text);
    } on FormatException catch (error) {
      return ImportPreview.fatal(
        ImportIssue(
          code: ImportIssueCode.syntax,
          severity: ImportIssueSeverity.error,
          detail: error.message,
        ),
      );
    }

    if (decoded is! Map) {
      return ImportPreview.fatal(
        const ImportIssue(
          code: ImportIssueCode.notAnObject,
          severity: ImportIssueSeverity.error,
        ),
      );
    }

    final Map<String, Object?> root = _stringKeyed(decoded);
    final Object? rawF = root['f'];
    final Object? rawFormat = root['format'];
    final bool kq2Signature = rawF == AppConstants.importProtocolIdKq2;
    final bool legacySignature = rawFormat == AppConstants.importProtocolId;

    if (kq2Signature && legacySignature) {
      return _formatFailure(
        'conflicting f=KQ2 and format=KHIARATI_MCQ_V1',
      );
    }
    if (kq2Signature) return _parseKq2(root);
    if (legacySignature) return _parseLegacy(root);

    if (rawF != null) return _formatFailure('$rawF');
    if (rawFormat != null) return _formatFailure('$rawFormat');
    if (root.containsKey('title') || root.containsKey('questions')) {
      return _formatFailure('missing format KHIARATI_MCQ_V1');
    }
    if (root.containsKey('n') ||
        root.containsKey('q') ||
        root.containsKey('l')) {
      return _formatFailure('missing f KQ2');
    }
    return _formatFailure('');
  }

  ImportPreview _formatFailure(String detail) {
    return ImportPreview.fatal(
      ImportIssue(
        code: ImportIssueCode.formatId,
        severity: ImportIssueSeverity.error,
        detail: detail,
      ),
    );
  }

  ImportPreview _unsupportedLanguageFailure(Object? raw) {
    return ImportPreview.fatal(
      ImportIssue(
        code: ImportIssueCode.unsupportedLanguage,
        severity: ImportIssueSeverity.error,
        detail: raw is String ? raw : '$raw',
      ),
    );
  }

  /// Returns the normalized supported language, or null when [raw] is
  /// unsupported. A missing/null language defaults to English for backward
  /// compatibility with existing payloads.
  String? _parseLanguage(Object? raw) {
    if (raw == null) return 'en';
    if (raw is! String) return null;
    final String normalized = raw.trim().toLowerCase();
    if (normalized == 'ar' || normalized == 'en' || normalized == 'mixed') {
      return normalized;
    }
    return null;
  }

  // -------------------------------------------------------------------------
  // KQ2 — compact default format
  // -------------------------------------------------------------------------

  ImportPreview _parseKq2(Map<String, Object?> root) {
    if (root['f'] != AppConstants.importProtocolIdKq2) {
      return _formatFailure('${root['f']}');
    }

    final String title = _string(root['n'])?.trim() ?? '';
    if (title.isEmpty) {
      return ImportPreview.fatal(
        const ImportIssue(
          code: ImportIssueCode.missingTitle,
          severity: ImportIssueSeverity.error,
        ),
      );
    }

    final String? language = _parseLanguage(root['l']);
    if (language == null) return _unsupportedLanguageFailure(root['l']);

    final Object? rawQuestions = root['q'];
    if (rawQuestions is! List || rawQuestions.isEmpty) {
      return ImportPreview.fatal(
        const ImportIssue(
          code: ImportIssueCode.noQuestions,
          severity: ImportIssueSeverity.error,
        ),
      );
    }

    final List<ImportIssue> issues = <ImportIssue>[];
    final List<ParsedQuestion> valid = <ParsedQuestion>[];
    final List<String> duplicateIds = <String>[];
    final Set<String> seenIds = <String>{};

    for (int i = 0; i < rawQuestions.length; i++) {
      final int index = i + 1; // 1-based for humans
      final Object? item = rawQuestions[i];
      if (item is! Map) {
        issues.add(
          ImportIssue(
            code: ImportIssueCode.questionNotObject,
            severity: ImportIssueSeverity.error,
            questionIndex: index,
          ),
        );
        continue;
      }
      final Map<String, Object?> q = _stringKeyed(item);

      final String? id = _idOf(q['i']);
      if (id == null || id.trim().isEmpty) {
        issues.add(
          ImportIssue(
            code: ImportIssueCode.missingQuestionId,
            severity: ImportIssueSeverity.error,
            questionIndex: index,
          ),
        );
        continue;
      }

      if (!seenIds.add(id)) {
        duplicateIds.add(id);
        issues.add(
          ImportIssue(
            code: ImportIssueCode.duplicateId,
            severity: ImportIssueSeverity.error,
            questionIndex: index,
            questionId: id,
          ),
        );
        continue;
      }

      final List<ImportIssue> local = <ImportIssue>[];
      final String questionText = _string(q['t'])?.trim() ?? '';
      if (questionText.isEmpty) {
        local.add(
          ImportIssue(
            code: ImportIssueCode.missingQuestionText,
            severity: ImportIssueSeverity.error,
            questionIndex: index,
            questionId: id,
          ),
        );
      }

      final List<String> options = _kq2OptionsOf(q['o'], index, id, local);
      final int? correctIndex =
          _kq2CorrectIndexOf(q['a'], options, index, id, local);

      final String explanation = _string(q['e'])?.trim() ?? '';
      if (explanation.isEmpty) {
        local.add(
          ImportIssue(
            code: ImportIssueCode.missingExplanation,
            severity: ImportIssueSeverity.error,
            questionIndex: index,
            questionId: id,
          ),
        );
      }

      issues.addAll(local);
      if (local.any((ImportIssue e) => e.isError)) {
        continue;
      }

      valid.add(
        ParsedQuestion(
          externalId: id,
          text: questionText,
          options: options,
          correctAnswerIndex: correctIndex!,
          explanation: explanation,
          sourceIndex: index,
        ),
      );
    }

    return ImportPreview(
      title: title,
      language: language,
      description: '',
      totalQuestions: rawQuestions.length,
      validQuestions: valid,
      issues: issues,
      duplicateIds: duplicateIds,
      hasFatal: false,
    );
  }

  /// Reads `o`: at least two unique non-empty strings.
  List<String> _kq2OptionsOf(
    Object? raw,
    int index,
    String id,
    List<ImportIssue> local,
  ) {
    if (raw is! List || raw.length < 2) {
      local.add(
        ImportIssue(
          code: ImportIssueCode.tooFewOptions,
          severity: ImportIssueSeverity.error,
          questionIndex: index,
          questionId: id,
        ),
      );
      return const <String>[];
    }
    final List<String> options = <String>[];
    final Set<String> seen = <String>{};
    for (final Object? option in raw) {
      if (option is! String || option.trim().isEmpty) {
        local.add(
          ImportIssue(
            code: ImportIssueCode.emptyOption,
            severity: ImportIssueSeverity.error,
            questionIndex: index,
            questionId: id,
          ),
        );
        continue;
      }
      final String trimmed = option.trim();
      if (!seen.add(trimmed)) {
        local.add(
          ImportIssue(
            code: ImportIssueCode.duplicateOption,
            severity: ImportIssueSeverity.error,
            questionIndex: index,
            questionId: id,
            detail: trimmed,
          ),
        );
        continue;
      }
      options.add(trimmed);
    }
    return options;
  }

  /// Resolves `a`: the exact text of one option. Never guesses and never
  /// accepts an index or a near match.
  int? _kq2CorrectIndexOf(
    Object? raw,
    List<String> options,
    int index,
    String id,
    List<ImportIssue> local,
  ) {
    if (raw is String) {
      final String answer = raw.trim();
      final int match = options.indexOf(answer);
      if (match != -1) return match;
    }
    local.add(
      ImportIssue(
        code: ImportIssueCode.badCorrectAnswer,
        severity: ImportIssueSeverity.error,
        questionIndex: index,
        questionId: id,
        detail: raw is String ? raw : '',
      ),
    );
    return null;
  }

  // -------------------------------------------------------------------------
  // Legacy KHIARATI_MCQ_V1 — kept for backward compatibility
  // -------------------------------------------------------------------------

  ImportPreview _parseLegacy(Map<String, Object?> root) {
    final String format = _string(root['format']) ?? '';
    if (format != AppConstants.importProtocolId) {
      return ImportPreview.fatal(
        ImportIssue(
          code: ImportIssueCode.formatId,
          severity: ImportIssueSeverity.error,
          detail: format,
        ),
      );
    }

    final String title = _string(root['title'])?.trim() ?? '';
    if (title.isEmpty) {
      return ImportPreview.fatal(
        const ImportIssue(
          code: ImportIssueCode.missingTitle,
          severity: ImportIssueSeverity.error,
        ),
      );
    }

    final String? language = _parseLanguage(root['language']);
    if (language == null) {
      return _unsupportedLanguageFailure(root['language']);
    }

    final Object? rawDescription = root['description'];
    if (rawDescription != null && rawDescription is! String) {
      return ImportPreview.fatal(
        const ImportIssue(
          code: ImportIssueCode.invalidField,
          severity: ImportIssueSeverity.error,
          detail: 'description',
        ),
      );
    }
    final String description = (rawDescription as String?)?.trim() ?? '';

    final Object? rawQuestions = root['questions'];
    if (rawQuestions is! List || rawQuestions.isEmpty) {
      return ImportPreview.fatal(
        const ImportIssue(
          code: ImportIssueCode.noQuestions,
          severity: ImportIssueSeverity.error,
        ),
      );
    }

    final List<ImportIssue> issues = <ImportIssue>[];
    final List<ParsedQuestion> valid = <ParsedQuestion>[];
    final List<String> duplicateIds = <String>[];
    final Set<String> seenIds = <String>{};

    for (int i = 0; i < rawQuestions.length; i++) {
      final int index = i + 1; // 1-based for humans
      final Object? item = rawQuestions[i];
      if (item is! Map) {
        issues.add(
          ImportIssue(
            code: ImportIssueCode.questionNotObject,
            severity: ImportIssueSeverity.error,
            questionIndex: index,
          ),
        );
        continue;
      }
      final Map<String, Object?> q = _stringKeyed(item);

      final String? id = _idOf(q['id']);
      if (id == null || id.trim().isEmpty) {
        issues.add(
          ImportIssue(
            code: ImportIssueCode.missingQuestionId,
            severity: ImportIssueSeverity.error,
            questionIndex: index,
          ),
        );
        continue;
      }

      if (!seenIds.add(id)) {
        duplicateIds.add(id);
        issues.add(
          ImportIssue(
            code: ImportIssueCode.duplicateId,
            severity: ImportIssueSeverity.error,
            questionIndex: index,
            questionId: id,
          ),
        );
        continue;
      }

      final List<ImportIssue> local = <ImportIssue>[];
      final String questionText = _string(q['question'])?.trim() ?? '';
      if (questionText.isEmpty) {
        local.add(
          ImportIssue(
            code: ImportIssueCode.missingQuestionText,
            severity: ImportIssueSeverity.error,
            questionIndex: index,
            questionId: id,
          ),
        );
      }

      final List<String> options =
          _legacyOptionsOf(q['options'], index, id, local);

      final int? correctIndex =
          _legacyCorrectIndexOf(q, options, index, id, local);

      final Object? rawExplanation = q['explanation'];
      String explanation = '';
      if (rawExplanation != null) {
        if (rawExplanation is String) {
          explanation = rawExplanation.trim();
        } else {
          local.add(
            ImportIssue(
              code: ImportIssueCode.invalidField,
              severity: ImportIssueSeverity.error,
              questionIndex: index,
              questionId: id,
              detail: 'explanation',
            ),
          );
        }
      }

      final Object? rawTopic = q['topic'];
      String topic = '';
      if (rawTopic != null) {
        if (rawTopic is String) {
          topic = rawTopic.trim();
        } else {
          local.add(
            ImportIssue(
              code: ImportIssueCode.invalidField,
              severity: ImportIssueSeverity.error,
              questionIndex: index,
              questionId: id,
              detail: 'topic',
            ),
          );
        }
      }

      // Difficulty is metadata: an unknown label is reported as a warning and
      // the question is still imported, marked unspecified. A wrong type is an
      // error and rejects the question.
      QuestionDifficulty difficulty = QuestionDifficulty.unspecified;
      final Object? rawDifficulty = q['difficulty'];
      if (rawDifficulty != null) {
        if (rawDifficulty is! String) {
          local.add(
            ImportIssue(
              code: ImportIssueCode.invalidField,
              severity: ImportIssueSeverity.error,
              questionIndex: index,
              questionId: id,
              detail: 'difficulty',
            ),
          );
        } else if (QuestionDifficulty.isValidProtocolValue(rawDifficulty)) {
          difficulty = QuestionDifficulty.fromName(rawDifficulty);
        } else {
          issues.add(
            ImportIssue(
              code: ImportIssueCode.badDifficulty,
              severity: ImportIssueSeverity.warning,
              questionIndex: index,
              questionId: id,
              detail: rawDifficulty,
            ),
          );
        }
      }

      issues.addAll(local);
      if (local.any((ImportIssue e) => e.isError)) {
        continue;
      }

      valid.add(
        ParsedQuestion(
          externalId: id,
          text: questionText,
          options: options,
          correctAnswerIndex: correctIndex!,
          explanation: explanation,
          topic: topic,
          difficulty: difficulty,
          sourceIndex: index,
        ),
      );
    }

    return ImportPreview(
      title: title,
      language: language,
      description: description,
      totalQuestions: rawQuestions.length,
      validQuestions: valid,
      issues: issues,
      duplicateIds: duplicateIds,
      hasFatal: false,
    );
  }

  /// Removes a single leading/trailing Markdown code fence if present, so a
  /// user can paste AI output that still has ```json around it. Only one
  /// outer fence is removed; the JSON inside is still fully validated.
  String stripCodeFences(String raw) {
    String text = raw.trim();
    if (!text.startsWith('```')) return raw;
    final int firstNewline = text.indexOf('\n');
    if (firstNewline == -1) return raw;
    text = text.substring(firstNewline + 1);
    final int lastFence = text.lastIndexOf('```');
    if (lastFence != -1) {
      text = text.substring(0, lastFence);
    }
    return text;
  }

  List<String> _legacyOptionsOf(
    Object? raw,
    int index,
    String id,
    List<ImportIssue> local,
  ) {
    if (raw is! List || raw.length < 2) {
      local.add(
        ImportIssue(
          code: ImportIssueCode.tooFewOptions,
          severity: ImportIssueSeverity.error,
          questionIndex: index,
          questionId: id,
        ),
      );
      return const <String>[];
    }
    final List<String> options = <String>[];
    final Set<String> seen = <String>{};
    for (final Object? option in raw) {
      if (option is! String || option.trim().isEmpty) {
        local.add(
          ImportIssue(
            code: ImportIssueCode.emptyOption,
            severity: ImportIssueSeverity.error,
            questionIndex: index,
            questionId: id,
          ),
        );
        continue;
      }
      final String trimmed = option.trim();
      if (!seen.add(trimmed)) {
        local.add(
          ImportIssue(
            code: ImportIssueCode.duplicateOption,
            severity: ImportIssueSeverity.error,
            questionIndex: index,
            questionId: id,
            detail: trimmed,
          ),
        );
        continue;
      }
      options.add(trimmed);
    }
    return options;
  }

  /// Resolves the correct answer from `correctAnswerIndex`, or from a
  /// `correctAnswer` string matched exactly against an option. Never guesses.
  int? _legacyCorrectIndexOf(
    Map<String, Object?> q,
    List<String> options,
    int index,
    String id,
    List<ImportIssue> local,
  ) {
    final Object? rawIndex = q['correctAnswerIndex'];
    int? resolved;
    if (rawIndex is int) {
      resolved = rawIndex;
    } else if (rawIndex is num && rawIndex == rawIndex.roundToDouble()) {
      resolved = rawIndex.toInt();
    }

    if (resolved == null) {
      final Object? rawAnswer = q['correctAnswer'];
      if (rawAnswer is String) {
        final int match = options.indexOf(rawAnswer.trim());
        if (match != -1) {
          resolved = match;
        }
      }
    }

    if (resolved == null || resolved < 0 || resolved >= options.length) {
      local.add(
        ImportIssue(
          code: ImportIssueCode.badCorrectIndex,
          severity: ImportIssueSeverity.error,
          questionIndex: index,
          questionId: id,
        ),
      );
      return null;
    }
    return resolved;
  }

  String? _string(Object? value) => value is String ? value : null;

  String? _idOf(Object? value) {
    if (value is String) return value;
    if (value is int) return '$value';
    return null;
  }

  Map<String, Object?> _stringKeyed(Map<Object?, Object?> map) => map.map(
        (Object? key, Object? value) =>
            MapEntry<String, Object?>('$key', value),
      );
}
