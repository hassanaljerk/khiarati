import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/domain/entities/generation_plan.dart';
import 'package:khiarati/domain/entities/knowledge_map.dart';
import 'package:khiarati/domain/services/generation_allocator.dart';

KnowledgeItem item(String id, int page, int importance) => KnowledgeItem(
      id: id,
      kind: 'concept',
      statement: 'Statement $id',
      quote: 'Quote $id',
      importance: importance,
      page: page,
    );

KnowledgeMap map() => KnowledgeMap(
      totalPages: 4,
      pages: <KnowledgePage>[
        KnowledgePage(
          page: 1,
          status: KnowledgePageStatus.ok,
          reason: '',
          items: <KnowledgeItem>[item('p1-a', 1, 5), item('p1-b', 1, 1)],
        ),
        KnowledgePage(
          page: 2,
          status: KnowledgePageStatus.ok,
          reason: '',
          items: <KnowledgeItem>[item('p2-a', 2, 4), item('p2-b', 2, 2)],
        ),
        KnowledgePage(
          page: 3,
          status: KnowledgePageStatus.blank,
          reason: 'Blank page.',
          items: const <KnowledgeItem>[],
        ),
        KnowledgePage(
          page: 4,
          status: KnowledgePageStatus.ok,
          reason: '',
          items: <KnowledgeItem>[item('p4-a', 4, 3)],
        ),
      ],
    );

void main() {
  const GenerationAllocator allocator = GenerationAllocator();

  test('covers every page before reusing any page, then sorts by importance',
      () {
    final GenerationPlan plan = allocator.allocate(
      map: map(),
      requestedCount: 5,
      itemsPerRequest: 2,
    );
    expect(plan.allItems.map((KnowledgeItem i) => i.id), <String>[
      'p1-a', // first item from page 1
      'p2-a', // first item from page 2 (page 3 blank)
      'p4-a', // first item from page 4 -> all pages covered
      'p2-b', // remaining sorted by importance: 2 then 1
      'p1-b',
    ]);
    expect(plan.batches.map((AllocationBatch b) => b.index), <int>[1, 2, 3]);
    expect(plan.batches[0].items, hasLength(2));
    expect(plan.batches[1].items, hasLength(2));
    expect(plan.batches[2].items, hasLength(1));
    expect(plan.allItems.map((KnowledgeItem i) => i.id).toSet().length, 5);
  });

  test('caps at requested count and never reuses an item', () {
    final GenerationPlan plan = allocator.allocate(
      map: map(),
      requestedCount: 2,
      itemsPerRequest: 10,
    );
    expect(plan.allItems.map((KnowledgeItem i) => i.id), <String>[
      'p1-a',
      'p2-a',
    ]);
    expect(plan.batches, hasLength(1));
  });

  test('persisted plan round-trips and keeps the same allocation', () {
    final GenerationPlan original = allocator.allocate(
      map: map(),
      requestedCount: 4,
      itemsPerRequest: 2,
    );
    final GenerationPlan? restored = GenerationPlan.fromJson(original.toJson());
    expect(restored, isNotNull);
    expect(
      restored!.allItems.map((KnowledgeItem i) => i.id).toList(),
      original.allItems.map((KnowledgeItem i) => i.id).toList(),
    );
    expect(restored.batches, hasLength(2));
    expect(restored.batches.first.items.first.page, 1);
  });
}
