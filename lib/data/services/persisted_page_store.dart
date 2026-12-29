import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../../domain/services/page_processing.dart';

/// Persisted extraction content keyed by owner + stable source fingerprint +
/// extraction version. It intentionally stores no operation progress.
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
        'storeVersion': 2,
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
    return SourcePage(
      pageNumber: (json['pageNumber'] as int?) ?? 1,
      text: (json['text'] as String?) ?? '',
      sourceId: (json['sourceId'] as String?) ?? '',
      sourceTitle: (json['sourceTitle'] as String?) ?? '',
      extractionError: (json['extractionError'] as String?) ?? '',
    );
  }
}

/// Per-operation progress for one page. Content always comes from the source
/// content cache; progress is keyed by operation ID so a new operation never
/// inherits a previous operation's completed pages.
class PageProgressEntry {
  const PageProgressEntry({
    required this.pageNumber,
    required this.status,
    this.skipReason = '',
    this.error = '',
  });

  final int pageNumber;
  final SourcePageStatus status;
  final String skipReason;
  final String error;

  Map<String, Object?> toJson() => <String, Object?>{
        'pageNumber': pageNumber,
        'status': status.name,
        'skipReason': skipReason,
        'error': error,
      };

  static PageProgressEntry fromJson(Map<String, Object?> json) {
    SourcePageStatus status = SourcePageStatus.pending;
    for (final SourcePageStatus candidate in SourcePageStatus.values) {
      if (candidate.name == json['status']) {
        status = candidate;
        break;
      }
    }
    return PageProgressEntry(
      pageNumber: (json['pageNumber'] as int?) ?? 1,
      status: status,
      skipReason: (json['skipReason'] as String?) ?? '',
      error: (json['error'] as String?) ?? '',
    );
  }
}

