import 'dart:convert';

import '../entities/ai_generated_question.dart';
import '../entities/ai_question_type.dart';
import '../entities/knowledge_map.dart';
import 'generated_questions_parser.dart';

/// One question sent to the independent Phase 5 verifier. It deliberately
/// excludes the marked answer and explanation.
class VerificationQuestion {
  const VerificationQuestion({
    required this.questionId,
    required this.question,
    required this.options,
    required this.sourceItem,
  });

  final String questionId;
  final String question;
  final List<String> options;
  final KnowledgeItem sourceItem;
}

class VerificationCheck {
  const VerificationCheck({
    required this.questionId,
    required this.answer,
    required this.multipleCorrect,
    required this.sourceSupports,
    required this.reason,
  });

  final String questionId;
  final String answer;
  final bool multipleCorrect;
  final bool sourceSupports;
  final String reason;
}

class VerificationParseResult {
  const VerificationParseResult({
    required this.checks,
    required this.issues,
  });

  final Map<String, VerificationCheck> checks;
  final List<String> issues;

  bool get isValid => issues.isEmpty && checks.isNotEmpty;
}

/// Pure Phase 5 model-check prompt, schema, parser and decision rules.
class QuestionVerifier {
  const QuestionVerifier._();

  static const String promptVersion = 'question-verifier-v1';

  static const Map<String, Object?> responseSchema = <String, Object?>{
    'type': 'object',
    'properties': <String, Object?>{
      'checks': <String, Object?>{
        'type': 'array',
        'items': <String, Object?>{
          'type': 'object',
          'properties': <String, Object?>{
            'questionId': <String, Object?>{'type': 'string'},
            'answer': <String, Object?>{'type': 'string'},
            'multipleCorrect': <String, Object?>{'type': 'boolean'},
            'sourceSupports': <String, Object?>{'type': 'boolean'},
            'reason': <String, Object?>{'type': 'string'},
          },
          'required': <String>[
            'questionId',
            'answer',
            'multipleCorrect',
            'sourceSupports',
            'reason',
          ],
          'additionalProperties': false,
        },
      },
    },
    'required': <String>['checks'],
    'additionalProperties': false,
  };

  static String buildPrompt(List<VerificationQuestion> questions) {
    final StringBuffer buffer = StringBuffer();
    buffer.writeln('INDEPENDENT QUESTION VERIFICATION ($promptVersion)');
    buffer.writeln(
      'Independently answer each question using ONLY its supplied source item. '
      'The marked answer and explanation are intentionally NOT provided. Do '
      'not assume any answer is correct.',
    );
    buffer.writeln();
    buffer.writeln('RULES');
    buffer.writeln(
      '1. For multiple-choice/True-False questions choose one exact option '
      'text from the supplied options. For open questions give a concise exact '
      'answer.',
    );
    buffer.writeln(
      '2. Set multipleCorrect=true if more than one option could be correct or '
      'the question is ambiguous.',
    );
    buffer.writeln(
      '3. Set sourceSupports=true only when the supplied source item directly '
      'supports the question and its answer.',
    );
    buffer.writeln(
      '4. Return one check per supplied questionId, with the same questionId. '
      'Never invent a questionId. Return JSON only.',
    );
    for (final VerificationQuestion question in questions) {
      buffer.writeln();
      buffer.writeln('QUESTION ${question.questionId}');
      buffer.writeln('Question: ${question.question}');
      if (question.options.isNotEmpty) {
        buffer.writeln('Options:');
        for (final String option in question.options) {
          buffer.writeln('- $option');
        }
      } else {
        buffer.writeln('Options: (open answer)');
      }
      buffer.writeln('Source item:');
      buffer.writeln(
        '- itemId: ${question.sourceItem.id} | page: ${question.sourceItem.page} '
        '| kind: ${question.sourceItem.kind}',
      );
      buffer.writeln('  statement: ${question.sourceItem.statement}');
      buffer.writeln('  quote: ${question.sourceItem.quote}');
    }
    buffer.writeln();
    buffer.writeln(
      'Return {"checks":[{"questionId":"...","answer":"...",'
      '"multipleCorrect":false,"sourceSupports":true,"reason":""}]}',
    );
    return buffer.toString();
  }

