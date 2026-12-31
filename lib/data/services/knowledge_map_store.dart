import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../../domain/entities/knowledge_map.dart';

/// File-backed knowledge-map cache. The key is owner + source fingerprint +
/// extraction prompt version + model, so the same source map is reused across
/// question types while a changed source, prompt version or model invalidates
/// it. Partial maps may be saved so a stopped extraction can resume without
/// repeating completed ranges.
class KnowledgeMapStore {
  KnowledgeMapStore({required this.directory});

  final String directory;

  String cacheKey({
    required int ownerId,
    required String sourceFingerprint,
    required String promptVersion,
    required String model,
  }) =>
      '$ownerId|$sourceFingerprint|$promptVersion|$model';

  String _hash(String value) {
    int hash = 0x811c9dc5;
    for (final int code in value.codeUnits) {
      hash ^= code;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    return hash.toRadixString(16).padLeft(8, '0');
  }

  String _path(String key, int ownerId) => p.join(
        directory,
        'map_${ownerId}_${_hash(key)}.json',
      );

  Future<KnowledgeMapCacheEntry?> load({
    required int ownerId,
    required String sourceFingerprint,
    required String promptVersion,
    required String model,
  }) async {
    final String key = cacheKey(
      ownerId: ownerId,
      sourceFingerprint: sourceFingerprint,
      promptVersion: promptVersion,
      model: model,
    );
    final File file = File(_path(key, ownerId));
    if (!await file.exists()) return null;
    try {
      final Object? decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map) return null;
      final Map<String, Object?> json = decoded.cast<String, Object?>();
      if (json['cacheKey'] != key) return null;
      final Object? rawMap = json['map'];
      if (rawMap is! Map) return null;
      final Map<String, Object?> mapJson = rawMap.cast<String, Object?>();
      final int totalPages = (mapJson['totalPages'] as int?) ?? 0;
      final Object? rawPages = mapJson['pages'];
      if (totalPages < 1 || rawPages is! List) return null;
      final List<KnowledgePage> pages = <KnowledgePage>[];
      for (final Object? rawPage in rawPages) {
        if (rawPage is! Map) return null;
        final Map<String, Object?> pageJson = rawPage.cast<String, Object?>();
        final int page = (pageJson['page'] as int?) ?? 0;
        final KnowledgePageStatus? status =
            KnowledgePageStatus.fromName(pageJson['status'] as String?);
        if (page < 1 || page > totalPages || status == null) return null;
        final List<KnowledgeItem> items = <KnowledgeItem>[];
        final Object? rawItems = pageJson['items'];
        if (rawItems is! List) return null;
        for (final Object? rawItem in rawItems) {
          final KnowledgeItem? item =
              KnowledgeItem.fromJson(rawItem, page: page);
          if (item == null) return null;
          items.add(item);
        }
        pages.add(
          KnowledgePage(
            page: page,
            status: status,
            reason: (pageJson['reason'] as String?) ?? '',
            items: items,
          ),
        );
      }
      pages
          .sort((KnowledgePage a, KnowledgePage b) => a.page.compareTo(b.page));
      return KnowledgeMapCacheEntry(
        map: KnowledgeMap(totalPages: totalPages, pages: pages),
        complete: json['complete'] == true,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> save({
    required int ownerId,
    required String sourceFingerprint,
    required String promptVersion,
    required String model,
    required KnowledgeMap map,
    required bool complete,
  }) async {
    final String key = cacheKey(
      ownerId: ownerId,
      sourceFingerprint: sourceFingerprint,
      promptVersion: promptVersion,
      model: model,
    );
    final Directory dir = Directory(directory);
    await dir.create(recursive: true);
    final File target = File(_path(key, ownerId));
    final File temp = File('${target.path}.tmp');
    await temp.writeAsString(
      jsonEncode(<String, Object?>{
        'cacheKey': key,
        'complete': complete,
        'map': map.toJson(),
      }),
      flush: true,
    );
    await temp.rename(target.path);
  }
}

class KnowledgeMapCacheEntry {
  const KnowledgeMapCacheEntry({required this.map, required this.complete});

  final KnowledgeMap map;
  final bool complete;
}

/// Validates a persisted map before treating a partial cache entry as reusable.
bool isCompleteKnowledgeMap(KnowledgeMap map) {
  if (map.totalPages < 1 || map.pages.length != map.totalPages) return false;
  final Set<int> seen = <int>{};
  for (final KnowledgePage page in map.pages) {
    if (page.page < 1 || page.page > map.totalPages) return false;
    if (!seen.add(page.page)) return false;
    if (page.status != KnowledgePageStatus.ok &&
        page.status != KnowledgePageStatus.blank &&
        page.status != KnowledgePageStatus.unreadable &&
        page.status != KnowledgePageStatus.failed) {
      return false;
    }
  }
  return seen.length == map.totalPages;
}
