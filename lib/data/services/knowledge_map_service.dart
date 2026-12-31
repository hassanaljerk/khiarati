import 'dart:math';
import 'dart:typed_data';

import '../../core/constants/app_constants.dart';
import '../../domain/entities/ai_config.dart';
import '../../domain/entities/knowledge_map.dart';
import '../../domain/services/knowledge_map_parser.dart';
import '../../domain/services/knowledge_map_prompt.dart';
import 'ai_service.dart';
import 'knowledge_map_store.dart';

class KnowledgeMapException implements Exception {
  const KnowledgeMapException(this.code, {this.detail = ''});

  final String code;
  final String detail;

  @override
  String toString() => 'KnowledgeMapException($code)';
}

class KnowledgeMapExtractionResult {
  const KnowledgeMapExtractionResult({
    required this.map,
    required this.fromCache,
    this.requestCount = 0,
    this.inputTokens = 0,
    this.outputTokens = 0,
    this.thinkingTokens = 0,
    this.cachedTokens = 0,
    this.model = '',
  });

  final KnowledgeMap map;
  final bool fromCache;
  final int requestCount;
  final int inputTokens;
  final int outputTokens;
  final int thinkingTokens;
  final int cachedTokens;
  final String model;
}

/// Runs the single knowledge-map extraction step for a PDF or text source.
///
/// PDFs are always sent as the file itself (`inlineData` or `fileUri`), never
/// as text extracted by [SourcePageExtractor]. Long sources are read in page
/// ranges; truncated or incomplete range responses are retried with a smaller
/// range, and missing/duplicated pages fail rather than being invented.
class KnowledgeMapService {
  KnowledgeMapService({
    required AiService ai,
    required KnowledgeMapStore store,
    this.promptVersion = KnowledgeMapPrompt.version,
    this.rangeSize = 10,
  })  : _ai = ai,
        _store = store;

  final AiService _ai;
  final KnowledgeMapStore _store;
  final String promptVersion;
  final int rangeSize;

  static const KnowledgeMapParser _parser = KnowledgeMapParser();