  static VerificationParseResult parse(
    String raw, {
    required Set<String> expectedIds,
  }) {
    final Object? decoded;
    try {
      decoded = jsonDecode(extractJsonObject(raw));
    } on FormatException {
      return const VerificationParseResult(
        checks: <String, VerificationCheck>{},
        issues: <String>['Verifier response was not valid JSON.'],
      );
    }
    if (decoded is! Map) {
      return const VerificationParseResult(
        checks: <String, VerificationCheck>{},
        issues: <String>['Verifier response was not a JSON object.'],
      );
    }
    final Object? rawChecks = decoded['checks'];
    if (rawChecks is! List || rawChecks.isEmpty) {
      return const VerificationParseResult(
        checks: <String, VerificationCheck>{},
        issues: <String>['Verifier response did not contain checks.'],
      );
    }
    final Map<String, VerificationCheck> checks = <String, VerificationCheck>{};
    final List<String> issues = <String>[];
    for (final Object? rawCheck in rawChecks) {
      if (rawCheck is! Map) {
        issues.add('Verifier check was not an object.');
        continue;
      }
      final Map<String, Object?> json = rawCheck.cast<String, Object?>();
      final String id = (json['questionId'] as String?)?.trim() ?? '';
      final String answer = (json['answer'] as String?)?.trim() ?? '';
      final Object? multipleCorrect = json['multipleCorrect'];
      final Object? sourceSupports = json['sourceSupports'];
      if (id.isEmpty || !expectedIds.contains(id)) {
        issues.add('Verifier returned an unknown questionId "$id".');
        continue;
      }
      if (checks.containsKey(id)) {
        issues.add('Verifier duplicated questionId "$id".');
        continue;
      }
      if (answer.isEmpty) {
        issues.add('Verifier check $id has no answer.');
        continue;
      }
      if (multipleCorrect is! bool || sourceSupports is! bool) {
        issues.add('Verifier check $id has invalid booleans.');
        continue;
      }
      checks[id] = VerificationCheck(
        questionId: id,
        answer: answer,
        multipleCorrect: multipleCorrect,
        sourceSupports: sourceSupports,
        reason: (json['reason'] as String?)?.trim() ?? '',
      );
    }
    for (final String expected in expectedIds) {
      if (!checks.containsKey(expected)) {
        issues.add('Verifier is missing questionId "$expected".');
      }
    }
    return VerificationParseResult(checks: checks, issues: issues);
  }

  /// Returns null when accepted, otherwise a rejection reason key:
  /// unsupported | ambiguous | mismatch.
  static String? evaluate({
    required AiGeneratedQuestion candidate,
    required VerificationCheck check,
  }) {
    if (!check.sourceSupports) return 'unsupported';
    if (check.multipleCorrect) return 'ambiguous';
    if (candidate.questionType == AiQuestionType.trueFalse) {
      final String? expected = _normalizeBoolean(candidate.answerText);
      final String? actual = _normalizeBoolean(check.answer);
      if (expected != null && actual != null) {
        return expected == actual ? null : 'mismatch';
      }
    }
    final String expected = normalizeVerificationAnswer(candidate.answerText);
    final String actual = normalizeVerificationAnswer(check.answer);
    if (expected.isEmpty || actual.isEmpty || expected != actual) {
      return 'mismatch';
    }
    return null;
  }

  // ---------------------------------------------------------------------
  // Open-answer second check (Accurate mode only, mismatch only).
  // ---------------------------------------------------------------------

  static const String openSecondCheckPromptVersion =
      'question-verifier-open-v1';

  static const Map<String, Object?> openSecondCheckResponseSchema =
      <String, Object?>{
    'type': 'object',
    'properties': <String, Object?>{
      'checks': <String, Object?>{
        'type': 'array',
        'items': <String, Object?>{
          'type': 'object',
          'properties': <String, Object?>{
            'questionId': <String, Object?>{'type': 'string'},
            'originalCorrect': <String, Object?>{'type': 'boolean'},
            'independentCorrect': <String, Object?>{'type': 'boolean'},
            'equivalent': <String, Object?>{'type': 'boolean'},
            'sourceSupports': <String, Object?>{'type': 'boolean'},
            'reason': <String, Object?>{'type': 'string'},
          },
          'required': <String>[
            'questionId',
            'originalCorrect',
            'independentCorrect',
            'equivalent',
            'sourceSupports',
            'reason',
          ],
          'additionalProperties': false,
        },
      },
    },
    'required': <String>['checks'],
    'additionalProperties': false,
  };

