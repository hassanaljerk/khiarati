import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../core/constants/app_constants.dart';
import '../../domain/entities/ai_config.dart';
import '../../domain/entities/material.dart';
import '../../domain/services/content_fingerprint.dart';
import '../../domain/services/file_content_comparator.dart';
import '../../domain/services/source_text_document.dart';
import '../../domain/services/source_text_prompt.dart';
import '../repositories/bank_repository.dart';
import 'source_revision_tracker.dart';
import 'ai_service.dart';
import 'source_text_store.dart';

class SourceTextExtractionException implements Exception {
  const SourceTextExtractionException(this.code, {this.detail = ''});

  final String code;
  final String detail;

  @override
  String toString() => 'SourceTextExtractionException($code)';
}

enum SourceTextExtractionState { extracting, ready, failed }

class SourceTextProgress {
  const SourceTextProgress({
    required this.state,
    this.totalPages = 0,
    this.completedPages = 0,
    this.errorCode = '',
  });

  final SourceTextExtractionState state;
  final int totalPages;
  final int completedPages;
  final String errorCode;

  bool get isComplete => state == SourceTextExtractionState.ready;
}

/// Extracts PDF source text once with Gemini in 10-page ranges and stores it
/// in the existing `sources.text` column with a PDF fingerprint header.
///
/// Partial page ranges are persisted by [SourceTextStore] so a stopped or
/// failed extraction resumes without repeating completed ranges. A replaced
/// PDF has a different fingerprint, so stale text is never treated as ready.
class SourceTextExtractionService {
  SourceTextExtractionService({
    required AiService ai,
    required SourceTextStore store,
    required BankRepository banks,
    this.rangeSize = 10,
    this.beforeFinalizeWrite,
    this.afterFinalizeUpdate,
    this.afterInMemoryFingerprint,
    this.afterSourceStillCurrent,
  })  : _ai = ai,
        _store = store,
        _banks = banks;

  final AiService _ai;
  final SourceTextStore _store;
  final BankRepository _banks;
  final int rangeSize;

  /// Internal deterministic test hook invoked after the initial source-row
  /// read and before the conditional finalize UPDATE. Null in production.
  @visibleForTesting
  final Future<void> Function()? beforeFinalizeWrite;

  /// Internal deterministic test hook invoked immediately after the
  /// conditional finalize UPDATE succeeds. Null in production.
  @visibleForTesting
  final Future<void> Function()? afterFinalizeUpdate;

  /// Internal deterministic test hook invoked immediately after the async
  /// in-memory fingerprint completes and before cancellation/staleness checks.
  @visibleForTesting
  final Future<void> Function()? afterInMemoryFingerprint;

  /// Internal deterministic test hook invoked immediately after
  /// [_sourceStillCurrent] returns true and before any post-gap staleness or
  /// Ready handling. Null in production.
  @visibleForTesting
  final Future<void> Function()? afterSourceStillCurrent;

  static const SourceTextParser _parser = SourceTextParser();
  final ValueNotifier<Map<String, SourceTextProgress>> progressNotifier =
      ValueNotifier<Map<String, SourceTextProgress>>(
    const <String, SourceTextProgress>{},
  );
  final Map<String, Future<SourceTextDocument?>> _active =
      <String, Future<SourceTextDocument?>>{};
  final Map<Uint8List, Future<SourceTextDocument?>> _pendingByBytes =
      Map<Uint8List, Future<SourceTextDocument?>>.identity();

  static String fingerprintFor(Uint8List pdfBytes) =>
      ContentFingerprint.forPdfBytes(pdfBytes);

  /// Async bounded-chunk in-memory PDF fingerprinting. Yields to the event
  /// loop between `Uint8List.sublistView` chunks; output format is identical to
  /// [fingerprintFor].
  static Future<String> fingerprintForAsync(
    Uint8List pdfBytes, {
    int chunkSize = ContentFingerprint.inMemoryHashChunkBytes,
    void Function(int chunkIndex, int chunkLength)? onChunkHashed,
  }) =>
      ContentFingerprint.forPdfBytesAsync(
        pdfBytes,
        chunkSize: chunkSize,
        onChunkHashed: onChunkHashed,
      );

