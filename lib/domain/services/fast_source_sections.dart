/// Splits source text into non-overlapping, natural-boundary sections for the
/// Fast generation pipeline. Sections never cut a sentence in half unless a
/// single sentence is larger than [maxSectionChars].
class FastSourceSectionSplitter {
  const FastSourceSectionSplitter({
    this.maxSectionChars = 6000,
    this.targetSections = 3,
  });

  final int maxSectionChars;
  final int targetSections;

  List<String> split(String source) {
    final String text = source.replaceAll('\r\n', '\n').trim();
    if (text.isEmpty) return const <String>[];

    List<String> units = _pageUnits(text);
    if (units.length < 2) {
      units = _paragraphUnits(text);
    }
    if (units.length < 2) {
      units = _sentenceUnits(text);
    }
    if (units.isEmpty) units = <String>[text];

    final List<String> expanded = <String>[];
    for (final String unit in units) {
      final String trimmed = unit.trim();
      if (trimmed.isEmpty) continue;
      if (trimmed.length > maxSectionChars) {
        final List<String> parts = _splitLongUnit(trimmed);
        if (parts.length > 1) {
          expanded.addAll(parts);
          continue;
        }
      }
      expanded.add(trimmed);
    }
    if (expanded.isEmpty) return <String>[text];

    final int totalLength = expanded.fold<int>(
      0,
      (int sum, String unit) => sum + unit.length,
    );
    final int divisor = targetSections < 1 ? 1 : targetSections;
    int target = (totalLength / divisor).ceil();
    if (target < 1) target = 1;
    if (target > maxSectionChars) target = maxSectionChars;

    final List<String> sections = <String>[];
    final StringBuffer current = StringBuffer();
    int currentLength = 0;
    void flush() {
      final String value = current.toString().trim();
      if (value.isNotEmpty) sections.add(value);
      current.clear();
      currentLength = 0;
    }

    for (final String unit in expanded) {
      final int separator = currentLength == 0 ? 0 : 2;
      if (currentLength > 0 &&
          currentLength + separator + unit.length > target) {
        flush();
      }
      if (currentLength > 0) {
        current.write('\n\n');
        currentLength += 2;
      }
      current.write(unit);
      currentLength += unit.length;
    }
    flush();
    if (sections.isEmpty) return <String>[text];
    return List<String>.unmodifiable(sections);
  }

  List<String> _pageUnits(String text) {
    final RegExp pattern = RegExp(r'^\[Page \d+\]\s*$', multiLine: true);
    final List<RegExpMatch> matches = pattern.allMatches(text).toList();
    if (matches.length < 2) return const <String>[];
    final List<String> units = <String>[];
    for (int i = 0; i < matches.length; i++) {
      final int start = matches[i].start;
      final int end =
          i + 1 < matches.length ? matches[i + 1].start : text.length;
      final String unit = text.substring(start, end).trim();
      if (unit.isNotEmpty) units.add(unit);
    }
    return units;
  }

  List<String> _paragraphUnits(String text) {
    return text
        .split(RegExp(r'\n\s*\n+'))
        .map((String part) => part.trim())
        .where((String part) => part.isNotEmpty)
        .toList(growable: false);
  }

  List<String> _sentenceUnits(String text) {
    final List<String> sentences = <String>[];
    final StringBuffer current = StringBuffer();
    for (int i = 0; i < text.length; i++) {
      final String ch = text[i];
      current.write(ch);
      final bool terminator = ch == '.' || ch == '!' || ch == '?' || ch == '؟';
      final bool nextBoundary = i + 1 >= text.length ||
          text[i + 1] == ' ' ||
          text[i + 1] == '\n' ||
          text[i + 1] == '\t';
      if (terminator && nextBoundary) {
        final String value = current.toString().trim();
        if (value.isNotEmpty) sentences.add(value);
        current.clear();
      }
    }
    final String rest = current.toString().trim();
    if (rest.isNotEmpty) sentences.add(rest);
    return sentences;
  }

  List<String> _splitLongUnit(String unit) {
    List<String> parts = _paragraphUnits(unit);
    if (parts.length < 2) parts = _sentenceUnits(unit);
    if (parts.length < 2) return <String>[unit];
    final List<String> chunks = <String>[];
    final StringBuffer current = StringBuffer();
    int currentLength = 0;
    void flush() {
      final String value = current.toString().trim();
      if (value.isNotEmpty) chunks.add(value);
      current.clear();
      currentLength = 0;
    }

    for (final String part in parts) {
      final String trimmed = part.trim();
      if (trimmed.isEmpty) continue;
      if (currentLength > 0 &&
          currentLength + 2 + trimmed.length > maxSectionChars) {
        flush();
      }
      if (currentLength > 0) {
        current.write('\n\n');
        currentLength += 2;
      }
      current.write(trimmed);
      currentLength += trimmed.length;
    }
    flush();
    return chunks.isEmpty ? <String>[unit] : chunks;
  }
}
