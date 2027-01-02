import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../../domain/services/content_fingerprint.dart';

/// File-backed partial extraction state for PDF source text. The key is bound
/// to material id + PDF fingerprint + prompt version, so a replaced PDF can
/// never reuse pages extracted from the previous file.
class SourceTextStore {
  SourceTextStore({required this.directory});

  final String directory;

  String _key(int ownerId, String fingerprint, String promptVersion) =>
      '$ownerId|$fingerprint|$promptVersion';

  String _hash(String value) => ContentFingerprint.cacheKeyHash(value);

  String _path(String key, int ownerId) => p.join(
        directory,
        'text_${ownerId}_${_hash(key)}.json',
      );

  Future<SourceTextCacheEntry?> load({
    required int ownerId,
    required String fingerprint,
    required String promptVersion,
  }) async {
    final String key = _key(ownerId, fingerprint, promptVersion);
    final File file = File(_path(key, ownerId));
    if (!await file.exists()) return null;
    try {
      final Object? decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map) return null;
      final Map<String, Object?> json = decoded.cast<String, Object?>();
      if (json['key'] != key) return null;
      final String storedFingerprint = (json['fingerprint'] as String?) ?? '';
      if (storedFingerprint != fingerprint) return null;
      final int totalPages = (json['totalPages'] as int?) ?? 0;
      final Object? rawPages = json['pages'];
      if (totalPages < 0 || rawPages is! List) return null;
      final Map<int, String> pages = <int, String>{};
      for (final Object? raw in rawPages) {
        if (raw is! Map) return null;
        final int page = (raw['page'] as int?) ?? 0;
        final String text = (raw['text'] as String?) ?? '';
        if (page < 1 || text.trim().isEmpty) return null;
        if (totalPages > 0 && page > totalPages) return null;
        if (pages.containsKey(page)) return null;
        pages[page] = text;
      }
      if (totalPages > 0) {
        for (final int page in pages.keys) {
          if (page < 1 || page > totalPages) return null;
        }
      }
      return SourceTextCacheEntry(
        fingerprint: fingerprint,
        totalPages: totalPages,
        pages: pages,
        complete: json['complete'] == true &&
            isCompleteSourceTextPages(totalPages, pages),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> remove({
    required int ownerId,
    required String fingerprint,
    required String promptVersion,
  }) async {
    final String key = _key(ownerId, fingerprint, promptVersion);
    final File file = File(_path(key, ownerId));
    try {
      if (await file.exists()) await file.delete();
    } catch (_) {
      // Cache cleanup is best-effort; the source row remains authoritative.
    }
  }

  Future<void> save({
    required int ownerId,
    required String fingerprint,
    required String promptVersion,
    required int totalPages,
    required Map<int, String> pages,
    required bool complete,
  }) async {
    final String key = _key(ownerId, fingerprint, promptVersion);
    final Directory dir = Directory(directory);
    await dir.create(recursive: true);
    final File target = File(_path(key, ownerId));
    final File temp = File('${target.path}.tmp');
    final List<Map<String, Object?>> encoded = <Map<String, Object?>>[
      for (final MapEntry<int, String> entry in pages.entries)
        <String, Object?>{'page': entry.key, 'text': entry.value},
    ]..sort(
        (Map<String, Object?> a, Map<String, Object?> b) =>
            (a['page'] as int).compareTo(b['page'] as int),
      );
    await temp.writeAsString(
      jsonEncode(<String, Object?>{
        'key': key,
        'fingerprint': fingerprint,
        'promptVersion': promptVersion,
        'totalPages': totalPages,
        'complete': complete,
        'pages': encoded,
      }),
      flush: true,
    );
    await temp.rename(target.path);
  }
}

class SourceTextCacheEntry {
  const SourceTextCacheEntry({
    required this.fingerprint,
    required this.totalPages,
    required this.pages,
    required this.complete,
  });

  final String fingerprint;
  final int totalPages;
  final Map<int, String> pages;
  final bool complete;
}

/// True only when pages contain every page number 1..total exactly once and
/// no extra pages. The store itself uses a map, so uniqueness is enforced on
/// load; this helper also guards callers assembling a completion.
bool isCompleteSourceTextPages(int totalPages, Map<int, String> pages) {
  if (totalPages < 1 || pages.length != totalPages) return false;
  for (int page = 1; page <= totalPages; page++) {
    final String? text = pages[page];
    if (text == null || text.trim().isEmpty || text.contains('\u000c')) {
      return false;
    }
  }
  return true;
}
