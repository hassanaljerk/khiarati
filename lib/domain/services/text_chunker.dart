import '../../core/constants/app_constants.dart';

/// Splits long pasted study text into overlapping chunks without silently
/// dropping content. Chunks prefer paragraph/sentence boundaries; a small
/// overlap preserves context across adjacent chunks.
class TextChunker {
  const TextChunker({
    this.chunkChars = AppConstants.aiTextChunkChars,
    this.overlapChars = AppConstants.aiTextChunkOverlap,
  });

  final int chunkChars;
  final int overlapChars;

  List<String> split(String text) {
    final String source = text.trim();
    if (source.isEmpty) return const <String>[];
    if (source.length <= chunkChars) return <String>[source];

    final int size = chunkChars < 500 ? 500 : chunkChars;
    final int overlap = overlapChars.clamp(0, size ~/ 2);
    final List<String> chunks = <String>[];
    int start = 0;
    while (start < source.length) {
      int end = (start + size).clamp(0, source.length);
      if (end < source.length) {
        final int boundary = _bestBoundary(source, start, end);
        if (boundary > start + size ~/ 2) end = boundary;
      }
      chunks.add(source.substring(start, end).trim());
      if (end >= source.length) break;
      final int next = (end - overlap).clamp(0, source.length);
      start = next <= start ? end : next;
    }
    return chunks.where((String c) => c.isNotEmpty).toList(growable: false);
  }

  int _bestBoundary(String source, int start, int end) {
    final int floor = start + (end - start) ~/ 2;
    for (int i = end; i > floor; i--) {
      final String ch = source[i - 1];
      if (ch == '\n' || ch == '.' || ch == '!' || ch == '?' || ch == '؟') {
        return i;
      }
    }
    return end;
  }
}
