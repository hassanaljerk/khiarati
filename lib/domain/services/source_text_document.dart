/// Formatting and validation for text extracted from a PDF source.
///
/// The extracted text is stored in the existing `sources.text` column together
/// with a small fingerprint header. The header lets the app reject stale text
/// after a PDF is replaced without adding a database column or migration.
/// Every page is represented once, in order, with an explicit `[Page N]`
/// marker. Form-feed characters are never used.
class SourceTextDocument {
  static const String markerPrefix = '<!--khiarati-source-text';
  static const String markerVersion = 'v1';
  static const String unreadable = '[unreadable]';

  final String fingerprint;
  final List<String> pages;
  final String? _sourceText;

  const SourceTextDocument._({
    required this.fingerprint,
    required this.pages,
    String? sourceText,
  }) : _sourceText = sourceText;

  int get totalPages => pages.length;

  bool get isReady {
    if (fingerprint.trim().isEmpty || pages.isEmpty) return false;
    for (int i = 0; i < pages.length; i++) {
      if (pages[i].trim().isEmpty) return false;
      if (pages[i].contains('\u000c')) return false;
    }
    return true;
  }

  /// Encodes the pages into the existing source text column.
  static String encode({
    required String fingerprint,
    required List<String> pages,
  }) {
    final StringBuffer out = StringBuffer()
      ..writeln(
        '$markerPrefix $markerVersion fingerprint="$fingerprint" '
        'pages="${pages.length}" -->',
      );
    for (int i = 0; i < pages.length; i++) {
      out.writeln('[Page ${i + 1}]');
      final String cleaned = _cleanPage(pages[i]);
      out.writeln(cleaned);
    }
    return out.toString().trimRight();
  }

  /// Parses stored text and verifies it belongs to [fingerprint]. Returns null
  /// for plain text sources, stale text, missing/duplicate/out-of-order pages
  /// or malformed headers.
  static SourceTextDocument? decodeReady(
    String stored, {
    required String fingerprint,
  }) {
    if (stored.contains('\u000c')) return null;
    final String normalized = stored.replaceAll('\r\n', '\n');
    if (!normalized.startsWith(markerPrefix)) return null;
    final int headerEnd = normalized.indexOf('-->');
    if (headerEnd < 0) return null;
    final String header =
        normalized.substring(markerPrefix.length, headerEnd).trim();
    final RegExpMatch? versionMatch = RegExp(r'^v1\b').firstMatch(header);
    if (versionMatch == null) return null;
    final RegExpMatch? fingerprintMatch =
        RegExp(r'fingerprint="([^"]+)"').firstMatch(header);
    final RegExpMatch? pagesMatch = RegExp(r'pages="(\d+)"').firstMatch(header);
    if (fingerprintMatch == null || pagesMatch == null) return null;
    final String storedFingerprint = fingerprintMatch.group(1)!;
    if (storedFingerprint != fingerprint) return null;
    final int expectedPages = int.tryParse(pagesMatch.group(1)!) ?? 0;
    if (expectedPages < 1) return null;

    final String body = normalized.substring(headerEnd + 3);
    final List<String> pages = <String>[];
    final List<String> lines = body.split('\n');
    int expectedPage = 1;
    final StringBuffer current = StringBuffer();
    bool inPage = false;
    for (final String line in lines) {
      final RegExpMatch? pageMatch =
          RegExp(r'^\[Page (\d+)\]$').firstMatch(line.trim());
      if (pageMatch != null) {
        final int number = int.tryParse(pageMatch.group(1)!) ?? 0;
        if (inPage) {
          pages.add(_cleanPage(current.toString()));
          current.clear();
        }
        if (number != expectedPage) return null;
        expectedPage++;
        inPage = true;
      } else if (inPage) {
        if (current.isNotEmpty) current.writeln();
        current.write(line);
      } else if (line.trim().isNotEmpty) {
        return null;
      }
    }
    if (inPage) pages.add(_cleanPage(current.toString()));
    if (pages.length != expectedPages) return null;
    if (pages.any((String page) => page.trim().isEmpty)) return null;
    final List<String> immutablePages = List<String>.unmodifiable(pages);
    final String rendered = _renderPages(immutablePages);
    return SourceTextDocument._(
      fingerprint: fingerprint,
      pages: immutablePages,
      sourceText: rendered,
    );
  }

  /// The display/prompt text without the internal fingerprint header.
  String get renderedText {
    final String? existing = _sourceText;
    if (existing != null) return existing;
    return _renderPages(pages);
  }

  static String _renderPages(List<String> pages) {
    final StringBuffer out = StringBuffer();
    for (int i = 0; i < pages.length; i++) {
      if (i > 0) out.writeln();
      out.writeln('[Page ${i + 1}]');
      out.write(_cleanPage(pages[i]));
    }
    return out.toString().trimRight();
  }

  static String _cleanPage(String value) {
    final String cleaned = value
        .replaceAll('\u000c', '\n')
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .trim();
    return cleaned.isEmpty ? unreadable : cleaned;
  }
}