  /// Plain content equality between a saved file path and the selected PDF
  /// bytes already held in memory. Length is checked first, then bytes are
  /// compared in chunks with early stop; no hashing, full-file read or temp
  /// file is used. Filename and length alone are never treated as proof.
  static Future<bool> hasIdenticalContent(
    String savedFilePath,
    Uint8List bytes, {
    int chunkSize = FileContentComparator.defaultChunkBytes,
    void Function(int chunkIndex, int bytesRead)? onChunkRead,
  }) =>
      FileContentComparator.equalsFileBytes(
        savedFilePath,
        bytes,
        chunkSize: chunkSize,
        onChunkRead: onChunkRead,
      );

  static String progressKeyForFingerprint(int ownerId, String fingerprint) =>
      '$ownerId:$fingerprint';

  static String progressKey(int ownerId, Uint8List pdfBytes) =>
      progressKeyForFingerprint(ownerId, fingerprintFor(pdfBytes));

  /// Progress lookup for callers that already computed the async fingerprint.
  /// UI paths must use this instead of synchronously hashing PDF bytes.
  SourceTextProgress? progressForFingerprint(
    int ownerId,
    String fingerprint,
  ) =>
      progressNotifier.value[progressKeyForFingerprint(ownerId, fingerprint)];

  SourceTextProgress? progressFor(int ownerId, Uint8List pdfBytes) =>
      progressForFingerprint(ownerId, fingerprintFor(pdfBytes));

  /// Returns the ready extracted document for a previously computed
  /// fingerprint without hashing PDF bytes synchronously.
  SourceTextDocument? readyDocumentForFingerprint(
    SubjectSource source,
    String fingerprint,
  ) {
    if (!source.isPdf || fingerprint.isEmpty) return null;
    return SourceTextDocument.decodeReady(
      source.text,
      fingerprint: fingerprint,
    );
  }

  /// Returns the ready extracted document only when its fingerprint matches
  /// the supplied PDF bytes and every page exists exactly once in order.
  SourceTextDocument? readyDocument(
    SubjectSource source,
    Uint8List pdfBytes,
  ) {
    if (!source.isPdf || pdfBytes.isEmpty) return null;
    return readyDocumentForFingerprint(source, fingerprintFor(pdfBytes));
  }

  Future<SourceTextDocument?> ensureExtracted({
    required SubjectSource source,
    required Uint8List pdfBytes,
    required AiConfig config,
    required String apiKey,
    bool Function()? isCancelled,
  }) {
    if (!source.isPdf || pdfBytes.isEmpty) {
      return Future<SourceTextDocument?>.value(null);
    }
    // Preserve identical-future deduplication for synchronous concurrent calls
    // while the asynchronous chunked fingerprint is still being computed.
    final Future<SourceTextDocument?>? pending = _pendingByBytes[pdfBytes];
    if (pending != null) return pending;
    late final Future<SourceTextDocument?> tracked;
    tracked = _ensureExtractedAsync(
      source: source,
      pdfBytes: pdfBytes,
      config: config,
      apiKey: apiKey,
      isCancelled: isCancelled,
    ).whenComplete(() {
      if (identical(_pendingByBytes[pdfBytes], tracked)) {
        _pendingByBytes.remove(pdfBytes);
      }
    });
    _pendingByBytes[pdfBytes] = tracked;
    // Allow callers/tests to attach their error handler after an async update;
    // awaiting the returned future still observes the error normally.
    tracked.ignore();
    return tracked;
  }

