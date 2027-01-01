import 'dart:async';
import 'dart:convert';

import '../entities/ai_generated_question.dart';
import '../entities/ai_generation_request.dart';
import '../entities/ai_question_type.dart';
import '../entities/question_difficulty.dart';
import 'ai_generated_questions_parser.dart';
import 'generated_questions_parser.dart';
import 'prompt_templates.dart';

/// Status of one page during AI-assisted material import.
enum MaterialImportPageStatus { completed, skipped, failed }

/// One generated item together with source traceability and an explicit review
/// flag when the model could not verify the answer fully from the page.
class MaterialImportQuestion {
  const MaterialImportQuestion({
    required this.question,
    required this.sourcePage,
    required this.sourceQuote,
    required this.uncertain,
    required this.uncertaintyReason,
  });

  final AiGeneratedQuestion question;
  final int sourcePage;
  final String sourceQuote;
  final bool uncertain;
  final String uncertaintyReason;
}

/// Outcome of one source page. Failed pages carry an explicit reason and never
/// contribute generated questions.
class MaterialImportPageResult {
  const MaterialImportPageResult({
    required this.pageNumber,
    required this.status,
    this.questions = const <MaterialImportQuestion>[],
    this.issues = const <String>[],
    this.reason = '',
  });

  final int pageNumber;
  final MaterialImportPageStatus status;
  final List<MaterialImportQuestion> questions;
  final List<String> issues;
  final String reason;
}

/// Cooperative cancellation token for an in-flight material import. Calling
/// [cancel] immediately rejects the active page wait so the UI returns with
/// all already-generated results intact.
class MaterialImportCancellation {
  bool _cancelled = false;
  final List<Completer<void>> _listeners = <Completer<void>>[];

  bool get isCancelled => _cancelled;

  Future<void> get whenCancelled {
    if (_cancelled) return Future<void>.value();
    final Completer<void> completer = Completer<void>();
    _listeners.add(completer);
    return completer.future;
  }

  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    final List<Completer<void>> listeners =
        List<Completer<void>>.of(_listeners);
    _listeners.clear();
    for (final Completer<void> listener in listeners) {
      if (!listener.isCompleted) listener.complete();
    }
  }
}

/// Result of the complete page-by-page material import pass.
class MaterialImportResult {
  const MaterialImportResult({
    required this.pages,
    this.cancelled = false,
    this.fatalErrorCode = '',
    this.questionType,
  });

  final List<MaterialImportPageResult> pages;

  /// True when the student stopped the run; completed pages remain in [pages].
  final bool cancelled;

  /// Coded fatal provider error that stopped the run early, if any.
  final String fatalErrorCode;

  /// The question type used for generation, when produced by the service.
  final AiQuestionType? questionType;

  List<MaterialImportQuestion> get questions => <MaterialImportQuestion>[
        for (final MaterialImportPageResult page in pages)
          if (page.status == MaterialImportPageStatus.completed)
            ...page.questions,
      ];

  int get failedPageCount => pages
      .where((MaterialImportPageResult p) =>
          p.status == MaterialImportPageStatus.failed)
      .length;

  int get skippedPageCount => pages
      .where((MaterialImportPageResult p) =>
          p.status == MaterialImportPageStatus.skipped)
      .length;

  int get completedPageCount => pages
      .where((MaterialImportPageResult p) =>
          p.status == MaterialImportPageStatus.completed)
      .length;

  bool get hasUncertain =>
      questions.any((MaterialImportQuestion q) => q.uncertain);
}

/// Dedicated page-scoped prompt for AI-assisted material import. It reuses the
/// authoritative per-type prompt/settings/schema library and adds mandatory
/// source traceability and uncertainty fields per item.
class MaterialImportPrompt {
  const MaterialImportPrompt._();

  static const String traceabilityAddendum =
      r'''MATERIAL IMPORT TRACEABILITY ADDENDUM:
Every generated question object in the "questions" array must also include these item fields in addition to the selected content-type contract:
- "source_page": the exact integer page number supplied above.
- "source_quote": a short exact verbatim quote copied from the supplied page that supports the answer.
- "uncertain": true when the answer cannot be fully verified from this page alone, otherwise false.
- "uncertainty_reason": a short explanation when "uncertain" is true, otherwise an empty string.
Never invent or paraphrase source_quote. If the answer is not supported by this page, omit the item or mark uncertain=true with the reason. Do not mix content from other pages.''';