  static String buildOpenAnswerSecondCheckPrompt(
    List<OpenAnswerVerificationQuestion> questions,
  ) {
    final StringBuffer buffer = StringBuffer();
    buffer.writeln('OPEN ANSWER SECOND CHECK ($openSecondCheckPromptVersion)');
    buffer.writeln(
      'Two answers to an open-ended question differ textually. Using ONLY the '
      'supplied source item, evaluate BOTH answers independently against the '
      'source. Do not prefer the original answer or the independent answer.',
    );
    buffer.writeln();
    buffer.writeln('RULES');
    buffer.writeln(
      '1. originalCorrect=true only when the original answer is factually '
      'correct according to the source item.',
    );
    buffer.writeln(
      '2. independentCorrect=true only when the independent answer is '
      'factually correct according to the source item.',
    );
    buffer.writeln(
      '3. equivalent=true when the two answers express the same meaning, even '
      'if their wording differs; otherwise false.',
    );
    buffer.writeln(
      '4. sourceSupports=true only when the source item directly supports the '
      'question and its answer.',
    );
    buffer.writeln(
      '5. The original answer may be kept ONLY when sourceSupports=true AND '
      'originalCorrect=true AND independentCorrect=true AND equivalent=true. '
      'If equivalence is not explicitly established (equivalent=false), the '
      'original answer must not pass even when it is correct.',
    );
    buffer.writeln(
      '6. Return one check per questionId. Return JSON only and never invent, '
      'rewrite, or replace either answer.',
    );
    for (final OpenAnswerVerificationQuestion question in questions) {
      buffer.writeln();
      buffer.writeln('QUESTION ${question.questionId}');
      buffer.writeln('Question: ${question.question}');
      buffer.writeln('Original answer: ${question.originalAnswer}');
      buffer.writeln('Independent answer: ${question.independentAnswer}');
      buffer.writeln('Source item:');
      buffer.writeln(
        '- itemId: ${question.sourceItem.id} | page: '
        '${question.sourceItem.page} | kind: ${question.sourceItem.kind}',
      );
      buffer.writeln('  statement: ${question.sourceItem.statement}');
      buffer.writeln('  quote: ${question.sourceItem.quote}');
    }
    buffer.writeln();
    buffer.writeln(
      'Return {"checks":[{"questionId":"...","originalCorrect":true,'
      '"independentCorrect":true,"equivalent":true,"sourceSupports":true,'
      '"reason":""}]}',
    );
    return buffer.toString();
  }

