import '../entities/generation_plan.dart';
import '../entities/knowledge_map.dart';

/// Allocates knowledge-map items to generation requests before any model call.
///
/// Coverage rule: take one item from every page before taking a second item
/// from any page (cover all pages first), then append remaining items in
/// descending importance order. No item is reused. The plan is deterministic so
/// it can be persisted and resumed unchanged.
class GenerationAllocator {
  const GenerationAllocator();

  GenerationPlan allocate({
    required KnowledgeMap map,
    required int requestedCount,
    int itemsPerRequest = 10,
  }) {
    final int perRequest = itemsPerRequest < 1 ? 1 : itemsPerRequest;
    final List<KnowledgePage> pages = map.pages
        .where((KnowledgePage page) => page.isOk && page.items.isNotEmpty)
        .toList()
      ..sort((KnowledgePage a, KnowledgePage b) => a.page.compareTo(b.page));
    final Map<int, List<KnowledgeItem>> byPage = <int, List<KnowledgeItem>>{};
    for (final KnowledgePage page in pages) {
      final List<KnowledgeItem> items = List<KnowledgeItem>.of(page.items)
        ..sort((KnowledgeItem a, KnowledgeItem b) {
          final int importance = b.importance.compareTo(a.importance);
          return importance != 0 ? importance : a.id.compareTo(b.id);
        });
      byPage[page.page] = items;
    }
    final List<KnowledgeItem> ordered = <KnowledgeItem>[];
    final Set<String> usedIds = <String>{};
    // First pass: one item per page covers every page before any page gets a
    // second item.
    for (final KnowledgePage page in pages) {
      final List<KnowledgeItem> items = byPage[page.page]!;
      if (items.isEmpty) continue;
      final KnowledgeItem first = items.first;
      if (usedIds.add(first.id)) ordered.add(first);
    }
    // Remaining items: importance first, deterministic ties.
    final List<KnowledgeItem> remaining = <KnowledgeItem>[
      for (final KnowledgePage page in pages)
        for (final KnowledgeItem item in byPage[page.page]!.skip(1))
          if (!usedIds.contains(item.id)) item,
    ]..sort((KnowledgeItem a, KnowledgeItem b) {
        final int importance = b.importance.compareTo(a.importance);
        if (importance != 0) return importance;
        final int page = a.page.compareTo(b.page);
        return page != 0 ? page : a.id.compareTo(b.id);
      });
    for (final KnowledgeItem item in remaining) {
      if (usedIds.add(item.id)) ordered.add(item);
    }
    final int requested = requestedCount < 0 ? 0 : requestedCount;
    final List<KnowledgeItem> selected =
        ordered.take(requested).toList(growable: false);
    final List<AllocationBatch> batches = <AllocationBatch>[];
    for (int i = 0; i < selected.length; i += perRequest) {
      final int end =
          i + perRequest > selected.length ? selected.length : i + perRequest;
      batches.add(
        AllocationBatch(
          index: batches.length + 1,
          items: selected.sublist(i, end),
        ),
      );
    }
    return GenerationPlan(
      requestedCount: requested,
      itemsPerRequest: perRequest,
      batches: batches,
    );
  }
}
