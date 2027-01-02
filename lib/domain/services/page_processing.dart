import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import '../entities/ai_generated_question.dart';
import 'content_fingerprint.dart';
import 'question_deduplicator.dart';

/// State of one source page during page-by-page generation.
enum SourcePageStatus { pending, processing, completed, skipped, failed }

/// One independently extracted source page with stable identity and status.
class SourcePage {
  const SourcePage({
    required this.pageNumber,
    required this.text,
    required this.sourceId,
    this.sourceTitle = '',
    this.status = SourcePageStatus.pending,
    this.skipReason = '',
    this.error = '',
    this.extractionError = '',
  });

  final int pageNumber;
  final String text;
  final String sourceId;
  final String sourceTitle;
  final SourcePageStatus status;
  final String skipReason;
  final String error;

  /// Set by extraction when no text could be read from this page (for example
  /// an image-only PDF page requiring OCR).
  final String extractionError;

  String get reference => '$sourceId#page:$pageNumber';

  bool get isBlank => text.trim().isEmpty;

  SourcePage copyWith({
    String? text,
    SourcePageStatus? status,
    String? skipReason,
    String? error,
    String? extractionError,
  }) {
    return SourcePage(
      pageNumber: pageNumber,
      text: text ?? this.text,
      sourceId: sourceId,
      sourceTitle: sourceTitle,
      status: status ?? this.status,
      skipReason: skipReason ?? this.skipReason,
      error: error ?? this.error,
      extractionError: extractionError ?? this.extractionError,
    );
  }
}

/// Result of extracting a source document into ordered pages.
class PageExtractionResult {
  const PageExtractionResult({
    required this.sourceFingerprint,
    required this.pages,
    required this.extractionVersion,
  });

  final String sourceFingerprint;
  final List<SourcePage> pages;
  final String extractionVersion;

  int get pageCount => pages.length;
}

/// Result of one page-by-page processing pass.
class PageProcessingResult {
  const PageProcessingResult({
    required this.pages,
    required this.accepted,
    required this.rejectedDuplicates,
    required this.cancelled,
  });

  final List<SourcePage> pages;
  final List<AiGeneratedQuestion> accepted;
  final int rejectedDuplicates;
  final bool cancelled;

  int get totalPages => pages.length;
  int get completedPages => pages
      .where((SourcePage p) => p.status == SourcePageStatus.completed)
      .length;
  int get skippedPages => pages
      .where((SourcePage p) => p.status == SourcePageStatus.skipped)
      .length;
  int get failedPages =>
      pages.where((SourcePage p) => p.status == SourcePageStatus.failed).length;
  int get pendingPages => pages
      .where((SourcePage p) => p.status == SourcePageStatus.pending)
      .length;
  int get generatedCount => accepted.length;

  bool get hasFailedPages => failedPages > 0;
  bool get hasPendingPages => pendingPages > 0;

  /// True only when every page is completed or explicitly skipped.
  bool get allPagesProcessed =>
      pages.isNotEmpty && !hasFailedPages && !hasPendingPages;
}

/// Extracts pages from text sources (form-feed separated) and PDFs.
///
/// PDF extraction is a pure-Dart best-effort content-stream extractor for
/// text-bearing PDFs. Pages with no extractable text are returned with an
/// [SourcePage.extractionError] so the caller records them as failed and never
/// silently skips them or invents content; OCR is not available in the offline
/// application.
class SourcePageExtractor {
  const SourcePageExtractor();

  static const String extractionVersion = 'page-extractor-v1';

  Future<PageExtractionResult> extract({
    required String sourceKind,
    required String sourceText,
    Uint8List? pdfBytes,
    String sourceTitle = '',
  }) async {
    if (sourceKind == 'pdf') {
      final Uint8List bytes = pdfBytes ?? Uint8List(0);
      final String fingerprint =
          await ContentFingerprint.forPdfBytesAsync(bytes);
      return _extractPdfWithFingerprint(
        bytes,
        fingerprint: fingerprint,
        sourceTitle: sourceTitle,
      );
    }
    return extractText(sourceText, sourceTitle: sourceTitle);
  }

