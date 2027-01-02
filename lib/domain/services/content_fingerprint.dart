import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;

/// Shared deterministic SHA-256 content fingerprinting for PDF/source
/// caching, question deduplication, material import identities and PDF
/// replacement checks. File hashing reads and hashes chunks without loading the
/// whole file into memory; larger files are hashed in a worker isolate.
class ContentFingerprint {
  const ContentFingerprint._();

  /// Files at or above this size are hashed in a worker isolate so hashing a
  /// saved PDF cannot block the UI isolate. Smaller files are streamed in
  /// chunks on the current isolate.
  static const int fileHashIsolateThresholdBytes = 1024 * 1024;

  /// Default bounded chunk size for in-memory PDF hashing. Each chunk is a
  /// [Uint8List.sublistView] of the caller's bytes (no full copy).
  static const int inMemoryHashChunkBytes = 64 * 1024;

  /// Lowercase hexadecimal SHA-256 digest of [bytes].
  static String sha256Hex(List<int> bytes) =>
      crypto.sha256.convert(bytes).toString();

  /// Consistent PDF source fingerprint: `pdf:<byte length>:<sha256>`.
  static String forPdfBytes(List<int> bytes) =>
      'pdf:${bytes.length}:${sha256Hex(bytes)}';

  /// Async in-memory SHA-256 over [bytes] in bounded views, yielding to the
  /// event loop (`Future.delayed(Duration.zero)`) between chunks so hashing a
  /// large in-memory PDF cannot monopolize the UI isolate. The digest is
  /// identical to [sha256Hex].
  static Future<String> sha256HexChunked(
    Uint8List bytes, {
    int chunkSize = inMemoryHashChunkBytes,
    void Function(int chunkIndex, int chunkLength)? onChunkHashed,
  }) async {
    if (chunkSize < 1) {
      throw ArgumentError.value(chunkSize, 'chunkSize', 'must be positive');
    }
    final _DigestSink sink = _DigestSink();
    final ByteConversionSink input = crypto.sha256.startChunkedConversion(sink);
    int chunkIndex = 0;
    if (bytes.isEmpty) {
      await Future<void>.delayed(Duration.zero);
    }
    for (int start = 0; start < bytes.length; start += chunkSize) {
      final int end =
          start + chunkSize < bytes.length ? start + chunkSize : bytes.length;
      final Uint8List view = Uint8List.sublistView(bytes, start, end);
      input.add(view);
      onChunkHashed?.call(chunkIndex, view.length);
      chunkIndex++;
      await Future<void>.delayed(Duration.zero);
    }
    input.close();
    final crypto.Digest? digest = sink.digest;
    if (digest == null) {
      throw StateError('SHA-256 digest was not produced');
    }
    return digest.toString();
  }

  /// Async version of [forPdfBytes] with identical `pdf:<length>:<digest>`
  /// output, suitable for in-memory PDFs held on the UI isolate.
  static Future<String> forPdfBytesAsync(
    Uint8List bytes, {
    int chunkSize = inMemoryHashChunkBytes,
    void Function(int chunkIndex, int chunkLength)? onChunkHashed,
  }) async {
    final String digest = await sha256HexChunked(
      bytes,
      chunkSize: chunkSize,
      onChunkHashed: onChunkHashed,
    );
    return 'pdf:${bytes.length}:$digest';
  }

  /// Consistent text source fingerprint: `text:<utf8 byte length>:<sha256>`.
  static String forText(String text) {
    final List<int> bytes = utf8.encode(text);
    return 'text:${bytes.length}:${sha256Hex(bytes)}';
  }

  /// Stable cache-file key hash for arbitrary keys.
  static String cacheKeyHash(String value) => sha256Hex(utf8.encode(value));

  /// Lowercase SHA-256 digest of a saved file, streamed in chunks.
  static Future<String> sha256FileHex(String filePath) async {
    final List<Object> parts = await _hashFileParts(filePath);
    return parts[1] as String;
  }

  /// Consistent PDF source fingerprint computed directly from a saved file
  /// using the same `pdf:<byte length>:<sha256>` format as [forPdfBytes].
  static Future<String> forPdfFile(String filePath) async {
    final List<Object> parts = await _hashFileParts(filePath);
    return 'pdf:${parts[0]}:${parts[1]}';
  }

  static Future<List<Object>> _hashFileParts(String filePath) async {
    final FileStat initial = await File(filePath).stat();
    if (initial.type != FileSystemEntityType.file) {
      throw FileSystemException('Not a regular file', filePath);
    }
    final int expectedLength = initial.size;
    final int expectedModifiedMs = initial.modified.millisecondsSinceEpoch;
    final int expectedChangedMs = initial.changed.millisecondsSinceEpoch;
    if (expectedLength >= fileHashIsolateThresholdBytes) {
      return Isolate.run(
        () => _hashFileChunked(
          filePath,
          expectedLength,
          expectedModifiedMs,
          expectedChangedMs,
        ),
      );
    }
    return _hashFileChunked(
      filePath,
      expectedLength,
      expectedModifiedMs,
      expectedChangedMs,
    );
  }

  static Future<List<Object>> _hashFileChunked(
    String filePath,
    int expectedLength,
    int expectedModifiedMs,
    int expectedChangedMs,
  ) async {
    final File file = File(filePath);
    final FileStat before = await file.stat();
    if (!_sameFileStat(
      before,
      expectedLength,
      expectedModifiedMs,
      expectedChangedMs,
    )) {
      throw FileSystemException('File changed while hashing', filePath);
    }
    final _DigestSink sink = _DigestSink();
    final ByteConversionSink input = crypto.sha256.startChunkedConversion(sink);
    int bytesRead = 0;
    await for (final List<int> chunk in file.openRead()) {
      bytesRead += chunk.length;
      input.add(chunk);
    }
    input.close();
    final FileStat after = await file.stat();
    if (!_sameFileStat(
          after,
          expectedLength,
          expectedModifiedMs,
          expectedChangedMs,
        ) ||
        bytesRead != expectedLength) {
      throw FileSystemException('File changed while hashing', filePath);
    }
    final crypto.Digest? digest = sink.digest;
    if (digest == null) {
      throw StateError('SHA-256 digest was not produced');
    }
    return <Object>[bytesRead, digest.toString()];
  }

  static bool _sameFileStat(
    FileStat stat,
    int expectedLength,
    int expectedModifiedMs,
    int expectedChangedMs,
  ) {
    return stat.type == FileSystemEntityType.file &&
        stat.size == expectedLength &&
        stat.modified.millisecondsSinceEpoch == expectedModifiedMs &&
        stat.changed.millisecondsSinceEpoch == expectedChangedMs;
  }
}

class _DigestSink implements Sink<crypto.Digest> {
  crypto.Digest? digest;

  @override
  void add(crypto.Digest data) {
    digest = data;
  }

  @override
  void close() {}
}