  Future<SourceTextDocument?> _ensureExtractedAsync({
    required SubjectSource source,
    required Uint8List pdfBytes,
    required AiConfig config,
    required String apiKey,
    bool Function()? isCancelled,
  }) async {
    final int? sourceId = source.id;
    final int observedRevision =
        sourceId == null ? 0 : SourceRevisionTracker.revisionOf(sourceId);
    final String fingerprint = await fingerprintForAsync(pdfBytes);
    await afterInMemoryFingerprint?.call();
    if (isCancelled?.call() == true) {
      throw const SourceTextExtractionException('cancelled');
    }
    // Re-check source-row staleness after the async hashing gap.
    if (sourceId != null &&
        SourceRevisionTracker.revisionOf(sourceId) != observedRevision) {
      throw const SourceTextExtractionException('cancelled');
    }
    if (!await _sourceStillCurrent(source)) {
      throw const SourceTextExtractionException('cancelled');
    }
    await afterSourceStillCurrent?.call();
    if (isCancelled?.call() == true) {
      throw const SourceTextExtractionException('cancelled');
    }
    // Re-check source-row revision after the deterministic gap and before
    // returning a cached Ready document or emitting Ready progress.
    if (sourceId != null &&
        SourceRevisionTracker.revisionOf(sourceId) != observedRevision) {
      throw const SourceTextExtractionException('cancelled');
    }
    final SourceTextDocument? ready =
        SourceTextDocument.decodeReady(source.text, fingerprint: fingerprint);
    if (ready != null) {
      _emit(
        source.materialId,
        fingerprint,
        SourceTextProgress(
          state: SourceTextExtractionState.ready,
          totalPages: ready.totalPages,
          completedPages: ready.totalPages,
        ),
      );
      return ready;
    }
    final String key = '${source.materialId}:$fingerprint';
    final Future<SourceTextDocument?>? running = _active[key];
    if (running != null) return running;
    final Future<SourceTextDocument?> future = _extract(
      source: source,
      pdfBytes: pdfBytes,
      fingerprint: fingerprint,
      config: config,
      apiKey: apiKey,
      isCancelled: isCancelled,
    );
    late final Future<SourceTextDocument?> tracked;
    tracked = future.whenComplete(() {
      if (identical(_active[key], tracked)) _active.remove(key);
    });
    _active[key] = tracked;
    return tracked;
  }

  Future<bool> _sourceStillCurrent(SubjectSource source) async {
    final int? sourceId = source.id;
    if (sourceId == null) return true;
    final SubjectSource? current = await _banks.sourceById(sourceId);
    return current != null &&
        current.isPdf &&
        current.filePath.trim() == source.filePath.trim() &&
        current.fileName.trim() == source.fileName.trim();
  }