  /// Stable SHA-256 fingerprint used to key persisted page extraction.
  String fingerprintFor({
    required String sourceKind,
    required String sourceText,
    Uint8List? pdfBytes,
  }) {
    if (sourceKind == 'pdf') {
      return ContentFingerprint.forPdfBytes(pdfBytes ?? Uint8List(0));
    }
    return ContentFingerprint.forText(sourceText);
  }

  PageExtractionResult extractText(String sourceText,
      {String sourceTitle = ''}) {
    final String fingerprint = fingerprintFor(
      sourceKind: 'text',
      sourceText: sourceText,
    );
    if (sourceText.trim().isEmpty) {
      return PageExtractionResult(
        sourceFingerprint: fingerprint,
        pages: const <SourcePage>[],
        extractionVersion: extractionVersion,
      );
    }
    final List<String> segments = sourceText.split('\f');
    final List<SourcePage> pages = <SourcePage>[
      for (int i = 0; i < segments.length; i++)
        SourcePage(
          pageNumber: i + 1,
          text: segments[i].trim(),
          sourceId: fingerprint,
          sourceTitle: sourceTitle,
        ),
    ];
    return PageExtractionResult(
      sourceFingerprint: fingerprint,
      pages: pages,
      extractionVersion: extractionVersion,
    );
  }

  PageExtractionResult extractPdf(Uint8List bytes, {String sourceTitle = ''}) {
    final String fingerprint = fingerprintFor(
      sourceKind: 'pdf',
      sourceText: '',
      pdfBytes: bytes,
    );
    return _extractPdfWithFingerprint(
      bytes,
      fingerprint: fingerprint,
      sourceTitle: sourceTitle,
    );
  }

  PageExtractionResult _extractPdfWithFingerprint(
    Uint8List bytes, {
    required String fingerprint,
    String sourceTitle = '',
  }) {
    final String raw = latin1.decode(bytes, allowInvalid: true);
    if (bytes.isEmpty) {
      return PageExtractionResult(
        sourceFingerprint: fingerprint,
        pages: const <SourcePage>[],
        extractionVersion: extractionVersion,
      );
    }
    final Map<int, String> objects = <int, String>{};
    for (final RegExpMatch match
        in RegExp(r'(\d+)\s+0\s+obj\b([\s\S]*?)endobj').allMatches(raw)) {
      final int? number = int.tryParse(match.group(1)!);
      if (number != null) objects[number] = match.group(2)!;
    }
    final List<String> pageBodies = <String>[];
    for (final String body in objects.values) {
      if (RegExp(r'/Type\s*/Page\b').hasMatch(body)) {
        pageBodies.add(body);
      }
    }
    final int detected = RegExp(r'/Type\s*/Page\b').allMatches(raw).length;
    final int pageCount = detected > 0
        ? detected
        : (pageBodies.isNotEmpty ? pageBodies.length : 1);
    final List<SourcePage> pages = <SourcePage>[];
    for (int i = 0; i < pageCount; i++) {
      String text = '';
      String extractionError = '';
      if (i >= pageBodies.length) {
        extractionError = 'Page ${i + 1} could not be extracted from the PDF.';
      } else {
        text = _extractTextFromPageBody(pageBodies[i], objects).trim();
        if (text.isEmpty) {
          extractionError =
              'No extractable text on page ${i + 1} (OCR required).';
        }
      }
      pages.add(
        SourcePage(
          pageNumber: i + 1,
          text: text,
          sourceId: fingerprint,
          sourceTitle: sourceTitle,
          extractionError: extractionError,
        ),
      );
    }
    return PageExtractionResult(
      sourceFingerprint: fingerprint,
      pages: pages,
      extractionVersion: extractionVersion,
    );
  }

