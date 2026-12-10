import 'dart:convert';

import '../../core/constants/app_constants.dart';
import '../entities/question_difficulty.dart';
import 'import_models.dart';

/// Reads and validates a `KHIARATI_MCQ_V1` payload.
///
/// The parser is deliberately strict: it never invents a correct answer, never
/// silently drops a malformed question, and never accepts a wrong protocol id.
/// Every finding is returned so the import screen can show a precise report.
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

    final Map<String, Object?> root = decoded.map(
      (Object? key, Object? value) => MapEntry<String, Object?>('$key', value),
    );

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
      final Map<String, Object?> q = item.map(
        (Object? key, Object? value) =>
            MapEntry<String, Object?>('$key', value),
      );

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

      final List<String> options = _optionsOf(q['options'], index, id, local);

      final int? correctIndex = _correctIndexOf(q, options, index, id, local);

      // Difficulty is metadata: an unknown label is reported as a warning and
      // the question is still imported, marked unspecified.
      QuestionDifficulty difficulty = QuestionDifficulty.unspecified;
      final Object? rawDifficulty = q['difficulty'];
      if (rawDifficulty != null) {
        if (rawDifficulty is String &&
            QuestionDifficulty.isValidProtocolValue(rawDifficulty)) {
          difficulty = QuestionDifficulty.fromName(rawDifficulty);
        } else {
          issues.add(
            ImportIssue(
              code: ImportIssueCode.badDifficulty,
              severity: ImportIssueSeverity.warning,
              questionIndex: index,
              questionId: id,
              detail: '$rawDifficulty',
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
          explanation: _string(q['explanation'])?.trim() ?? '',
          topic: _string(q['topic'])?.trim() ?? '',
          difficulty: difficulty,
          sourceIndex: index,
        ),
      );
    }

    return ImportPreview(
      title: title,
      language: _languageOf(root['language']),
      description: _string(root['description'])?.trim() ?? '',
      totalQuestions: rawQuestions.length,
      validQuestions: valid,
      issues: issues,
      duplicateIds: duplicateIds,
      hasFatal: false,
    );
  }

  /// Removes a single leading/trailing Markdown code fence if present, so a
  /// user can paste ChatGPT output that still has ```json around it. Only one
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

  List<String> _optionsOf(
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
      options.add(option.trim());
    }
    return options;
  }

  /// Resolves the correct answer from `correctAnswerIndex`, or from a
  /// `correctAnswer` string matched exactly against an option. Never guesses.
  int? _correctIndexOf(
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

  String _languageOf(Object? raw) {
    final String value = (_string(raw) ?? '').trim().toLowerCase();
    if (value.startsWith('ar')) return 'ar';
    if (value.startsWith('en')) return 'en';
    return value.isEmpty ? 'en' : value;
  }

  String? _string(Object? value) => value is String ? value : null;

  String? _idOf(Object? value) {
    if (value is String) return value;
    if (value is int) return '$value';
    return null;
  }
}