  static String sourceFingerprint({
    required String sourceKind,
    required String sourceText,
    Uint8List? pdfBytes,
  }) {
    final List<int> bytes =
        sourceKind == 'pdf' ? (pdfBytes ?? Uint8List(0)) : sourceText.codeUnits;
    int hash = 0x811c9dc5;
    for (final int code in bytes) {
      hash ^= code & 0xff;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    return '$sourceKind:${bytes.length}:${hash.toRadixString(16).padLeft(8, '0')}';
  }

  Future<KnowledgeMapExtractionResult> extract({
    required int ownerId,
    required String sourceKind,
    String sourceText = '',
    Uint8List? pdfBytes,
    String? fileUri,
    String sourceTitle = '',
    required AiConfig config,
    required String apiKey,
    bool Function()? isCancelled,
  }) async {
    final bool isPdf = sourceKind == 'pdf';
    if (isPdf &&
        (pdfBytes == null || pdfBytes.isEmpty) &&
        (fileUri == null || fileUri.trim().isEmpty)) {
      throw const KnowledgeMapException('missingSource');
    }
    if (!isPdf && sourceText.trim().isEmpty) {
      throw const KnowledgeMapException('missingSource');
    }
    final String fingerprint = sourceFingerprint(
      sourceKind: sourceKind,
      sourceText: sourceText,
      pdfBytes: pdfBytes,
    );
    final String modelKey = config.model.trim();
    final KnowledgeMapCacheEntry? cached = await _store.load(
      ownerId: ownerId,
      sourceFingerprint: fingerprint,
      promptVersion: promptVersion,
      model: modelKey,
    );
    if (cached != null &&
        cached.complete &&
        isCompleteKnowledgeMap(cached.map)) {
      return KnowledgeMapExtractionResult(
        map: cached.map,
        fromCache: true,
        model: modelKey,
      );
    }

    final Map<int, KnowledgePage> collected = <int, KnowledgePage>{
      if (cached != null)
        for (final KnowledgePage page in cached.map.pages) page.page: page,
    };
    int? totalPages = cached?.map.totalPages;
    String effectiveFileUri = fileUri?.trim() ?? '';
    Uint8List? inlineBytes = pdfBytes;
    int requestCount = 0;
    int inputTokens = 0;
    int outputTokens = 0;
    int thinkingTokens = 0;
    int cachedTokens = 0;
    String usedModel = modelKey;

    if (isPdf &&
        inlineBytes != null &&
        inlineBytes.length > AppConstants.aiInlinePdfLimit &&
        effectiveFileUri.isEmpty) {
      effectiveFileUri = await _ai.uploadPdfFile(
        config: config,
        apiKey: apiKey,
        bytes: inlineBytes,
        displayName:
            sourceTitle.trim().isEmpty ? 'study.pdf' : sourceTitle.trim(),
      );
      requestCount++;
    }
    if (effectiveFileUri.isNotEmpty) inlineBytes = null;

    int currentRangeSize = rangeSize < 1 ? 1 : rangeSize;

    Future<void> savePartial(bool complete) async {
      if (totalPages == null || collected.isEmpty) return;
      final List<KnowledgePage> pages = collected.values.toList()
        ..sort((KnowledgePage a, KnowledgePage b) => a.page.compareTo(b.page));
      await _store.save(
        ownerId: ownerId,
        sourceFingerprint: fingerprint,
        promptVersion: promptVersion,
        model: modelKey,
        map: KnowledgeMap(totalPages: totalPages, pages: pages),
        complete: complete,
      );
    }

    while (true) {
      if (isCancelled?.call() == true) {
        throw const KnowledgeMapException('paused');
      }
      int start = 1;
      if (totalPages != null) {
        while (start <= totalPages && collected.containsKey(start)) {
          start++;
        }
        if (start > totalPages) break;
      } else {
        while (collected.containsKey(start)) {
          start++;
        }
      }
      final int end = totalPages == null
          ? start + currentRangeSize - 1
          : min(start + currentRangeSize - 1, totalPages);
      final String prompt = KnowledgeMapPrompt.build(
        sourceKind: sourceKind,
        startPage: start,
        endPage: end,
        sourceText: sourceText,
        sourceTitle: sourceTitle,
        totalPagesHint: totalPages,
      );

      AiGenerationOutput output;
      try {
        output = await _ai.generateQuestionsDetailed(
          config: config,
          apiKey: apiKey,
          prompt: prompt,
          pdfBytes: inlineBytes,
          pdfFilename: isPdf ? sourceTitle : null,
          responseJsonSchema: KnowledgeMapPrompt.responseSchema,
          fileUri: effectiveFileUri.isEmpty ? null : effectiveFileUri,
          fileMimeType: isPdf ? 'application/pdf' : null,
          thinkingLevel: 'low',
        );
      } on AiException catch (error) {
        if (isCancelled?.call() == true) {
          throw const KnowledgeMapException('paused');
        }
        if (error.code == 'incomplete') {
          if (currentRangeSize > 1) {
            currentRangeSize = max(1, currentRangeSize ~/ 2);
            continue;
          }
          throw KnowledgeMapException(
            'knowledgeMapIncomplete',
            detail: error.detail ?? '',
          );
        }
        throw KnowledgeMapException(error.code, detail: error.detail ?? '');
      }
      requestCount += output.requestCount;
      inputTokens += output.inputTokens;
      outputTokens += output.outputTokens;
      thinkingTokens += output.thinkingTokens;
      cachedTokens += output.cachedTokens;
      if (output.model.trim().isNotEmpty) usedModel = output.model.trim();

      final KnowledgeMapParseResult parsed = _parser.parse(
        raw: output.text,
        expectedTotalPages: totalPages,
        expectedStartPage: start,
        expectedEndPage: end,
      );
      if (!parsed.isValid || parsed.map == null) {
        if (currentRangeSize > 1) {
          currentRangeSize = max(1, currentRangeSize ~/ 2);
          continue;
        }
        throw KnowledgeMapException(
          'knowledgeMapFailed',
          detail: parsed.issues.take(3).join(' '),
        );
      }
      final KnowledgeMap map = parsed.map!;
      if (totalPages != null && map.totalPages != totalPages) {
        throw const KnowledgeMapException(
          'knowledgeMapFailed',
          detail: 'Knowledge map totalPages changed between page ranges.',
        );
      }
      totalPages = map.totalPages;
      for (final KnowledgePage page in map.pages) {
        collected[page.page] = page;
      }
      final bool complete = collected.length == totalPages;
      await savePartial(complete);
      if (complete) {
        final List<KnowledgePage> pages = collected.values.toList()
          ..sort(
            (KnowledgePage a, KnowledgePage b) => a.page.compareTo(b.page),
          );
        return KnowledgeMapExtractionResult(
          map: KnowledgeMap(totalPages: totalPages, pages: pages),
          fromCache: false,
          requestCount: requestCount,
          inputTokens: inputTokens,
          outputTokens: outputTokens,
          thinkingTokens: thinkingTokens,
          cachedTokens: cachedTokens,
          model: usedModel,
        );
      }
    }

    final List<KnowledgePage> pages = collected.values.toList()
      ..sort((KnowledgePage a, KnowledgePage b) => a.page.compareTo(b.page));
    if (pages.length != totalPages) {
      throw const KnowledgeMapException(
        'knowledgeMapFailed',
        detail: 'Knowledge map extraction ended with missing pages.',
      );
    }
    return KnowledgeMapExtractionResult(
      map: KnowledgeMap(totalPages: totalPages, pages: pages),
      fromCache: false,
      requestCount: requestCount,
      inputTokens: inputTokens,
      outputTokens: outputTokens,
      thinkingTokens: thinkingTokens,
      cachedTokens: cachedTokens,
      model: usedModel,
    );
  }
}
