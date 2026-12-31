import 'knowledge_map.dart';

/// One allocated generation request: only these items are sent to the model.
class AllocationBatch {
  const AllocationBatch({required this.index, required this.items});

  final int index;
  final List<KnowledgeItem> items;

  Map<String, Object?> toJson() => <String, Object?>{
        'index': index,
        'items': <Map<String, Object?>>[
          for (final KnowledgeItem item in items) item.toJson(),
        ],
      };

  static AllocationBatch? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final Map<String, Object?> map = raw.cast<String, Object?>();
    final int? index = map['index'] as int?;
    final Object? rawItems = map['items'];
    if (index == null || rawItems is! List) return null;
    final List<KnowledgeItem> items = <KnowledgeItem>[];
    for (final Object? item in rawItems) {
      final KnowledgeItem? parsed = KnowledgeItem.fromJson(item, page: 0);
      if (parsed == null) return null;
      final int page = (item is Map ? (item['page'] as int?) : null) ?? 0;
      if (page < 1) return null;
      items.add(
        KnowledgeItem(
          id: parsed.id,
          kind: parsed.kind,
          statement: parsed.statement,
          quote: parsed.quote,
          importance: parsed.importance,
          page: page,
        ),
      );
    }
    return AllocationBatch(index: index, items: items);
  }
}

/// Persisted allocation plan for one operation. Resume reuses this exact plan
/// instead of recalculating quotas from the full requested count.
class GenerationPlan {
  const GenerationPlan({
    required this.requestedCount,
    required this.itemsPerRequest,
    required this.batches,
  });

  final int requestedCount;
  final int itemsPerRequest;
  final List<AllocationBatch> batches;

  int get totalItems => batches.fold<int>(
        0,
        (int sum, AllocationBatch batch) => sum + batch.items.length,
      );

  List<KnowledgeItem> get allItems => <KnowledgeItem>[
        for (final AllocationBatch batch in batches) ...batch.items,
      ];

  Map<String, Object?> toJson() => <String, Object?>{
        'requestedCount': requestedCount,
        'itemsPerRequest': itemsPerRequest,
        'batches': <Map<String, Object?>>[
          for (final AllocationBatch batch in batches) batch.toJson(),
        ],
      };

  static GenerationPlan? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final Map<String, Object?> map = raw.cast<String, Object?>();
    final int? requested = map['requestedCount'] as int?;
    final int? perRequest = map['itemsPerRequest'] as int?;
    final Object? rawBatches = map['batches'];
    if (requested == null || perRequest == null || rawBatches is! List) {
      return null;
    }
    final List<AllocationBatch> batches = <AllocationBatch>[];
    for (final Object? rawBatch in rawBatches) {
      final AllocationBatch? batch = AllocationBatch.fromJson(rawBatch);
      if (batch == null) return null;
      batches.add(batch);
    }
    return GenerationPlan(
      requestedCount: requested,
      itemsPerRequest: perRequest,
      batches: batches,
    );
  }
}
