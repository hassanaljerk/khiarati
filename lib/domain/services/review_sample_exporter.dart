import 'dart:convert';

import '../entities/question.dart';

/// Builds the Phase 6 manual-review sample export (at most 30 questions) from
/// stored bank questions. External ids preserve source item/page traceability.
class ReviewSampleExporter {
  const ReviewSampleExporter._();

  static const int defaultLimit = 30;

  static String buildJson({
    required List<Question> questions,
    required String bankTitle,
    DateTime? exportedAt,
    int limit = defaultLimit,
  }) {
    final int safeLimit = limit < 1 ? 1 : limit;
    final List<Question> sample = questions
        .where((Question question) => !question.isDeleted)
        .take(safeLimit)
        .toList(growable: false);
    return const JsonEncoder.withIndent('  ').convert(<String, Object?>{
      'bank': bankTitle,
      'exportedAt': (exportedAt ?? DateTime.now()).toIso8601String(),
      'count': sample.length,
      'questions': <Map<String, Object?>>[
        for (final Question question in sample)
          <String, Object?>{
            'externalId': question.externalId,
            'type': question.type.name,
            'question': question.text,
            'options': <String>[
              for (final QuestionOption option in question.options) option.text,
            ],
            'correctAnswer': question.answerText.trim().isNotEmpty
                ? question.answerText.trim()
                : (question.correctAnswerText ?? ''),
            'explanation': question.explanation,
            'learningObjective': question.learningObjective,
          },
      ],
    });
  }
}
