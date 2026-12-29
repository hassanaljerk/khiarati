import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../../domain/services/page_processing.dart';

/// Persisted extraction and page-state document keyed by owner + stable source
/// fingerprint + extraction version.
class PersistedPageDocument {
  const PersistedPageDocument({
    required this.sourceFingerprint,
    required this.ownerId,
    required this.sourceKind,
    required this.sourceTitle,
    required this.extractionVersion,
    required this.pageCount,
    required this.updatedAt,
    required this.pages,
  });

  final String sourceFingerprint;
  final int? ownerId;
  final String sourceKind;
  final String sourceTitle;
  final String extractionVersion;
  final int pageCount;
  final DateTime updatedAt;
  final List<SourcePage> pages;

  Map<String, Object?> toJson() => <String, Object?>{
        'storeVersion': 1,
        'sourceFingerprint': sourceFingerprint,
        'ownerId': ownerId,
        'sourceKind': sourceKind,
        'sourceTitle': sourceTitle,
        'extractionVersion': extractionVersion,
        'pageCount': pageCount,
        'updatedAt': updatedAt.toIso8601String(),
        'pages': <Map<String, Object?>>[
          for (final SourcePage page in pages)
            <String, Object?>{
              'pageNumber': page.pageNumber,
              'text': page.text,
              'sourceId': page.sourceId,
              'sourceTitle': page.sourceTitle,
              'status': page.status.name,
              'skipReason': page.skipReason,
              'error': page.error,
              'extractionError': page.extractionError,
            },
        ],
      };

  static PersistedPageDocument fromJson(Map<String, Object?> json) {
    final List<SourcePage> pages = <SourcePage>[
      for (final Object? item
          in (json['pages'] as List<Object?>? ?? const <Object?>[]))
        if (item is Map) _pageFromJson(item.cast<String, Object?>()),
    ];
    return PersistedPageDocument(
      sourceFingerprint: (json['sourceFingerprint'] as String?) ?? '',
      ownerId: json['ownerId'] as int?,
      sourceKind: (json['sourceKind'] as String?) ?? 'text',
      sourceTitle: (json['sourceTitle'] as String?) ?? '',
      extractionVersion: (json['extractionVersion'] as String?) ?? '',
      pageCount: (json['pageCount'] as int?) ?? pages.length,
      updatedAt: DateTime.tryParse((json['updatedAt'] as String?) ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      pages: pages,
    );
  }

  static SourcePage _pageFromJson(Map<String, Object?> json) {
    SourcePageStatus status = SourcePageStatus.pending;
    for (final SourcePageStatus candidate in SourcePageStatus.values) {
      if (candidate.name == json['status']) {
        status = candidate;
        break;
      }
    }
    return SourcePage(
      pageNumber: (json['pageNumber'] as int?) ?? 1,
      text: (json['text'] as String?) ?? '',
      sourceId: (json['sourceId'] as String?) ?? '',
      sourceTitle: (json['sourceTitle'] as String?) ?? '',
      status: status,
      skipReason: (json['skipReason'] as String?) ?? '',
      error: (json['error'] as String?) ?? '',
      extractionError: (json['extractionError'] as String?) ?? '',
    );
  }
}

/// File-backed persistent page storage. It avoids a schema migration while
/// keeping page extraction reusable across app restarts, idempotent by source
/// fingerprint + extraction version, and isolated by owner (material).
class PersistedPageStore {
  PersistedPageStore({
    required this.directory,
    this.extractionVersion = SourcePageExtractor.extractionVersion,
  });

  final String directory;
  final String extractionVersion;

  final Set<String> _activeJobs = <String>{};

  String _key(String fingerprint, int? ownerId) =>
      '${ownerId ?? 0}|$fingerprint|$extractionVersion';

  String _pathFor(String fingerprint, int? ownerId) {
    final String safe = fingerprint.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    return p.join(directory, 'pages_${ownerId ?? 0}_$safe.json');
  }

  /// Acquires an in-process duplicate-job guard for one source.
  bool beginJob(String fingerprint, {int? ownerId}) {
    final String key = _key(fingerprint, ownerId);
    if (_activeJobs.contains(key)) return false;
    _activeJobs.add(key);
    return true;
  }

  void endJob(String fingerprint, {int? ownerId}) {
    _activeJobs.remove(_key(fingerprint, ownerId));
  }

  /// Loads persisted pages only when fingerprint and extraction version match.
  Future<PersistedPageDocument?> load({
    required String fingerprint,
    int? ownerId,
  }) async {
    final File file = File(_pathFor(fingerprint, ownerId));
    if (!await file.exists()) return null;
    try {
      final Object? decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map) return null;
      final PersistedPageDocument document =
          PersistedPageDocument.fromJson(decoded.cast<String, Object?>());
      if (document.sourceFingerprint != fingerprint) return null;
      if (document.extractionVersion != extractionVersion) return null;
      if (document.ownerId != ownerId) return null;
      if (document.pages.isEmpty) return null;
      return document;
    } catch (_) {
      return null;
    }
  }

  /// Atomically persists extraction metadata and current page states.
  Future<void> save({
    required PageExtractionResult extraction,
    required List<SourcePage> pages,
    required String sourceKind,
    required String sourceTitle,
    int? ownerId,
  }) async {
    final Directory dir = Directory(directory);
    await dir.create(recursive: true);
    final PersistedPageDocument document = PersistedPageDocument(
      sourceFingerprint: extraction.sourceFingerprint,
      ownerId: ownerId,
      sourceKind: sourceKind,
      sourceTitle: sourceTitle,
      extractionVersion: extractionVersion,
      pageCount: pages.length,
      updatedAt: DateTime.now(),
      pages: List<SourcePage>.unmodifiable(pages),
    );
    final File target = File(
      _pathFor(extraction.sourceFingerprint, ownerId),
    );
    final File temp = File('${target.path}.tmp');
    await temp.writeAsString(jsonEncode(document.toJson()), flush: true);
    await temp.rename(target.path);
  }
}
