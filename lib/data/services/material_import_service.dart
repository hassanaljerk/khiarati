import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../../domain/entities/ai_config.dart';
import '../../domain/entities/ai_generation_request.dart';
import '../../domain/entities/ai_question_type.dart';
import '../../domain/entities/material.dart';
import '../../domain/services/content_fingerprint.dart';
import '../../domain/services/material_import.dart';
import '../../domain/services/page_processing.dart';
import '../../domain/services/source_text_document.dart';
import 'ai_service.dart';
import 'bank_transfer_service.dart';

/// Raised when material extraction cannot start because no usable source is
/// configured or a selected PDF file is missing.
class MaterialImportException implements Exception {
  const MaterialImportException(this.code);
  final String code;
}

/// Page-by-page AI-assisted material importer. Extraction is page-scoped,
/// generation reuses the shared prompt library and strict schema parser, and
/// saving reuses the portable bank transfer service so no data is invented and
/// existing history is preserved by the merge/commit pipeline.
class MaterialImportService {
  MaterialImportService({
    required AiService ai,
    required BankTransferService transfer,
    SourcePageExtractor extractor = const SourcePageExtractor(),
    MaterialImportParser parser = const MaterialImportParser(),
  })  : _ai = ai,
        _transfer = transfer,
        _extractor = extractor,
        _parser = parser;

  final AiService _ai;
  final BankTransferService _transfer;
  final SourcePageExtractor _extractor;
  final MaterialImportParser _parser;

  Future<PageExtractionResult> extractPages({
    required StudyMaterial material,
    SubjectSource? source,
  }) async {
    final String kind;
    final String text;
    final String title;
    Uint8List? pdfBytes;
    if (source != null) {
      kind = source.kind;
      text = source.text;
      title = source.title;
      if (source.isPdf) {
        final String path = source.filePath.trim();
        if (path.isEmpty || !await File(path).exists()) {
          throw const MaterialImportException('sourceFileMissing');
        }
        if (source.text.trim().isNotEmpty) {
          final String fingerprint = await ContentFingerprint.forPdfFile(path);
          final SourceTextDocument? ready = SourceTextDocument.decodeReady(
            source.text,
            fingerprint: fingerprint,
          );
          if (ready != null) {
            return PageExtractionResult(
              sourceFingerprint: ready.fingerprint,
              pages: <SourcePage>[
                for (int i = 0; i < ready.pages.length; i++)
                  SourcePage(
                    pageNumber: i + 1,
                    text: ready.pages[i],
                    sourceId: ready.fingerprint,
                    sourceTitle: title,
                  ),
              ],
              extractionVersion: SourceTextDocument.markerVersion,
            );
          }
        }
        pdfBytes = await File(path).readAsBytes();
      }
    } else if (material.sourceKind == 'pdf') {
      kind = 'pdf';
      text = '';
      title = material.sourceFileName.trim().isEmpty
          ? material.title
          : material.sourceFileName;
      final String path = material.sourceFilePath.trim();
      if (path.isEmpty || !await File(path).exists()) {
        throw const MaterialImportException('sourceFileMissing');
      }
      if (material.sourceText.trim().isNotEmpty) {
        final String fingerprint = await ContentFingerprint.forPdfFile(path);
        final SourceTextDocument? ready = SourceTextDocument.decodeReady(
          material.sourceText,
          fingerprint: fingerprint,
        );
        if (ready != null) {
          return PageExtractionResult(
            sourceFingerprint: ready.fingerprint,
            pages: <SourcePage>[
              for (int i = 0; i < ready.pages.length; i++)
                SourcePage(
                  pageNumber: i + 1,
                  text: ready.pages[i],
                  sourceId: ready.fingerprint,
                  sourceTitle: title,
                ),
            ],
            extractionVersion: SourceTextDocument.markerVersion,
          );
        }
      }
      pdfBytes = await File(path).readAsBytes();
    } else {
      kind = 'text';
      text = material.sourceText;
      title = material.title;
    }
    final PageExtractionResult result = await _extractor.extract(
      sourceKind: kind,
      sourceText: text,
      pdfBytes: pdfBytes,
      sourceTitle: title,
    );
    if (result.pages.isEmpty) {
      throw const MaterialImportException('missingSource');
    }
    return result;
  }