/// File-backed persistent page storage. Content cache and operation progress
/// are separate files: content is keyed by owner + source fingerprint +
/// extraction version; progress is keyed by owner + operation ID. No database
/// migration is needed and existing data/history are untouched.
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

  String _safe(String value) =>
      value.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');

  String _contentPath(String fingerprint, int? ownerId) => p.join(
        directory,
        'pages_${ownerId ?? 0}_${_safe(fingerprint)}.json',
      );

  String _progressPath(String operationId, int? ownerId) => p.join(
        directory,
        'progress_${ownerId ?? 0}_${_safe(operationId)}.json',
      );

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

  /// Loads persisted content only when fingerprint and extraction version
  /// match. Returned pages always start in [SourcePageStatus.pending].
  Future<PersistedPageDocument?> loadContent({
    required String fingerprint,
    int? ownerId,
  }) async {
    final File file = File(_contentPath(fingerprint, ownerId));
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
      return PersistedPageDocument(
        sourceFingerprint: document.sourceFingerprint,
        ownerId: document.ownerId,
        sourceKind: document.sourceKind,
        sourceTitle: document.sourceTitle,
        extractionVersion: document.extractionVersion,
        pageCount: document.pageCount,
        updatedAt: document.updatedAt,
        pages: <SourcePage>[
          for (final SourcePage page in document.pages)
            page.copyWith(
              status: SourcePageStatus.pending,
              skipReason: '',
              error: '',
            ),
        ],
      );
    } catch (_) {
      return null;
    }
  }

  /// Compatibility alias for content-cache loading.
  Future<PersistedPageDocument?> load({
    required String fingerprint,
    int? ownerId,
  }) =>
      loadContent(fingerprint: fingerprint, ownerId: ownerId);

  /// Atomically persists extracted content only. Page progress is ignored here.
  Future<void> saveContent({
    required PageExtractionResult extraction,
    required List<SourcePage> pages,
    required String sourceKind,
    required String sourceTitle,
    int? ownerId,
  }) async {
    final Directory dir = Directory(directory);
    await dir.create(recursive: true);
    final List<SourcePage> contentPages = <SourcePage>[
      for (final SourcePage page in pages)
        page.copyWith(
          status: SourcePageStatus.pending,
          skipReason: '',
          error: '',
        ),
    ];
    final PersistedPageDocument document = PersistedPageDocument(
      sourceFingerprint: extraction.sourceFingerprint,
      ownerId: ownerId,
      sourceKind: sourceKind,
      sourceTitle: sourceTitle,
      extractionVersion: extractionVersion,
      pageCount: contentPages.length,
      updatedAt: DateTime.now(),
      pages: List<SourcePage>.unmodifiable(contentPages),
    );
    final File target = File(
      _contentPath(extraction.sourceFingerprint, ownerId),
    );
    final File temp = File('${target.path}.tmp');
    await temp.writeAsString(jsonEncode(document.toJson()), flush: true);
    await temp.rename(target.path);
  }

  /// Compatibility alias for content-cache saving.
  Future<void> save({
    required PageExtractionResult extraction,
    required List<SourcePage> pages,
    required String sourceKind,
    required String sourceTitle,
    int? ownerId,
  }) =>
      saveContent(
        extraction: extraction,
        pages: pages,
        sourceKind: sourceKind,
        sourceTitle: sourceTitle,
        ownerId: ownerId,
      );

  /// Loads page progress for one operation ID only.
  Future<Map<int, PageProgressEntry>> loadProgress({
    required String operationId,
    int? ownerId,
  }) async {
    final File file = File(_progressPath(operationId, ownerId));
    if (!await file.exists()) return <int, PageProgressEntry>{};
    try {
      final Object? decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map) return <int, PageProgressEntry>{};
      final Map<String, Object?> json = decoded.cast<String, Object?>();
      if (json['operationId'] != operationId) return <int, PageProgressEntry>{};
      if (json['ownerId'] != ownerId) return <int, PageProgressEntry>{};
      final Map<int, PageProgressEntry> result = <int, PageProgressEntry>{};
      for (final Object? item
          in (json['pages'] as List<Object?>? ?? const <Object?>[])) {
        if (item is! Map) continue;
        final PageProgressEntry entry =
            PageProgressEntry.fromJson(item.cast<String, Object?>());
        result[entry.pageNumber] = entry;
      }
      return result;
    } catch (_) {
      return <int, PageProgressEntry>{};
    }
  }

  /// Atomically persists per-page progress for one operation ID.
  Future<void> saveProgress({
    required String operationId,
    required List<SourcePage> pages,
    int? ownerId,
  }) async {
    final Directory dir = Directory(directory);
    await dir.create(recursive: true);
    final Map<String, Object?> json = <String, Object?>{
      'storeVersion': 1,
      'operationId': operationId,
      'ownerId': ownerId,
      'updatedAt': DateTime.now().toIso8601String(),
      'pages': <Map<String, Object?>>[
        for (final SourcePage page in pages)
          PageProgressEntry(
            pageNumber: page.pageNumber,
            status: page.status,
            skipReason: page.skipReason,
            error: page.error,
          ).toJson(),
      ],
    };
    final File target = File(_progressPath(operationId, ownerId));
    final File temp = File('${target.path}.tmp');
    await temp.writeAsString(jsonEncode(json), flush: true);
    await temp.rename(target.path);
  }

  /// Applies operation progress to cached content pages.
  List<SourcePage> applyProgress(
    List<SourcePage> contentPages,
    Map<int, PageProgressEntry> progress,
  ) {
    return <SourcePage>[
      for (final SourcePage page in contentPages)
        if (progress[page.pageNumber] case final PageProgressEntry entry)
          page.copyWith(
            status: entry.status,
            skipReason: entry.skipReason,
            error: entry.error,
          )
        else
          page.copyWith(
            status: SourcePageStatus.pending,
            skipReason: '',
            error: '',
          ),
    ];
  }
}
