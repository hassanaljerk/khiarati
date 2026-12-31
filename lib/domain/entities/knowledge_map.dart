/// One structured knowledge item extracted from a source page.
class KnowledgeItem {
  const KnowledgeItem({
    required this.id,
    required this.kind,
    required this.statement,
    required this.quote,
    required this.importance,
    required this.page,
  });

  final String id;

  /// concept | term | definition | law | formula | example
  final String kind;
  final String statement;

  /// Short verbatim excerpt in the original source language.
  final String quote;
  final int importance;
  final int page;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'kind': kind,
        'statement': statement,
        'quote': quote,
        'importance': importance,
        'page': page,
      };

  static KnowledgeItem? fromJson(Object? raw, {required int page}) {
    if (raw is! Map) return null;
    final Map<String, Object?> map = raw.cast<String, Object?>();
    final Object? id = map['id'];
    final Object? kind = map['kind'];
    final Object? statement = map['statement'];
    final Object? quote = map['quote'];
    final Object? importance = map['importance'];
    if (id is! String || id.trim().isEmpty) return null;
    if (kind is! String || kind.trim().isEmpty) return null;
    if (statement is! String || statement.trim().isEmpty) return null;
    if (quote is! String || quote.trim().isEmpty) return null;
    if (importance is! int || importance < 1 || importance > 5) return null;
    return KnowledgeItem(
      id: id.trim(),
      kind: kind.trim(),
      statement: statement.trim(),
      quote: quote.trim(),
      importance: importance,
      page: page,
    );
  }
}

enum KnowledgePageStatus {
  ok,
  blank,
  unreadable,
  failed;

  static KnowledgePageStatus? fromName(String? value) {
    for (final KnowledgePageStatus status in KnowledgePageStatus.values) {
      if (status.name == value) return status;
    }
    return null;
  }
}

/// One page of a knowledge map. Every source page is represented, including
/// blank and unreadable pages with a reason.
class KnowledgePage {
  const KnowledgePage({
    required this.page,
    required this.status,
    required this.reason,
    required this.items,
  });

  final int page;
  final KnowledgePageStatus status;
  final String reason;
  final List<KnowledgeItem> items;

  bool get isOk => status == KnowledgePageStatus.ok;
  bool get isFailed =>
      status == KnowledgePageStatus.unreadable ||
      status == KnowledgePageStatus.failed;

  Map<String, Object?> toJson() => <String, Object?>{
        'page': page,
        'status': status.name,
        'reason': reason,
        'items': <Map<String, Object?>>[
          for (final KnowledgeItem item in items) item.toJson(),
        ],
      };
}

/// A complete, ordered page-by-page map of the knowledge in a source.
class KnowledgeMap {
  const KnowledgeMap({required this.totalPages, required this.pages});

  final int totalPages;
  final List<KnowledgePage> pages;

  List<KnowledgePage> get okPages =>
      pages.where((KnowledgePage p) => p.isOk).toList(growable: false);

  int get pagesRead => pages
      .where((KnowledgePage p) =>
          p.status == KnowledgePageStatus.ok ||
          p.status == KnowledgePageStatus.blank)
      .length;

  int get failedPages => pages.where((KnowledgePage p) => p.isFailed).length;

  int get skippedPages => pages
      .where((KnowledgePage p) => p.status == KnowledgePageStatus.blank)
      .length;

  List<KnowledgeItem> get items => <KnowledgeItem>[
        for (final KnowledgePage page in pages) ...page.items,
      ];

  List<String> get quotes => <String>[
        for (final KnowledgeItem item in items)
          if (item.quote.trim().isNotEmpty) item.quote.trim(),
      ];

  Map<String, Object?> toJson() => <String, Object?>{
        'totalPages': totalPages,
        'pages': <Map<String, Object?>>[
          for (final KnowledgePage page in pages) page.toJson(),
        ],
      };
}