  String _extractTextFromPageBody(
    String pageBody,
    Map<int, String> objects,
  ) {
    final List<int> contentObjects = <int>[];
    final RegExpMatch? array =
        RegExp(r'/Contents\s*\[([^\]]*)\]').firstMatch(pageBody);
    if (array != null) {
      for (final RegExpMatch ref
          in RegExp(r'(\d+)\s+0\s+R').allMatches(array.group(1)!)) {
        final int? id = int.tryParse(ref.group(1)!);
        if (id != null) contentObjects.add(id);
      }
    } else {
      final RegExpMatch? single =
          RegExp(r'/Contents\s+(\d+)\s+0\s+R').firstMatch(pageBody);
      if (single != null) {
        final int? id = int.tryParse(single.group(1)!);
        if (id != null) contentObjects.add(id);
      }
    }
    final StringBuffer out = StringBuffer();
    for (final int id in contentObjects) {
      final String? object = objects[id];
      if (object == null) continue;
      final String? content = _streamContent(object);
      if (content == null) continue;
      final String extracted = _extractTextOperators(content);
      if (extracted.trim().isNotEmpty) {
        if (out.length > 0) out.write(' ');
        out.write(extracted);
      }
    }
    return out.toString();
  }

  String? _streamContent(String object) {
    final int start = object.indexOf('stream');
    if (start < 0) return null;
    int contentStart = start + 'stream'.length;
    if (contentStart < object.length && object[contentStart] == '\r') {
      contentStart++;
    }
    if (contentStart < object.length && object[contentStart] == '\n') {
      contentStart++;
    }
    final int end = object.indexOf('endstream', contentStart);
    if (end < 0) return null;
    final String header = object.substring(0, start);
    String content = object.substring(contentStart, end);
    if (header.contains('/FlateDecode')) {
      try {
        final List<int> decoded = ZLibDecoder().convert(latin1.encode(content));
        content = latin1.decode(decoded, allowInvalid: true);
      } catch (_) {
        return null;
      }
    }
    return content;
  }

  String _extractTextOperators(String content) {
    final List<String> parts = <String>[];
    final RegExp literalTj = RegExp(r'''\(((?:\\.|[^\\()])*)\)\s*(?:Tj|'|")''');
    for (final RegExpMatch match in literalTj.allMatches(content)) {
      parts.add(_decodePdfLiteral(match.group(1)!));
    }
    final RegExp arrayTj = RegExp(r'\[((?:[^\[\]]|\\.)*)\]\s*TJ');
    for (final RegExpMatch match in arrayTj.allMatches(content)) {
      final String body = match.group(1)!;
      final StringBuffer line = StringBuffer();
      for (final RegExpMatch literal
          in RegExp(r'\(((?:\\.|[^\\()])*)\)').allMatches(body)) {
        line.write(_decodePdfLiteral(literal.group(1)!));
      }
      for (final RegExpMatch hex
          in RegExp(r'<([0-9A-Fa-f\s]+)>').allMatches(body)) {
        line.write(_decodePdfHex(hex.group(1)!));
      }
      if (line.isNotEmpty) parts.add(line.toString());
    }
    final RegExp hexTj = RegExp(r'''<([0-9A-Fa-f\s]+)>\s*(?:Tj|'|")''');
    for (final RegExpMatch match in hexTj.allMatches(content)) {
      parts.add(_decodePdfHex(match.group(1)!));
    }
    return parts.where((String p) => p.trim().isNotEmpty).join(' ');
  }