  static String build({
    required AiGenerationRequest baseRequest,
    required int pageNumber,
    required int pageCount,
    required String pageText,
  }) {
    const PromptTemplateLibrary library = PromptTemplateLibrary();
    final AiGenerationRequest pageRequest = AiGenerationRequest(
      materialId: baseRequest.materialId,
      materialTitle: baseRequest.materialTitle,
      questionType: baseRequest.questionType,
      questionCount: baseRequest.questionCount,
      difficulty: baseRequest.difficulty,
      outputLanguage: baseRequest.outputLanguage,
      lectureTitle: baseRequest.lectureTitle,
      sourceKind: 'text',
      sourceText: pageText,
      sourceLanguage: baseRequest.sourceLanguage,
      targetLanguage: baseRequest.targetLanguage,
      resourceKind: baseRequest.resourceKind,
      pipelineMode: baseRequest.pipelineMode,
    );
    final String core = library.buildInternalPrompt(
      request: pageRequest,
      batchNumber: pageNumber,
      batchCount: pageCount,
      batchSize: pageRequest.questionCount,
      alreadyTested: const <String>[],
    );
    return '$core\n\nPAGE CONTEXT\nPage number: $pageNumber of $pageCount\n\n'
        '$traceabilityAddendum';
  }

  static const String directPdfTraceabilityAddendum =
      r'''MATERIAL IMPORT TRACEABILITY ADDENDUM (ATTACHED PDF):
Every generated question object in the "questions" array must also include these item fields in addition to the selected content-type contract:
- "source_page": the exact 1-based page number in the attached PDF where the answer is supported.
- "source_quote": a short exact verbatim quote copied from that PDF page supporting the answer.
- "uncertain": true when the answer cannot be fully verified from the attached PDF alone, otherwise false.
- "uncertainty_reason": a short explanation when "uncertain" is true, otherwise an empty string.
Never invent or paraphrase source_quote. If the answer is not supported by the attached PDF, omit the item or mark uncertain=true with the reason. Do not mix content from unrelated pages.''';

  static String buildDirectPdf({
    required AiGenerationRequest baseRequest,
    required String fileName,
    required int detectedPageCount,
  }) {
    const PromptTemplateLibrary library = PromptTemplateLibrary();
    final AiGenerationRequest pdfRequest = AiGenerationRequest(
      materialId: baseRequest.materialId,
      materialTitle: baseRequest.materialTitle,
      questionType: baseRequest.questionType,
      questionCount: baseRequest.questionCount,
      difficulty: baseRequest.difficulty,
      outputLanguage: baseRequest.outputLanguage,
      lectureTitle: baseRequest.lectureTitle,
      sourceKind: 'pdf',
      sourceText: '',
      sourceLanguage: baseRequest.sourceLanguage,
      targetLanguage: baseRequest.targetLanguage,
      resourceKind: baseRequest.resourceKind,
      pipelineMode: baseRequest.pipelineMode,
    );
    final String core = library.buildInternalPrompt(
      request: pdfRequest,
      batchNumber: 1,
      batchCount: 1,
      batchSize: pdfRequest.questionCount,
      alreadyTested: const <String>[],
    );
    return '$core\n\nATTACHED PDF CONTEXT\nFile: $fileName\n'
        'Detected page count: $detectedPageCount\n\n'
        '$directPdfTraceabilityAddendum';
  }

  static AiGenerationRequest perPageRequest({
    required int? materialId,
    required String materialTitle,
    required String questionTypeName,
    required int perPageCount,
    required String outputLanguage,
    String sourceKind = 'text',
    String sourceText = '',
  }) {
    return AiGenerationRequest(
      materialId: materialId,
      materialTitle: materialTitle,
      questionType: AiQuestionType.values.firstWhere(
        (AiQuestionType t) => t.name == questionTypeName,
        orElse: () => AiQuestionType.multipleChoice,
      ),
      questionCount: perPageCount,
      difficulty: QuestionDifficulty.medium,
      outputLanguage: outputLanguage,
      lectureTitle: materialTitle,
      sourceKind: sourceKind,
      sourceText: sourceText,
    );
  }
}