  Future<MaterialImportResult> generate({
    required StudyMaterial material,
    SubjectSource? source,
    required AiConfig config,
    required String apiKey,
    required AiQuestionType questionType,
    required int totalCount,
    String outputLanguage = 'source',
    void Function(int current, int total)? onProgress,
    MaterialImportCancellation? cancellation,
  }) async {
    final PageExtractionResult extraction = await extractPages(
      material: material,
      source: source,
    );
    if (cancellation?.isCancelled == true) {
      return MaterialImportResult(
        pages: const <MaterialImportPageResult>[],
        cancelled: true,
        questionType: questionType,
      );
    }
    final bool pdfInput = source?.isPdf == true ||
        (source == null && material.sourceKind == 'pdf');
    final bool readyPdf =
        extraction.extractionVersion == SourceTextDocument.markerVersion;
    if (pdfInput && !readyPdf) {
      return _generateFromDirectPdf(
        material: material,
        source: source,
        config: config,
        apiKey: apiKey,
        questionType: questionType,
        totalCount: totalCount,
        outputLanguage: outputLanguage,
        detectedPageCount: extraction.pages.length,
        cancellation: cancellation,
        onProgress: onProgress,
      );
    }
    final int pageCount = extraction.pages.length;
    final String language = outputLanguage == 'source'
        ? _detectLanguage(source?.text ?? material.sourceText)
        : outputLanguage;
    final List<MaterialImportPageResult> results = <MaterialImportPageResult>[];
    int remaining = totalCount < 0 ? 0 : totalCount;
    bool pageUsable(SourcePage page) =>
        page.extractionError.isEmpty && !page.isBlank;

    MaterialImportResult resultWith({
      bool cancelled = false,
      String fatalErrorCode = '',
    }) {
      return MaterialImportResult(
        pages: results,
        cancelled: cancelled,
        fatalErrorCode: fatalErrorCode,
        questionType: questionType,
      );
    }

    for (int i = 0; i < extraction.pages.length; i++) {
      if (remaining <= 0) break;
      if (cancellation?.isCancelled == true) {
        return resultWith(cancelled: true);
      }
      final SourcePage page = extraction.pages[i];
      if (page.extractionError.isNotEmpty) {
        results.add(
          MaterialImportPageResult(
            pageNumber: page.pageNumber,
            status: MaterialImportPageStatus.failed,
            reason: page.extractionError,
          ),
        );
        onProgress?.call(i + 1, pageCount);
        continue;
      }
      if (page.isBlank) {
        results.add(
          MaterialImportPageResult(
            pageNumber: page.pageNumber,
            status: MaterialImportPageStatus.skipped,
            reason: 'blank',
          ),
        );
        onProgress?.call(i + 1, pageCount);
        continue;
      }
      int usablePagesLeft = 0;
      for (int j = i; j < extraction.pages.length; j++) {
        if (pageUsable(extraction.pages[j])) usablePagesLeft++;
      }
      if (usablePagesLeft < 1) usablePagesLeft = 1;
      int pageTarget = (remaining / usablePagesLeft).ceil();
      if (pageTarget < 1) pageTarget = 1;
      if (pageTarget > remaining) pageTarget = remaining;
      final AiGenerationRequest request = MaterialImportPrompt.perPageRequest(
        materialId: material.id,
        materialTitle: material.title,
        questionTypeName: questionType.name,
        perPageCount: pageTarget,
        outputLanguage: language,
        sourceText: page.text,
      );
      final String prompt = MaterialImportPrompt.build(
        baseRequest: request,
        pageNumber: page.pageNumber,
        pageCount: pageCount,
        pageText: page.text,
      );
      final String? thinkingLevel = AiService.resolveConfiguredThinkingLevel(
        config: config,
        type: questionType,
      );
      try {
        final Future<String> requestFuture = _ai.generateQuestions(
          config: config,
          apiKey: apiKey,
          prompt: prompt,
          thinkingLevel: thinkingLevel,
        );
        final String raw;
        if (cancellation == null) {
          raw = await requestFuture;
        } else {
          raw = await Future.any<String>(<Future<String>>[
            requestFuture,
            cancellation.whenCancelled.then<String>(
              (_) => throw const _MaterialImportCancelled(),
            ),
          ]);
        }
        final MaterialPageParseResult parsed = _parser.parsePage(
          raw: raw,
          request: request,
          pageNumber: page.pageNumber,
          pageText: page.text,
        );
        if (parsed.questions.isEmpty) {
          results.add(
            MaterialImportPageResult(
              pageNumber: page.pageNumber,
              status: MaterialImportPageStatus.failed,
              issues: parsed.issues,
              reason: parsed.issues.isEmpty
                  ? 'noValidQuestions'
                  : parsed.issues.join(' '),
            ),
          );
        } else {
          final List<MaterialImportQuestion> accepted =
              parsed.questions.take(remaining).toList(growable: false);
          results.add(
            MaterialImportPageResult(
              pageNumber: page.pageNumber,
              status: MaterialImportPageStatus.completed,
              questions: accepted,
              issues: parsed.issues,
            ),
          );
          remaining -= accepted.length;
          if (remaining < 0) remaining = 0;
        }
      } on _MaterialImportCancelled {
        return resultWith(cancelled: true);
      } on AiException catch (error) {
        results.add(
          MaterialImportPageResult(
            pageNumber: page.pageNumber,
            status: MaterialImportPageStatus.failed,
            reason: error.code,
          ),
        );
        if (_isFatalError(error)) {
          return resultWith(
            fatalErrorCode: error.dailyQuota ? 'dailyQuota' : error.code,
          );
        }
      } catch (_) {
        results.add(
          MaterialImportPageResult(
            pageNumber: page.pageNumber,
            status: MaterialImportPageStatus.failed,
            reason: 'request',
          ),
        );
      }
      onProgress?.call(i + 1, pageCount);
    }
    return resultWith();
  }

