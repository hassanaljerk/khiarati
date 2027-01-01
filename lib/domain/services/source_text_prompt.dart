import 'dart:convert';

/// Prompt, schema and strict parser for once-per-PDF text extraction.
///
/// Gemini receives the actual PDF and extracts one bounded page range at a
/// time (10 pages by default). Layout may change, but wording is preserved,
/// unreadable parts are marked `[unreadable]`, and page boundaries are explicit.
class SourceTextPrompt {
  const SourceTextPrompt._();

  static const String version = 'source-text-v1';

  static const Map<String, Object?> responseSchema = <String, Object?>{
    'type': 'object',
    'properties': <String, Object?>{
      'totalPages': <String, Object?>{'type': 'integer'},
      'pages': <String, Object?>{
        'type': 'array',
        'items': <String, Object?>{
          'type': 'object',
          'properties': <String, Object?>{
            'page': <String, Object?>{'type': 'integer'},
            'text': <String, Object?>{'type': 'string'},
          },
          'required': <String>['page', 'text'],
          'additionalProperties': false,
        },
      },
    },
    'required': <String>['totalPages', 'pages'],
    'additionalProperties': false,
  };

  static String build({
    required int startPage,
    required int endPage,
    required String sourceTitle,
    int? totalPagesHint,
  }) {
    final String title =
        sourceTitle.trim().isEmpty ? 'the attached PDF' : sourceTitle.trim();
    return '''Extract the source text from $title for PDF pages $startPage through $endPage inclusive.

This is a faithful text-extraction task, not a summary and not question generation.
Rules:
1. Return valid JSON only with the shape:
   {"totalPages": <integer>, "pages": [{"page": <integer>, "text": "<string>"}]}
2. "totalPages" is the total number of pages in the complete attached PDF${totalPagesHint == null ? '' : ' (previously observed: $totalPagesHint; it must not change)'}.
3. Return exactly one entry for every page in the requested range $startPage..$endPage${totalPagesHint == null ? '' : ' (clamped to the real final page)'}, in ascending page order, with the exact integer page number.
4. Preserve all wording, numbers, symbols and meaning from each page. Do not add facts, do not summarise, do not omit content. You may normalise layout/whitespace.
5. Mark any genuinely unreadable text as [unreadable] instead of guessing. An entirely unreadable page still gets an entry whose text contains [unreadable].
6. Never include form-feed characters. Keep each page's text in its own entry; never merge pages or place a page in the wrong entry.

If the response would be truncated, reduce the amount of requested pages is not allowed; the caller will retry a smaller range. Return the complete requested range only.''';
  }
}

class SourceTextRangeResult {
  const SourceTextRangeResult({
    required this.totalPages,
    required this.pages,
    required this.issues,
    this.retryableCoverage = false,
  });

  final int? totalPages;
  final Map<int, String> pages;
  final List<String> issues;

  /// True when valid JSON covered the requested range incompletely (missing,
  /// duplicate, out-of-range or unusable page entries). The caller may retry
  /// the affected range in smaller pieces.
  final bool retryableCoverage;

  bool get isValid => issues.isEmpty && totalPages != null && pages.isNotEmpty;
}

class SourceTextParser {
  const SourceTextParser();

  SourceTextRangeResult parse({
    required String raw,
    required int startPage,
    required int endPage,
    int? expectedTotalPages,
  }) {
    final List<String> issues = <String>[];
    Object? decoded;
    try {
      decoded = jsonDecode(raw.trim());
    } on FormatException {
      return const SourceTextRangeResult(
        totalPages: null,
        pages: <int, String>{},
        issues: <String>['Response was not valid JSON.'],
      );
    }
    if (decoded is! Map) {
      return const SourceTextRangeResult(
        totalPages: null,
        pages: <int, String>{},
        issues: <String>['Response JSON was not an object.'],
      );
    }
    final Object? rawTotal = decoded['totalPages'];
    final int? totalPages = rawTotal is int ? rawTotal : null;
    if (totalPages == null || totalPages < 1) {
      issues.add('totalPages must be a positive integer.');
    } else if (expectedTotalPages != null && totalPages != expectedTotalPages) {
      issues.add('totalPages changed between ranges.');
    }
    final Object? rawPages = decoded['pages'];
    if (rawPages is! List) {
      issues.add('pages must be an array.');
      return SourceTextRangeResult(
        totalPages: totalPages,
        pages: const <int, String>{},
        issues: issues,
      );
    }
    final Map<int, String> pages = <int, String>{};
    bool retryableCoverage = false;
    final int limit = totalPages == null
        ? endPage
        : (endPage > totalPages ? totalPages : endPage);
    for (int i = 0; i < rawPages.length; i++) {
      final Object? row = rawPages[i];
      if (row is! Map) {
        issues.add('pages[$i] was not an object.');
        retryableCoverage = true;
        continue;
      }
      final Object? rawPage = row['page'];
      final Object? rawText = row['text'];
      if (rawPage is! int) {
        issues.add('pages[$i].page must be an integer.');
        retryableCoverage = true;
        continue;
      }
      if (rawPage < startPage || rawPage > limit) {
        issues.add('Page $rawPage is outside the requested range.');
        retryableCoverage = true;
        continue;
      }
      if (rawText is! String) {
        issues.add('Page $rawPage has no text string.');
        retryableCoverage = true;
        continue;
      }
      final String text = rawText
          .replaceAll('\u000c', '\n')
          .replaceAll('\r\n', '\n')
          .replaceAll('\r', '\n')
          .trim();
      if (text.isEmpty) {
        issues.add('Page $rawPage was empty instead of [unreadable].');
        retryableCoverage = true;
        continue;
      }
      if (pages.containsKey(rawPage)) {
        issues.add('Page $rawPage appeared more than once.');
        retryableCoverage = true;
        continue;
      }
      pages[rawPage] = text;
    }
    if (totalPages != null && totalPages >= startPage) {
      for (int page = startPage; page <= limit; page++) {
        if (!pages.containsKey(page)) {
          issues.add('Page $page was missing from the range response.');
          retryableCoverage = true;
        }
      }
    }
    return SourceTextRangeResult(
      totalPages: totalPages,
      pages: pages,
      issues: issues,
      retryableCoverage: retryableCoverage,
    );
  }
}