  Future<SourceTextDocument?> _extract({
    required SubjectSource source,
    required Uint8List pdfBytes,
    required String fingerprint,
    required AiConfig config,
    required String apiKey,
    bool Function()? isCancelled,
  }) async {
    final int ownerId = source.materialId;
    int totalPages = 0;
    final Map<int, String> collected = <int, String>{};
    _emit(
      ownerId,
      fingerprint,
      const SourceTextProgress(
        state: SourceTextExtractionState.extracting,
      ),
    );
    try {
      final SourceTextCacheEntry? cached = await _store.load(
        ownerId: ownerId,
        fingerprint: fingerprint,
        promptVersion: SourceTextPrompt.version,
      );
      if (cached != null) {
        totalPages = cached.totalPages;
        collected.addAll(cached.pages);
      }
      if (totalPages > 0 && isCompleteSourceTextPages(totalPages, collected)) {
        return await _finalize(
          source: source,
          fingerprint: fingerprint,
          totalPages: totalPages,
          pages: collected,
          pdfBytes: pdfBytes,
        );
      }
      _emit(
        ownerId,
        fingerprint,
        SourceTextProgress(
          state: SourceTextExtractionState.extracting,
          totalPages: totalPages,
          completedPages: collected.length,
        ),
      );

      String fileUri = '';
      Uint8List? inlineBytes = pdfBytes;
      if (pdfBytes.length > AppConstants.aiInlinePdfLimit) {
        fileUri = await _ai.uploadPdfFile(
          config: config,
          apiKey: apiKey,
          bytes: pdfBytes,
          displayName: source.fileName.trim().isEmpty
              ? (source.title.trim().isEmpty
                  ? 'study.pdf'
                  : source.title.trim())
              : source.fileName.trim(),
        );
        inlineBytes = null;
      }

      int currentRangeSize = rangeSize < 1 ? 1 : rangeSize;
      while (true) {
        if (isCancelled?.call() == true) {
          throw const SourceTextExtractionException('cancelled');
        }
        int start = 1;
        if (totalPages > 0) {
          while (start <= totalPages && collected.containsKey(start)) {
            start++;
          }
          if (start > totalPages) break;
        } else {
          while (collected.containsKey(start)) {
            start++;
          }
        }
        final int end = totalPages == 0
            ? start + currentRangeSize - 1
            : min(start + currentRangeSize - 1, totalPages);
        final String prompt = SourceTextPrompt.build(
          startPage: start,
          endPage: end,
          sourceTitle:
              source.title.trim().isEmpty ? source.fileName : source.title,
          totalPagesHint: totalPages == 0 ? null : totalPages,
        );
        AiGenerationOutput output;
        try {
          output = await _ai.generateQuestionsDetailed(
            config: config,
            apiKey: apiKey,
            prompt: prompt,
            pdfBytes: inlineBytes,
            pdfFilename:
                source.fileName.trim().isEmpty ? null : source.fileName,
            responseJsonSchema: SourceTextPrompt.responseSchema,
            fileUri: fileUri.isEmpty ? null : fileUri,
            fileMimeType: fileUri.isEmpty ? null : 'application/pdf',
            thinkingLevel: 'low',
          );
        } on AiException catch (error) {
          if (isCancelled?.call() == true) {
            throw const SourceTextExtractionException('cancelled');
          }
          if (error.code == 'incomplete') {
            if (end > start) {
              currentRangeSize = max(1, (end - start + 1) ~/ 2);
              continue;
            }
            throw SourceTextExtractionException(
              'sourceTextIncomplete',
              detail: error.detail ?? '',
            );
          }
          throw SourceTextExtractionException(
            error.dailyQuota ? 'quotaDaily' : error.code,
            detail: error.detail ?? '',
          );
        }
        final SourceTextRangeResult parsed = _parser.parse(
          raw: output.text,
          startPage: start,
          endPage: end,
          expectedTotalPages: totalPages == 0 ? null : totalPages,
        );
        if (!parsed.isValid) {
          final bool totalChanged = parsed.issues.any(
            (String issue) => issue.contains('totalPages changed'),
          );
          if (!totalChanged && parsed.retryableCoverage) {
            if (end > start) {
              currentRangeSize = max(1, (end - start + 1) ~/ 2);
              continue;
            }
            throw SourceTextExtractionException(
              'sourceTextIncomplete',
              detail: parsed.issues.take(3).join(' '),
            );
          }
          throw SourceTextExtractionException(
            'sourceTextFailed',
            detail: parsed.issues.take(3).join(' '),
          );
        }
        final int parsedTotal = parsed.totalPages!;
        if (totalPages == 0) {
          totalPages = parsedTotal;
        } else if (totalPages != parsedTotal) {
          throw const SourceTextExtractionException(
            'sourceTextFailed',
            detail: 'totalPages changed between ranges.',
          );
        }
        if (parsed.pages.keys.any(collected.containsKey)) {
          if (end > start) {
            currentRangeSize = max(1, (end - start + 1) ~/ 2);
            continue;
          }
          throw const SourceTextExtractionException(
            'sourceTextIncomplete',
            detail: 'Extracted page overlapped an already collected page.',
          );
        }
        collected.addAll(parsed.pages);
        final bool complete = isCompleteSourceTextPages(totalPages, collected);
        if (complete) {
          // Complete cache entries and Ready state are written only after
          // _finalize succeeds in conditionally updating the still-current
          // source row.
          return await _finalize(
            source: source,
            fingerprint: fingerprint,
            totalPages: totalPages,
            pages: collected,
            pdfBytes: pdfBytes,
          );
        }
        await _store.save(
          ownerId: ownerId,
          fingerprint: fingerprint,
          promptVersion: SourceTextPrompt.version,
          totalPages: totalPages,
          pages: collected,
          complete: false,
        );
        _emit(
          ownerId,
          fingerprint,
          SourceTextProgress(
            state: SourceTextExtractionState.extracting,
            totalPages: totalPages,
            completedPages: collected.length,
          ),
        );
      }
      throw const SourceTextExtractionException(
        'sourceTextFailed',
        detail: 'Extraction ended with missing pages.',
      );
    } on SourceTextExtractionException catch (error) {
      if (error.code != 'cancelled') {
        _emit(
          ownerId,
          fingerprint,
          SourceTextProgress(
            state: SourceTextExtractionState.failed,
            totalPages: totalPages,
            completedPages: collected.length,
            errorCode: error.code,
          ),
        );
      }
      rethrow;
    } catch (_) {
      _emit(
        ownerId,
        fingerprint,
        SourceTextProgress(
          state: SourceTextExtractionState.failed,
          totalPages: totalPages,
          completedPages: collected.length,
          errorCode: 'sourceTextFailed',
        ),
      );
      throw const SourceTextExtractionException('sourceTextFailed');
    }
  }

