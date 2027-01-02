import 'dart:io';
import 'dart:typed_data';

/// Chunked byte-for-byte comparison between a saved file and bytes already
/// held in memory (for example the PDF selected by the user). Plain equality
/// never hashes either side.
class FileContentComparator {
  const FileContentComparator._();

  static const int defaultChunkBytes = 64 * 1024;

  /// Returns true only when [savedFilePath] is a regular file with the same
  /// length and identical bytes as [bytes]. Length is checked first; content is
  /// then read in bounded chunks and comparison stops at the first difference.
  /// The saved file is never loaded fully into memory and no temporary file is
  /// created.
  static Future<bool> equalsFileBytes(
    String savedFilePath,
    Uint8List bytes, {
    int chunkSize = defaultChunkBytes,
    void Function(int chunkIndex, int bytesRead)? onChunkRead,
  }) async {
    if (chunkSize < 1) {
      throw ArgumentError.value(chunkSize, 'chunkSize', 'must be positive');
    }
    final File file = File(savedFilePath);
    FileStat before;
    try {
      before = await file.stat();
    } on FileSystemException {
      return false;
    }
    if (before.type != FileSystemEntityType.file ||
        before.size != bytes.length) {
      return false;
    }
    if (bytes.isEmpty) {
      return await _unchanged(file, before);
    }
    final RandomAccessFile handle;
    try {
      handle = await file.open(mode: FileMode.read);
    } on FileSystemException {
      return false;
    }
    try {
      int offset = 0;
      int chunkIndex = 0;
      while (offset < bytes.length) {
        final int remaining = bytes.length - offset;
        final int wanted = remaining < chunkSize ? remaining : chunkSize;
        final List<int> chunk;
        try {
          chunk = await handle.read(wanted);
        } on FileSystemException {
          return false;
        }
        if (chunk.length != wanted) return false;
        onChunkRead?.call(chunkIndex, wanted);
        for (int i = 0; i < wanted; i++) {
          if (chunk[i] != bytes[offset + i]) return false;
        }
        offset += wanted;
        chunkIndex++;
      }
      return await _unchanged(file, before);
    } finally {
      await handle.close();
    }
  }

  static Future<bool> _unchanged(File file, FileStat before) async {
    FileStat after;
    try {
      after = await file.stat();
    } on FileSystemException {
      return false;
    }
    return after.type == FileSystemEntityType.file &&
        after.size == before.size &&
        after.modified == before.modified &&
        after.changed == before.changed;
  }
}
