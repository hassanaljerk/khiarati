import 'dart:convert';

import '../../core/constants/app_constants.dart';
import '../entities/question_difficulty.dart';
import 'import_models.dart';
import 'import_validation.dart';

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
    if (raw.length > ImportLimits.maxPayloadCharacters) {
      return _limitFailure('payload too large');
    }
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

  ImportPreview _fieldFailure(String field) {
    return ImportPreview.fatal(
      ImportIssue(
        code: ImportIssueCode.invalidField,
        severity: ImportIssueSeverity.error,
        detail: field,
      ),
    );
  }

  ImportPreview _limitFailure(String detail) {
    return ImportPreview.fatal(
      ImportIssue(
        code: ImportIssueCode.limitExceeded,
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

    final Object? rawTitle = root['n'];
    if (rawTitle != null && rawTitle is! String) return _fieldFailure('n');
    final String title = (rawTitle as String?)?.trim() ?? '';
    if (title.isEmpty) {
      return ImportPreview.fatal(
        const ImportIssue(
          code: ImportIssueCode.missingTitle,
          severity: ImportIssueSeverity.error,
        ),
      );
    }
    if (title.length > ImportLimits.maxTitleLength) {
      return _limitFailure('title too long');
    }

    final String? language = _parseLanguage(root['l']);
    if (language == null) return _unsupportedLanguageFailure(root['l']);

    final Object? rawQuestions = root['q'];
    if (rawQuestions == null) {
      return ImportPreview.fatal(
        const ImportIssue(
          code: ImportIssueCode.noQuestions,
          severity: ImportIssueSeverity.error,
        ),
      );
    }
    if (rawQuestions is! List) return _fieldFailure('q');
    if (rawQuestions.isEmpty) {
      return ImportPreview.fatal(
        const ImportIssue(
          code: ImportIssueCode.noQuestions,
          severity: ImportIssueSeverity.error,
        ),
      );
    }
    if (rawQuestions.length > ImportLimits.maxQuestions) {
      return _limitFailure('too many questions');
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
      if (id == null || id.isEmpty) {
        issues.add(
          ImportIssue(
            code: ImportIssueCode.missingQuestionId,
            severity: ImportIssueSeverity.error,
            questionIndex: index,
          ),
        );
        continue;
      }
      if (id.length > ImportLimits.maxExternalIdLength) {
        issues.add(
          ImportIssue(
            code: ImportIssueCode.limitExceeded,
            severity: ImportIssueSeverity.error,
            questionIndex: index,
            questionId: id,
            detail: 'question id too long',
          ),
        );
        continue;
      }

      final List<ImportIssue> local = <ImportIssue>[];
      final Object? rawText = q['t'];
      String questionText = '';
      if (rawText != null && rawText is! String) {
        local.add(
          ImportIssue(
            code: ImportIssueCode.invalidField,
            severity: ImportIssueSeverity.error,
            questionIndex: index,
            questionId: id,
            detail: 't',
          ),
        );
      } else {
        questionText = (rawText as String?)?.trim() ?? '';
        if (questionText.isEmpty) {
          local.add(
            ImportIssue(
              code: ImportIssueCode.missingQuestionText,
              severity: ImportIssueSeverity.error,
              questionIndex: index,
              questionId: id,
            ),
          );
        } else if (questionText.length > ImportLimits.maxQuestionTextLength) {
          local.add(
            ImportIssue(
              code: ImportIssueCode.limitExceeded,
              severity: ImportIssueSeverity.error,
              questionIndex: index,
              questionId: id,
              detail: 'question text too long',
            ),
          );
        }
      }

      final List<String> options = _kq2OptionsOf(q['o'], index, id, local);
      final int? correctIndex =
          _kq2CorrectIndexOf(q['a'], options, index, id, local);

      final Object? rawExplanation = q['e'];
      String explanation = '';
      if (rawExplanation != null && rawExplanation is! String) {
        local.add(
          ImportIssue(
            code: ImportIssueCode.invalidField,
            severity: ImportIssueSeverity.error,
            questionIndex: index,
            questionId: id,
            detail: 'e',
          ),
        );
      } else {
        explanation = (rawExplanation as String?)?.trim() ?? '';
        if (explanation.isEmpty) {
          local.add(
            ImportIssue(
              code: ImportIssueCode.missingExplanation,
              severity: ImportIssueSeverity.error,
              questionIndex: index,
              questionId: id,
            ),
          );
        } else if (explanation.length > ImportLimits.maxExplanationLength) {
          local.add(
            ImportIssue(
              code: ImportIssueCode.limitExceeded,
              severity: ImportIssueSeverity.error,
              questionIndex: index,
              questionId: id,
              detail: 'explanation too long',
            ),
          );
        }
      }

      issues.addAll(local);
      if (local.any((ImportIssue e) => e.isError)) {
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
            detail: id,
          ),
        );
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
    if (raw is! List) {
      local.add(
        ImportIssue(
          code: ImportIssueCode.invalidField,
          severity: ImportIssueSeverity.error,
          questionIndex: index,
          questionId: id,
          detail: 'o',
        ),
      );
      return const <String>[];
    }
    if (raw.length < 2) {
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
      if (option is! String) {
        local.add(
          ImportIssue(
            code: ImportIssueCode.invalidField,
            severity: ImportIssueSeverity.error,
            questionIndex: index,
            questionId: id,
            detail: 'o',
          ),
        );
        continue;
      }
      final String trimmed = option.trim();
      if (trimmed.isEmpty) {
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
      if (trimmed.length > ImportLimits.maxOptionTextLength) {
        local.add(
          ImportIssue(
            code: ImportIssueCode.limitExceeded,
            severity: ImportIssueSeverity.error,
            questionIndex: index,
            questionId: id,
            detail: 'option text too long',
          ),
        );
        continue;
      }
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

    final Object? rawTitle = root['title'];
    if (rawTitle != null && rawTitle is! String) {
      return _fieldFailure('title');
    }
    final String title = (rawTitle as String?)?.trim() ?? '';
    if (title.isEmpty) {
      return ImportPreview.fatal(
        const ImportIssue(
          code: ImportIssueCode.missingTitle,
          severity: ImportIssueSeverity.error,
        ),
      );
    }
    if (title.length > ImportLimits.maxTitleLength) {
      return _limitFailure('title too long');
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
    if (description.length > ImportLimits.maxDescriptionLength) {
      return _limitFailure('description too long');
    }

    final Object? rawQuestions = root['questions'];
    if (rawQuestions == null) {
      return ImportPreview.fatal(
        const ImportIssue(
          code: ImportIssueCode.noQuestions,
          severity: ImportIssueSeverity.error,
        ),
      );
    }
    if (rawQuestions is! List) return _fieldFailure('questions');
    if (rawQuestions.isEmpty) {
      return ImportPreview.fatal(
        const ImportIssue(
          code: ImportIssueCode.noQuestions,
          severity: ImportIssueSeverity.error,
        ),
      );
    }
    if (rawQuestions.length > ImportLimits.maxQuestions) {
      return _limitFailure('too many questions');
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
      if (id == null || id.isEmpty) {
        issues.add(
          ImportIssue(
            code: ImportIssueCode.missingQuestionId,
            severity: ImportIssueSeverity.error,
            questionIndex: index,
          ),
        );
        continue;
      }
      if (id.length > ImportLimits.maxExternalIdLength) {
        issues.add(
          ImportIssue(
            code: ImportIssueCode.limitExceeded,
            severity: ImportIssueSeverity.error,
            questionIndex: index,
            questionId: id,
            detail: 'question id too long',
          ),
        );
        continue;
      }

      final List<ImportIssue> local = <ImportIssue>[];
      final Object? rawQuestionText = q['question'];
      String questionText = '';
      if (rawQuestionText != null && rawQuestionText is! String) {
        local.add(
          ImportIssue(
            code: ImportIssueCode.invalidField,
            severity: ImportIssueSeverity.error,
            questionIndex: index,
            questionId: id,
            detail: 'question',
          ),
        );
      } else {
        questionText = (rawQuestionText as String?)?.trim() ?? '';
        if (questionText.isEmpty) {
          local.add(
            ImportIssue(
              code: ImportIssueCode.missingQuestionText,
              severity: ImportIssueSeverity.error,
              questionIndex: index,
              questionId: id,
            ),
          );
        } else if (questionText.length > ImportLimits.maxQuestionTextLength) {
          local.add(
            ImportIssue(
              code: ImportIssueCode.limitExceeded,
              severity: ImportIssueSeverity.error,
              questionIndex: index,
              questionId: id,
              detail: 'question text too long',
            ),
          );
        }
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
          if (explanation.length > ImportLimits.maxExplanationLength) {
            local.add(
              ImportIssue(
                code: ImportIssueCode.limitExceeded,
                severity: ImportIssueSeverity.error,
                questionIndex: index,
                questionId: id,
                detail: 'explanation too long',
              ),
            );
          }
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
          if (topic.length > ImportLimits.maxTopicLength) {
            local.add(
              ImportIssue(
                code: ImportIssueCode.limitExceeded,
                severity: ImportIssueSeverity.error,
                questionIndex: index,
                questionId: id,
                detail: 'topic too long',
              ),
            );
          }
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
      ImportIssue? difficultyWarning;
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
          difficultyWarning = ImportIssue(
            code: ImportIssueCode.badDifficulty,
            severity: ImportIssueSeverity.warning,
            questionIndex: index,
            questionId: id,
            detail: rawDifficulty,
          );
        }
      }

      issues.addAll(local);
      if (local.any((ImportIssue e) => e.isError)) {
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
            detail: id,
          ),
        );
        continue;
      }
      if (difficultyWarning != null) issues.add(difficultyWarning);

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
    if (raw is! List) {
      local.add(
        ImportIssue(
          code: ImportIssueCode.invalidField,
          severity: ImportIssueSeverity.error,
          questionIndex: index,
          questionId: id,
          detail: 'options',
        ),
      );
      return const <String>[];
    }
    if (raw.length < 2) {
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
      if (option is! String) {
        local.add(
          ImportIssue(
            code: ImportIssueCode.invalidField,
            severity: ImportIssueSeverity.error,
            questionIndex: index,
            questionId: id,
            detail: 'options',
          ),
        );
        continue;
      }
      final String trimmed = option.trim();
      if (trimmed.isEmpty) {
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
      if (trimmed.length > ImportLimits.maxOptionTextLength) {
        local.add(
          ImportIssue(
            code: ImportIssueCode.limitExceeded,
            severity: ImportIssueSeverity.error,
            questionIndex: index,
            questionId: id,
            detail: 'option text too long',
          ),
        );
        continue;
      }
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
  /// If both fields are present they must agree.
  int? _legacyCorrectIndexOf(
    Map<String, Object?> q,
    List<String> options,
    int index,
    String id,
    List<ImportIssue> local,
  ) {
    final Object? rawIndex = q['correctAnswerIndex'];
    int? resolved;
    if (rawIndex != null) {
      if (rawIndex is int) {
        resolved = rawIndex;
      } else if (rawIndex is num && rawIndex == rawIndex.roundToDouble()) {
        resolved = rawIndex.toInt();
      } else {
        local.add(
          ImportIssue(
            code: ImportIssueCode.invalidField,
            severity: ImportIssueSeverity.error,
            questionIndex: index,
            questionId: id,
            detail: 'correctAnswerIndex',
          ),
        );
        return null;
      }
      if (resolved < 0 || resolved >= options.length) {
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
    }

    final Object? rawAnswer = q['correctAnswer'];
    if (rawAnswer != null) {
      if (rawAnswer is! String) {
        local.add(
          ImportIssue(
            code: ImportIssueCode.invalidField,
            severity: ImportIssueSeverity.error,
            questionIndex: index,
            questionId: id,
            detail: 'correctAnswer',
          ),
        );
        return null;
      }
      final String answer = rawAnswer.trim();
      final int answerIndex = options.indexOf(answer);
      if (answerIndex == -1) {
        local.add(
          ImportIssue(
            code: ImportIssueCode.badCorrectAnswer,
            severity: ImportIssueSeverity.error,
            questionIndex: index,
            questionId: id,
            detail: answer,
          ),
        );
        return null;
      }
      if (resolved != null && resolved != answerIndex) {
        local.add(
          ImportIssue(
            code: ImportIssueCode.badCorrectAnswer,
            severity: ImportIssueSeverity.error,
            questionIndex: index,
            questionId: id,
            detail: answer,
          ),
        );
        return null;
      }
      resolved = answerIndex;
    }

    if (resolved == null) {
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
    if (value is String) return value.trim();
    if (value is int) return '$value';
    return null;
  }

  Map<String, Object?> _stringKeyed(Map<Object?, Object?> map) => map.map(
        (Object? key, Object? value) =>
            MapEntry<String, Object?>('$key', value),
      );
}
