import 'dart:convert';

import '../entities/knowledge_map.dart';
import 'generated_questions_parser.dart';

/// Strict parser/validator for one knowledge-map extraction response.
///
/// It never invents pages or items: missing/duplicate pages, unknown kinds,
/// blank/unreadable pages without a reason, or non-empty items on failed pages
/// are reported as issues.
class KnowledgeMapParser {
  const KnowledgeMapParser();

  static const Set<String> allowedKinds = <String>{
    'concept',
    'term',
    'definition',
    'law',
    'formula',
    'example',
  };

  KnowledgeMapParseResult parse({
    required String raw,
    int? expectedTotalPages,
    required int expectedStartPage,
    required int expectedEndPage,
  }) {
    final Object? decoded;
    try {
      decoded = jsonDecode(extractJsonObject(raw));
    } on FormatException {
      return const KnowledgeMapParseResult(
        map: null,
        issues: <String>['Knowledge map response was not valid JSON.'],
      );
    }
    if (decoded is! Map) {
      return const KnowledgeMapParseResult(
        map: null,
        issues: <String>['Knowledge map response was not a JSON object.'],
      );
    }
    final Object? rawTotal = decoded['totalPages'];
    if (rawTotal is! int || rawTotal < 1) {
      return const KnowledgeMapParseResult(
        map: null,
        issues: <String>['Knowledge map must include totalPages >= 1.'],
      );
    }
    final int totalPages = rawTotal;
    if (expectedTotalPages != null && expectedTotalPages != totalPages) {
      return KnowledgeMapParseResult(
        map: null,
        issues: <String>[
          'Knowledge map totalPages $totalPages does not match expected '
              '$expectedTotalPages.',
        ],
      );
    }
    final int actualEnd =
        expectedEndPage > totalPages ? totalPages : expectedEndPage;
    final List<String> issues = <String>[];
    final Object? rawPages = decoded['pages'];
    if (rawPages is! List || rawPages.isEmpty) {
      return const KnowledgeMapParseResult(
        map: null,
        issues: <String>['Knowledge map must list every page.'],
      );
    }
    final Map<int, KnowledgePage> byPage = <int, KnowledgePage>{};
    final Set<String> itemIds = <String>{};
    for (int i = 0; i < rawPages.length; i++) {
      final Object? rawPage = rawPages[i];
      if (rawPage is! Map) {
        issues.add('Knowledge map page entry ${i + 1} is not an object.');
        continue;
      }
      final Map<String, Object?> pageJson = rawPage.cast<String, Object?>();
      final Object? rawNumber = pageJson['page'];
      if (rawNumber is! int || rawNumber < 1 || rawNumber > totalPages) {
        issues.add('Knowledge map page entry ${i + 1} has an invalid page.');
        continue;
      }
      if (byPage.containsKey(rawNumber)) {
        issues.add('Knowledge map page $rawNumber is duplicated.');
        continue;
      }
      final KnowledgePageStatus? status =
          KnowledgePageStatus.fromName(pageJson['status'] as String?);
      if (status == null) {
        issues.add('Knowledge map page $rawNumber has an invalid status.');
        continue;
      }
      final String reason = (pageJson['reason'] as String?)?.trim() ?? '';
      final Object? rawItems = pageJson['items'];
      if (rawItems is! List) {
        issues.add('Knowledge map page $rawNumber must include an items list.');
        continue;
      }
      if (status != KnowledgePageStatus.ok) {
        if (reason.isEmpty) {
          issues.add(
            'Knowledge map page $rawNumber ($status) must include a reason.',
          );
        }
        if (rawItems.isNotEmpty) {
          issues.add(
            'Knowledge map page $rawNumber ($status) must not contain '
            'invented items.',
          );
        }
      } else if (rawItems.isEmpty) {
        issues.add(
          'Knowledge map page $rawNumber is marked ok but has no items.',
        );
      }
      final List<KnowledgeItem> items = <KnowledgeItem>[];
      for (int j = 0; j < rawItems.length; j++) {
        final KnowledgeItem? item = KnowledgeItem.fromJson(
          rawItems[j],
          page: rawNumber,
        );
        if (item == null) {
          issues.add(
            'Knowledge map page $rawNumber item ${j + 1} is malformed.',
          );
          continue;
        }
        if (!allowedKinds.contains(item.kind)) {
          issues.add(
            'Knowledge map item ${item.id} has an unsupported kind '
            '"${item.kind}".',
          );
          continue;
        }
        if (item.quote.length > 500) {
          issues.add(
            'Knowledge map item ${item.id} quote is too long to be a short '
            'verbatim excerpt.',
          );
          continue;
        }
        if (!itemIds.add(item.id)) {
          issues.add('Knowledge map item id "${item.id}" is duplicated.');
          continue;
        }
        items.add(item);
      }
      byPage[rawNumber] = KnowledgePage(
        page: rawNumber,
        status: status,
        reason: reason,
        items: items,
      );
    }
    for (int page = expectedStartPage; page <= actualEnd; page++) {
      if (!byPage.containsKey(page)) {
        issues.add('Knowledge map is missing page $page.');
      }
    }
    for (final int page in byPage.keys) {
      if (page < expectedStartPage || page > actualEnd) {
        issues.add('Knowledge map returned unexpected page $page.');
      }
    }
    if (issues.isNotEmpty) {
      return KnowledgeMapParseResult(map: null, issues: issues);
    }
    final List<KnowledgePage> pages = byPage.values.toList()
      ..sort((KnowledgePage a, KnowledgePage b) => a.page.compareTo(b.page));
    return KnowledgeMapParseResult(
      map: KnowledgeMap(totalPages: totalPages, pages: pages),
      issues: const <String>[],
    );
  }
}

class KnowledgeMapParseResult {
  const KnowledgeMapParseResult({required this.map, required this.issues});

  final KnowledgeMap? map;
  final List<String> issues;

  bool get isValid => map != null && issues.isEmpty;
}