  Future<SourceTextDocument> _finalize({
    required SubjectSource source,
    required String fingerprint,
    required int totalPages,
    required Map<int, String> pages,
    required Uint8List pdfBytes,
  }) async {
    final List<String> ordered = <String>[
      for (int page = 1; page <= totalPages; page++)
        pages[page] ?? SourceTextDocument.unreadable,
    ];
    final String encoded = SourceTextDocument.encode(
      fingerprint: fingerprint,
      pages: ordered,
    );
    final SourceTextDocument? document = SourceTextDocument.decodeReady(
      encoded,
      fingerprint: fingerprint,
    );
    if (document == null || !document.isReady) {
      throw const SourceTextExtractionException('sourceTextFailed');
    }
    final int? sourceId = source.id;
    if (sourceId == null) {
      throw const SourceTextExtractionException('cancelled');
    }
    final int observedRevision = SourceRevisionTracker.revisionOf(sourceId);
    final SubjectSource? initial = await _banks.sourceById(sourceId);
    if (initial == null || !initial.isPdf) {
      throw const SourceTextExtractionException('cancelled');
    }
    final String originalFilePath = source.filePath;
    await beforeFinalizeWrite?.call();
    final String checkPath = originalFilePath.trim();
    if (checkPath.isNotEmpty && await File(checkPath).exists()) {
      if (!await hasIdenticalContent(checkPath, pdfBytes)) {
        throw const SourceTextExtractionException('cancelled');
      }
    }
    final int changed = await _banks.updateSourceTextIfPath(
      id: sourceId,
      expectedFilePath: originalFilePath,
      text: encoded,
    );
    if (changed == 0) {
      throw const SourceTextExtractionException('cancelled');
    }
    if (SourceRevisionTracker.revisionOf(sourceId) != observedRevision) {
      throw const SourceTextExtractionException('cancelled');
    }
    await afterFinalizeUpdate?.call();
    if (SourceRevisionTracker.revisionOf(sourceId) != observedRevision) {
      throw const SourceTextExtractionException('cancelled');
    }
    await _store.save(
      ownerId: source.materialId,
      fingerprint: fingerprint,
      promptVersion: SourceTextPrompt.version,
      totalPages: totalPages,
      pages: pages,
      complete: true,
    );
    if (SourceRevisionTracker.revisionOf(sourceId) != observedRevision) {
      await _store.remove(
        ownerId: source.materialId,
        fingerprint: fingerprint,
        promptVersion: SourceTextPrompt.version,
      );
      throw const SourceTextExtractionException('cancelled');
    }
    // Last validity check is synchronous immediately before Ready emit; there
    // is no await between this check and _emit.
    if (SourceRevisionTracker.revisionOf(sourceId) != observedRevision) {
      throw const SourceTextExtractionException('cancelled');
    }
    _emit(
      source.materialId,
      fingerprint,
      SourceTextProgress(
        state: SourceTextExtractionState.ready,
        totalPages: totalPages,
        completedPages: totalPages,
      ),
    );
    return document;
  }

  void _emit(int ownerId, String fingerprint, SourceTextProgress progress) {
    final String key = '$ownerId:$fingerprint';
    final Map<String, SourceTextProgress> next =
        Map<String, SourceTextProgress>.of(progressNotifier.value);
    next[key] = progress;
    progressNotifier.value = Map<String, SourceTextProgress>.unmodifiable(next);
  }

  /// Deletes a previously stored ready text (used when a PDF is replaced).
  Future<void> clearReadyText(SubjectSource source) async {
    if (source.id == null) return;
    await _banks.updateSource(source.copyWith(text: ''));
  }

  void dispose() {
    progressNotifier.dispose();
  }
}