/// Parsed page result with issues separated from persisted questions.
class MaterialPageParseResult {
  const MaterialPageParseResult({
    required this.questions,
    required this.issues,
  });

  final List<MaterialImportQuestion> questions;
  final List<String> issues;
}

/// Strict parser for one page. Reuses [AiGeneratedQuestionsParser] for every
/// item so schema/answer validation stays identical to normal generation, then
/// enforces page number, literal source quote and uncertainty fields.
class MaterialImportParser {
  const MaterialImportParser({
    AiGeneratedQuestionsParser delegate = const AiGeneratedQuestionsParser(),
  }) : _delegate = delegate;

  final AiGeneratedQuestionsParser _delegate;

  MaterialPageParseResult parsePage({
    required String raw,
    required AiGenerationRequest request,
    required int pageNumber,
    required String pageText,
  }) {
    final Object? decoded;
    try {
      decoded = jsonDecode(extractJsonObject(raw));
    } on FormatException {
      return const MaterialPageParseResult(
        questions: <MaterialImportQuestion>[],
        issues: <String>['Response was not valid JSON.'],
      );
    }
    if (decoded is! Map || decoded['questions'] is! List) {
      return const MaterialPageParseResult(
        questions: <MaterialImportQuestion>[],
        issues: <String>['Response did not contain a questions array.'],
      );
    }
    final List<Object?> rows = decoded['questions']! as List<Object?>;
    if (rows.isEmpty) {
      return const MaterialPageParseResult(
        questions: <MaterialImportQuestion>[],
        issues: <String>['Page returned no questions.'],
      );
    }
    final String normalizedPage = _normalize(pageText);
    final List<MaterialImportQuestion> accepted = <MaterialImportQuestion>[];
    final List<String> issues = <String>[];
    for (int i = 0; i < rows.length; i++) {
      final Object? row = rows[i];
      final int number = i + 1;
      if (row is! Map) {
        issues.add('Question $number is not an object.');
        continue;
      }
      final AiBatchParseResult parsed = _delegate.parse(
        raw: jsonEncode(<String, Object?>{
          'questions': <Object?>[row]
        }),
        request: request,
      );
      if (parsed.questions.length != 1) {
        issues.addAll(
          parsed.issues.map((String issue) => 'Question $number: $issue'),
        );
        continue;
      }
      final Object? rawPage = row['source_page'];
      final bool validPage = rawPage is int &&
          rawPage >= 1 &&
          (pageNumber <= 0 || rawPage == pageNumber);
      if (!validPage) {
        issues.add(
          'Question $number must include source_page $pageNumber for this '
          'page.',
        );
        continue;
      }
      final Object? rawQuote = row['source_quote'];
      final String quote = rawQuote is String ? rawQuote.trim() : '';
      if (quote.isEmpty) {
        issues.add('Question $number must include a non-empty source_quote.');
        continue;
      }
      if (pageText.trim().isNotEmpty &&
          !normalizedPage.contains(_normalize(quote))) {
        issues.add(
          'Question $number source_quote was not found on page $pageNumber.',
        );
        continue;
      }
      final Object? rawUncertain = row['uncertain'];
      if (rawUncertain is! bool) {
        issues.add('Question $number must include uncertain true or false.');
        continue;
      }
      final Object? rawReason = row['uncertainty_reason'];
      final String reason = rawReason is String ? rawReason.trim() : '';
      if (rawUncertain && reason.isEmpty) {
        issues.add(
          'Question $number is uncertain and must include an '
          'uncertainty_reason.',
        );
        continue;
      }
      accepted.add(
        MaterialImportQuestion(
          question: parsed.questions.single,
          sourcePage: rawPage,
          sourceQuote: quote,
          uncertain: rawUncertain,
          uncertaintyReason: rawUncertain ? reason : '',
        ),
      );
    }
    return MaterialPageParseResult(questions: accepted, issues: issues);
  }

  String _normalize(String text) =>
      text.replaceAll(RegExp(r'\s+'), ' ').trim().toLowerCase();
}