  String _decodePdfLiteral(String value) {
    final StringBuffer out = StringBuffer();
    for (int i = 0; i < value.length; i++) {
      final String ch = value[i];
      if (ch != '\\' || i + 1 >= value.length) {
        out.write(ch);
        continue;
      }
      i++;
      final String next = value[i];
      switch (next) {
        case 'n':
          out.write('\n');
          break;
        case 'r':
          out.write('\r');
          break;
        case 't':
          out.write('\t');
          break;
        case 'b':
          out.write('\b');
          break;
        case 'f':
          out.write('\f');
          break;
        case '(':
        case ')':
        case '\\':
          out.write(next);
          break;
        default:
          if (RegExp(r'[0-7]').hasMatch(next)) {
            String octal = next;
            for (int j = 0; j < 2 && i + 1 < value.length; j++) {
              final String candidate = value[i + 1];
              if (!RegExp(r'[0-7]').hasMatch(candidate)) break;
              i++;
              octal += candidate;
            }
            out.writeCharCode(int.parse(octal, radix: 8));
          } else {
            out.write(next);
          }
          break;
      }
    }
    return out.toString();
  }

  String _decodePdfHex(String hex) {
    final String cleaned = hex.replaceAll(RegExp(r'\s+'), '');
    final StringBuffer out = StringBuffer();
    for (int i = 0; i + 1 < cleaned.length; i += 2) {
      final int? code = int.tryParse(cleaned.substring(i, i + 2), radix: 16);
      if (code != null) out.writeCharCode(code);
    }
    return out.toString();
  }
}

/// Deterministic page-by-page processing coordinator.
///
/// Pages are processed in order; each page receives only its own text, blank
/// pages are recorded as skipped with a reason, extraction failures are
/// recorded as failed, completed pages are never mixed with later-page content,
/// and duplicates are filtered across pages. Completed/skipped pages are
/// retained on resume; failed pages can be retried selectively.
class PageByPageProcessor {
  const PageByPageProcessor({
    this.deduplicator = const QuestionDeduplicator(),
    int maxConcurrency = 1,
  }) : maxConcurrency =
            maxConcurrency < 1 ? 1 : (maxConcurrency > 3 ? 3 : maxConcurrency);

  final QuestionDeduplicator deduplicator;

  /// Conservative upper bound for parallel page requests (1..3).
  final int maxConcurrency;