  Future<MaterialImportResult> _generateFromDirectPdf({
    required StudyMaterial material,
    required SubjectSource? source,
    required AiConfig config,
    required String apiKey,
    required AiQuestionType questionType,
    required int totalCount,
    required String outputLanguage,
    required int detectedPageCount,
    MaterialImportCancellation? cancellation,
    void Function(int current, int total)? onProgress,
  }) async {
    final List<MaterialImportPageResult> results = <MaterialImportPageResult>[];
    MaterialImportResult resultWith({
      bool cancelled = false,
      String fatalErrorCode = '',
    }) {
      return MaterialImportResult(
        pages: results,
        cancelled: cancelled,
        fatalErrorCode: fatalErrorCode,
        questionType: questionType,
      );
    }

    final int remaining = totalCount < 0 ? 0 : totalCount;
    if (remaining <= 0 || cancellation?.isCancelled == true) {
      return resultWith(cancelled: cancellation?.isCancelled == true);
    }
    final String path = (source?.filePath ?? material.sourceFilePath).trim();
    if (path.isEmpty || !await File(path).exists()) {
      throw const MaterialImportException('sourceFileMissing');
    }
    final Uint8List bytes = await File(path).readAsBytes();
    if (bytes.isEmpty) {
      throw const MaterialImportException('missingSource');
    }
    final String fileName = source?.fileName.trim().isNotEmpty == true
        ? source!.fileName.trim()
        : (source?.title.trim().isNotEmpty == true
            ? source!.title.trim()
            : (material.sourceFileName.trim().isNotEmpty
                ? material.sourceFileName.trim()
                : 'source.pdf'));
    final AiGenerationRequest request = MaterialImportPrompt.perPageRequest(
      materialId: material.id,
      materialTitle: material.title,
      questionTypeName: questionType.name,
      perPageCount: remaining,
      outputLanguage: outputLanguage,
      sourceKind: 'pdf',
    );
    final String prompt = MaterialImportPrompt.buildDirectPdf(
      baseRequest: request,
      fileName: fileName,
      detectedPageCount: detectedPageCount < 1 ? 1 : detectedPageCount,
    );
    try {
      final Future<String> requestFuture = _ai.generateQuestions(
        config: config,
        apiKey: apiKey,
        prompt: prompt,
        pdfBytes: bytes,
        pdfFilename: fileName,
        thinkingLevel: AiService.resolveConfiguredThinkingLevel(
          config: config,
          type: questionType,
        ),
      );
      final String raw;
      if (cancellation == null) {
        raw = await requestFuture;
      } else {
        raw = await Future.any<String>(<Future<String>>[
          requestFuture,
          cancellation.whenCancelled.then<String>(
            (_) => throw const _MaterialImportCancelled(),
          ),
        ]);
      }
      final MaterialPageParseResult parsed = _parser.parsePage(
        raw: raw,
        request: request,
        pageNumber: 0,
        pageText: '',
      );
      if (parsed.questions.isEmpty) {
        results.add(
          MaterialImportPageResult(
            pageNumber: 1,
            status: MaterialImportPageStatus.failed,
            issues: parsed.issues,
            reason: parsed.issues.isEmpty
                ? 'noValidQuestions'
                : parsed.issues.join(' '),
          ),
        );
      } else {
        results.add(
          MaterialImportPageResult(
            pageNumber: 1,
            status: MaterialImportPageStatus.completed,
            questions: parsed.questions.take(remaining).toList(growable: false),
            issues: parsed.issues,
          ),
        );
      }
      onProgress?.call(1, 1);
      return resultWith();
    } on _MaterialImportCancelled {
      return resultWith(cancelled: true);
    } on AiException catch (error) {
      results.add(
        MaterialImportPageResult(
          pageNumber: 1,
          status: MaterialImportPageStatus.failed,
          reason: error.code,
        ),
      );
      onProgress?.call(1, 1);
      if (_isFatalError(error)) {
        return resultWith(
          fatalErrorCode: error.dailyQuota ? 'dailyQuota' : error.code,
        );
      }
      return resultWith();
    } catch (_) {
      results.add(
        const MaterialImportPageResult(
          pageNumber: 1,
          status: MaterialImportPageStatus.failed,
          reason: 'request',
        ),
      );
      onProgress?.call(1, 1);
      return resultWith();
    }
  }