  static OpenAnswerSecondCheckParseResult parseOpenAnswerSecondCheck(
    String raw, {
    required Set<String> expectedIds,
  }) {
    final Object? decoded;
    try {
      decoded = jsonDecode(extractJsonObject(raw));
    } on FormatException {
      return const OpenAnswerSecondCheckParseResult(
        checks: <String, OpenAnswerSecondCheck>{},
        issues: <String>['Second-check response was not valid JSON.'],
      );
    }
    if (decoded is! Map) {
      return const OpenAnswerSecondCheckParseResult(
        checks: <String, OpenAnswerSecondCheck>{},
        issues: <String>['Second-check response was not a JSON object.'],
      );
    }
    final Object? rawChecks = decoded['checks'];
    if (rawChecks is! List || rawChecks.isEmpty) {
      return const OpenAnswerSecondCheckParseResult(
        checks: <String, OpenAnswerSecondCheck>{},
        issues: <String>['Second-check response did not contain checks.'],
      );
    }
    final Map<String, OpenAnswerSecondCheck> checks =
        <String, OpenAnswerSecondCheck>{};
    final List<String> issues = <String>[];
    for (final Object? rawCheck in rawChecks) {
      if (rawCheck is! Map) {
        issues.add('Second check was not an object.');
        continue;
      }
      final Map<String, Object?> json = rawCheck.cast<String, Object?>();
      final String id = (json['questionId'] as String?)?.trim() ?? '';
      final Object? originalCorrect = json['originalCorrect'];
      final Object? independentCorrect = json['independentCorrect'];
      final Object? equivalent = json['equivalent'];
      final Object? sourceSupports = json['sourceSupports'];
      if (id.isEmpty || !expectedIds.contains(id)) {
        issues.add('Second check returned an unknown questionId "$id".');
        continue;
      }
      if (checks.containsKey(id)) {
        issues.add('Second check duplicated questionId "$id".');
        continue;
      }
      if (originalCorrect is! bool ||
          independentCorrect is! bool ||
          equivalent is! bool ||
          sourceSupports is! bool) {
        issues.add('Second check $id has invalid booleans.');
        continue;
      }
      checks[id] = OpenAnswerSecondCheck(
        questionId: id,
        originalCorrect: originalCorrect,
        independentCorrect: independentCorrect,
        equivalent: equivalent,
        sourceSupports: sourceSupports,
        reason: (json['reason'] as String?)?.trim() ?? '',
      );
    }
    for (final String expected in expectedIds) {
      if (!checks.containsKey(expected)) {
        issues.add('Second check is missing questionId "$expected".');
      }
    }
    return OpenAnswerSecondCheckParseResult(checks: checks, issues: issues);
  }

  /// Returns null only when the original answer may be kept. All four
  /// conditions must hold: the source supports the question, both answers are
  /// independently correct according to the source, and their equivalence is
  /// explicitly established. The original answer is never replaced by the
  /// independent answer.
  static String? evaluateOpenAnswerSecondCheck(
    OpenAnswerSecondCheck check,
  ) {
    if (!check.sourceSupports) return 'unsupported';
    if (!check.originalCorrect ||
        !check.independentCorrect ||
        !check.equivalent) {
      return 'mismatch';
    }
    return null;
  }

  static String? _normalizeBoolean(String value) {
    final String normalized = value
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[\u0610-\u061A\u064B-\u065F\u0670\u0640]'), '')
        .replaceAll(RegExp(r'[.!?؟؛;:،,\s]+$'), '')
        .replaceAll(RegExp(r'''^[\s"'“”‘’]+'''), '')
        .replaceAll(RegExp(r'''[\s"'“”‘’]+$'''), '')
        .trim()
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
      return 'true';
    }
    if (normalized == 'false' ||
        normalized == 'خطا' ||
        normalized == 'خاطئ' ||
        normalized == 'خاطئه' ||
        normalized == 'f') {
      return 'false';
    }
    return null;
  }

  static String normalizeVerificationAnswer(String value) {
    return value
        .toLowerCase()
        .replaceAll(RegExp(r'[\u0610-\u061A\u064B-\u065F\u0670\u0640]'), '')
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ى', 'ي')
        .replaceAll('ة', 'ه')
        .replaceAll(RegExp(r'[^\w\s\u0621-\u064A]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }
}

class OpenAnswerVerificationQuestion {
  const OpenAnswerVerificationQuestion({
    required this.questionId,
    required this.question,
    required this.originalAnswer,
    required this.independentAnswer,
    required this.sourceItem,
  });

  final String questionId;
  final String question;
  final String originalAnswer;
  final String independentAnswer;
  final KnowledgeItem sourceItem;
}

class OpenAnswerSecondCheck {
  const OpenAnswerSecondCheck({
    required this.questionId,
    required this.originalCorrect,
    required this.independentCorrect,
    required this.equivalent,
    required this.sourceSupports,
    required this.reason,
  });

  final String questionId;
  final bool originalCorrect;
  final bool independentCorrect;
  final bool equivalent;
  final bool sourceSupports;
  final String reason;
}

class OpenAnswerSecondCheckParseResult {
  const OpenAnswerSecondCheckParseResult({
    required this.checks,
    required this.issues,
  });

  final Map<String, OpenAnswerSecondCheck> checks;
  final List<String> issues;

  bool get isValid => issues.isEmpty && checks.isNotEmpty;
}