  Future<PageProcessingResult> process({
    required List<SourcePage> pages,
    required int requestedCount,
    required List<DedupeRecord> existing,
    Future<List<AiGeneratedQuestion>> Function(SourcePage page)? generatePage,
    Future<List<AiGeneratedQuestion>> Function(SourcePage page, int quota)?
        generatePageWithQuota,
    bool Function()? isCancelled,
    bool Function(Object error)? isFatalError,
    bool retryFailedOnly = false,
    List<SourcePage> previousPages = const <SourcePage>[],
    FutureOr<void> Function(List<SourcePage> pages)? onPagesChanged,
    Future<void> Function(SourcePage page, List<AiGeneratedQuestion> accepted)?
        onPageAccepted,
    Future<int> Function(SourcePage page, List<AiGeneratedQuestion> accepted)?
        onPagePersisted,
  }) async {
    final Map<int, SourcePage> previousByNumber = <int, SourcePage>{
      for (final SourcePage page in previousPages) page.pageNumber: page,
    };
    final List<SourcePage> state = <SourcePage>[];
    final List<AiGeneratedQuestion> accepted = <AiGeneratedQuestion>[];
    final List<DedupeRecord> seen = List<DedupeRecord>.of(existing);
    int rejectedDuplicates = 0;
    bool cancelled = false;

    Future<void> notify() async {
      if (onPagesChanged != null) {
        await onPagesChanged(List<SourcePage>.unmodifiable(state));
      }
    }

    Future<_PageAttempt> runPage(SourcePage page, int quota) async {
      try {
        final List<AiGeneratedQuestion> questions;
        if (generatePageWithQuota != null) {
          questions = await generatePageWithQuota(page, quota);
        } else if (generatePage != null) {
          questions = await generatePage(page);
        } else {
          throw StateError('A page generator callback is required.');
        }
        return _PageAttempt(page: page, questions: questions);
      } catch (error) {
        if (isFatalError?.call(error) == true) {
          return _PageAttempt(page: page, fatalError: error);
        }
        return _PageAttempt(page: page, error: '$error');
      }
    }

    int index = 0;
    while (index < pages.length) {
      final SourcePage page = pages[index];
      final SourcePage? previous = previousByNumber[page.pageNumber];
      if (previous != null) {
        final bool isFinished = previous.status == SourcePageStatus.completed ||
            previous.status == SourcePageStatus.skipped;
        if (isFinished ||
            (retryFailedOnly && previous.status != SourcePageStatus.failed)) {
          state.add(previous);
          await notify();
          index++;
          continue;
        }
      }
      if (isCancelled?.call() == true) {
        cancelled = true;
        state.add(page);
        await notify();
        index++;
        continue;
      }
      if (accepted.length >= requestedCount && requestedCount > 0) {
        final SourcePage skipped = page.copyWith(
          status: SourcePageStatus.skipped,
          skipReason: 'Requested count already reached.',
        );
        state.add(skipped);
        await notify();
        index++;
        continue;
      }
      if (page.extractionError.isNotEmpty) {
        final SourcePage failed = page.copyWith(
          status: SourcePageStatus.failed,
          error: page.extractionError,
        );
        state.add(failed);
        await notify();
        index++;
        continue;
      }
      if (page.isBlank) {
        final SourcePage skipped = page.copyWith(
          status: SourcePageStatus.skipped,
          skipReason: 'Blank or irrelevant page.',
        );
        state.add(skipped);
        await notify();
        index++;
        continue;
      }

      // Collect a bounded batch of consecutive eligible pages. Each page still
      // receives only its own text and its own independent validation/dedupe.
      final List<SourcePage> batch = <SourcePage>[page];
      int cursor = index + 1;
      while (batch.length < maxConcurrency && cursor < pages.length) {
        final SourcePage candidate = pages[cursor];
        final SourcePage? candidatePrevious =
            previousByNumber[candidate.pageNumber];
        if (candidatePrevious != null) {
          final bool isFinished =
              candidatePrevious.status == SourcePageStatus.completed ||
                  candidatePrevious.status == SourcePageStatus.skipped;
          if (isFinished ||
              (retryFailedOnly &&
                  candidatePrevious.status != SourcePageStatus.failed)) {
            break;
          }
        }
        if (candidate.extractionError.isNotEmpty || candidate.isBlank) break;
        batch.add(candidate);
        cursor++;
      }

      // Allocate the requested count across all usable remaining pages before
      // generating this batch; later pages receive any shortfall.
      final int usableRemaining =
          pages.sublist(index).where((SourcePage candidate) {
        final SourcePage? prev = previousByNumber[candidate.pageNumber];
        if (prev != null &&
            (prev.status == SourcePageStatus.completed ||
                prev.status == SourcePageStatus.skipped)) {
          return false;
        }
        if (prev != null &&
            retryFailedOnly &&
            prev.status != SourcePageStatus.failed) {
          return false;
        }
        return candidate.extractionError.isEmpty && !candidate.isBlank;
      }).length;
      final List<int> quotas = <int>[];
      int plannedRemaining = requestedCount > 0
          ? (requestedCount - accepted.length).clamp(0, requestedCount)
          : 0;
      int plannedUsable = usableRemaining;
      for (int j = 0; j < batch.length; j++) {
        int quota;
        if (requestedCount <= 0 ||
            plannedRemaining <= 0 ||
            plannedUsable <= 0) {
          quota = 0;
        } else {
          quota = (plannedRemaining / plannedUsable).ceil();
          if (quota > plannedRemaining) quota = plannedRemaining;
        }
        quotas.add(quota);
        plannedRemaining =
            plannedRemaining > quota ? plannedRemaining - quota : 0;
        if (plannedUsable > 1) plannedUsable--;
      }

      final int batchStart = state.length;
      for (final SourcePage item in batch) {
        final SourcePage processing =
            item.copyWith(status: SourcePageStatus.processing);
        state.add(processing);
      }
      await notify();
      final List<_PageAttempt> attempts =
          await Future.wait(<Future<_PageAttempt>>[
        for (int j = 0; j < batch.length; j++) runPage(batch[j], quotas[j]),
      ]);
      Object? fatal;
      for (final _PageAttempt attempt in attempts) {
        if (attempt.fatalError != null) {
          fatal = attempt.fatalError;
          break;
        }
      }
      if (fatal != null) {
        for (int j = 0; j < batch.length; j++) {
          state[batchStart + j] = batch[j].copyWith(
            status: SourcePageStatus.pending,
            skipReason: '',
            error: '',
          );
        }
        for (final SourcePage remaining in pages.sublist(cursor)) {
          state.add(remaining);
        }
        await notify();
        throw fatal;
      }

      final bool stopRequested = isCancelled?.call() == true;
      for (int j = 0; j < attempts.length; j++) {
        final _PageAttempt attempt = attempts[j];
        final SourcePage item = attempt.page;
        if (attempt.error != null) {
          state[batchStart + j] = item.copyWith(
            status: stopRequested
                ? SourcePageStatus.pending
                : SourcePageStatus.failed,
            error: stopRequested ? '' : attempt.error,
          );
          await notify();
          continue;
        }
        if (quotas[j] <= 0 ||
            (accepted.length >= requestedCount && requestedCount > 0)) {
          state[batchStart + j] = item.copyWith(
            status: SourcePageStatus.skipped,
            skipReason: 'Requested count already reached.',
          );
          await notify();
          continue;
        }
        final List<AiGeneratedQuestion> candidates =
            attempt.questions ?? const <AiGeneratedQuestion>[];
        final List<AiGeneratedQuestion> filtered = deduplicator.filter(
          candidates,
          existing: seen,
        );
        rejectedDuplicates += candidates.length - filtered.length;
        final int remaining = requestedCount > 0
            ? (requestedCount - accepted.length).clamp(0, requestedCount)
            : filtered.length;
        final int limit = min(remaining, quotas[j]);
        final List<AiGeneratedQuestion> pageAccepted = filtered
            .take(limit)
            .map(
              (AiGeneratedQuestion q) => q.copyWith(
                sourcePage: item.pageNumber,
                sourceReference: item.reference,
              ),
            )
            .toList(growable: false);
        int persistedCount = pageAccepted.length;
        if (pageAccepted.isNotEmpty) {
          if (onPagePersisted != null) {
            final int saved = await onPagePersisted(item, pageAccepted);
            persistedCount = saved.clamp(0, pageAccepted.length);
          } else if (onPageAccepted != null) {
            await onPageAccepted(item, pageAccepted);
          }
        }
        final List<AiGeneratedQuestion> acceptedForProgress =
            persistedCount == pageAccepted.length
                ? pageAccepted
                : pageAccepted.take(persistedCount).toList(growable: false);
        accepted.addAll(acceptedForProgress);
        seen.addAll(pageAccepted.map(DedupeRecord.fromGenerated));
        state[batchStart + j] = item.copyWith(
          status: stopRequested
              ? SourcePageStatus.pending
              : SourcePageStatus.completed,
          error: '',
          skipReason: '',
        );
        await notify();
      }
      if (stopRequested) {
        cancelled = true;
        for (final SourcePage remaining in pages.sublist(cursor)) {
          state.add(remaining);
        }
        await notify();
        break;
      }
      index = cursor;
    }

    return PageProcessingResult(
      pages: state,
      accepted: accepted,
      rejectedDuplicates: rejectedDuplicates,
      cancelled: cancelled,
    );
  }
}

class _PageAttempt {
  const _PageAttempt({
    required this.page,
    this.questions,
    this.error,
    this.fatalError,
  });

  final SourcePage page;
  final List<AiGeneratedQuestion>? questions;
  final String? error;
  final Object? fatalError;
}
