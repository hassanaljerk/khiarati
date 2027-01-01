import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../../domain/entities/ai_config.dart';
import '../../domain/entities/ai_generation_request.dart';
import '../../domain/entities/ai_question_type.dart';
import '../../domain/entities/material.dart';
import '../../domain/services/material_import.dart';
import '../../domain/services/page_processing.dart';
import '../../domain/services/source_text_document.dart';
import 'ai_service.dart';
import 'bank_transfer_service.dart';
import 'source_text_extraction_service.dart';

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
        if (source.filePath.trim().isEmpty ||
            !await File(source.filePath).exists()) {
          throw const MaterialImportException('sourceFileMissing');
        }
        pdfBytes = await File(source.filePath).readAsBytes();
        final SourceTextDocument? ready = SourceTextDocument.decodeReady(
          source.text,
          fingerprint: SourceTextExtractionService.fingerprintFor(pdfBytes),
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
    } else if (material.sourceKind == 'pdf') {
      kind = 'pdf';
      text = '';
      title = material.sourceFileName.trim().isEmpty
          ? material.title
          : material.sourceFileName;
      if (material.sourceFilePath.trim().isEmpty ||
          !await File(material.sourceFilePath).exists()) {
        throw const MaterialImportException('sourceFileMissing');
      }
      pdfBytes = await File(material.sourceFilePath).readAsBytes();
      if (material.sourceText.trim().isNotEmpty) {
        final SourceTextDocument? ready = SourceTextDocument.decodeReady(
          material.sourceText,
          fingerprint: SourceTextExtractionService.fingerprintFor(pdfBytes),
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
  }) async {
    final PageExtractionResult extraction = await extractPages(
      material: material,
      source: source,
    );
    final int pageCount = extraction.pages.length;
    final int perPage = (totalCount / pageCount).ceil().clamp(1, 20);
    final String language = outputLanguage == 'source'
        ? _detectLanguage(source?.text ?? material.sourceText)
        : outputLanguage;
    final List<MaterialImportPageResult> results = <MaterialImportPageResult>[];
    for (int i = 0; i < extraction.pages.length; i++) {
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
      final AiGenerationRequest request = MaterialImportPrompt.perPageRequest(
        materialId: material.id,
        materialTitle: material.title,
        questionTypeName: questionType.name,
        perPageCount: perPage,
        outputLanguage: language,
      );
      final String prompt = MaterialImportPrompt.build(
        baseRequest: request,
        pageNumber: page.pageNumber,
        pageCount: pageCount,
        pageText: page.text,
      );
      try {
        final String raw = await _ai.generateQuestions(
          config: config,
          apiKey: apiKey,
          prompt: prompt,
        );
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
          results.add(
            MaterialImportPageResult(
              pageNumber: page.pageNumber,
              status: MaterialImportPageStatus.completed,
              questions: parsed.questions,
              issues: parsed.issues,
            ),
          );
        }
      } on AiException catch (error) {
        results.add(
          MaterialImportPageResult(
            pageNumber: page.pageNumber,
            status: MaterialImportPageStatus.failed,
            reason: error.code,
          ),
        );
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
    return MaterialImportResult(pages: results);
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
            'ai-m$materialId-p${item.sourcePage}-$index-${_shortHash(question.question)}',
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

  String _shortHash(String text) {
    int hash = 0x811c9dc5;
    for (final int unit in utf8.encode(text)) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    return hash.toRadixString(16).padLeft(8, '0');
  }
}