  bool _isFatalError(AiException error) {
    switch (error.code) {
      case 'missingKey':
      case 'invalidKey':
      case 'permissionDenied':
      case 'unsupportedModel':
      case 'modelNotFound':
      case 'blocked':
      case 'quota':
        return true;
      default:
        return false;
    }
  }

  String buildPortableJson({
    required int materialId,
    required String bankTitle,
    required AiQuestionType questionType,
    required String language,
    required MaterialImportResult result,
  }) {
    final List<Map<String, Object?>> questions = <Map<String, Object?>>[];
    int index = 0;
    for (final MaterialImportQuestion item in result.questions) {
      index++;
      final question = item.question;
      questions.add(<String, Object?>{
        'externalId':
            'ai-m$materialId-p${item.sourcePage}-$index-${_contentHash(question.question)}',
        'type': question.questionType.name,
        'text': question.question,
        'options': question.options,
        'correctAnswerIndex': question.correctAnswerIndex,
        'correctAnswerText': question.correctAnswer,
        'answerText': question.answerText,
        'acceptedAnswers': question.acceptedAnswers,
        'learningObjective': question.learningObjective.isEmpty
            ? 'Material import'
            : question.learningObjective,
        'sourceLanguage': question.sourceLanguage,
        'targetLanguage': question.targetLanguage,
        'dedupeKey': question.sourceItemId,
        'explanation': question.explanation,
        'topic': 'Page ${item.sourcePage}',
        'difficulty': question.difficulty.name,
        'lectureKey': null,
      });
    }
    return const JsonEncoder.withIndent('  ').convert(<String, Object?>{
      'format': BankTransferService.formatId,
      'version': BankTransferService.formatVersion,
      'exportedAt': DateTime.now().millisecondsSinceEpoch,
      'bank': <String, Object?>{
        'title': bankTitle,
        'description': 'AI-assisted material import',
        'language': _validLanguage(language),
        'questionType': questionType.name,
        'resourceKind': 'questions',
        'targetCount': questions.length,
      },
      'chapters': <Object?>[],
      'lectures': <Object?>[],
      'questions': questions,
      'terms': <Object?>[],
    });
  }

  Future<BankImportReport> save({
    required int materialId,
    required String bankTitle,
    required AiQuestionType questionType,
    required String language,
    required MaterialImportResult result,
  }) async {
    if (result.questionType != null && result.questionType != questionType) {
      throw const MaterialImportException('typeLocked');
    }
    final String json = buildPortableJson(
      materialId: materialId,
      bankTitle: bankTitle,
      questionType: questionType,
      language: language,
      result: result,
    );
    final BankImportPreview preview = await _transfer.previewImport(json);
    if (preview.errorCode != null || preview.document == null) {
      throw MaterialImportException(preview.errorCode ?? 'format');
    }
    return _transfer.commitImport(preview);
  }

  String _detectLanguage(String text) {
    return RegExp(r'[\u0600-\u06FF]').hasMatch(text) ? 'ar' : 'en';
  }

  String _validLanguage(String value) =>
      const <String>{'ar', 'en', 'mixed'}.contains(value) ? value : 'en';

  String _contentHash(String text) =>
      ContentFingerprint.sha256Hex(utf8.encode(text));
}

class _MaterialImportCancelled implements Exception {
  const _MaterialImportCancelled();
}
