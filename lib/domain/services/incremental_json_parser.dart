import 'dart:convert';

/// Safely extracts complete JSON objects from a streamed `questions` (or
/// `cards`) array as soon as each object's closing brace arrives.
///
/// A partial object is never decoded or emitted; if the stream ends/branches
/// mid-object only already-complete objects are returned. This makes
/// incremental saving safe for broken or truncated streams.
class IncrementalJsonArrayParser {
  IncrementalJsonArrayParser({this.arrayKey});

  /// Optional explicit top-level array key (`questions` or `cards`). When null,
  /// the first recognized array key is used.
  final String? arrayKey;

  final StringBuffer _buffer = StringBuffer();
  int _cursor = 0;
  bool _arrayFound = false;
  bool _arrayClosed = false;
  String? _error;
  String _usedKey = '';

  String get text => _buffer.toString();
  bool get arrayFound => _arrayFound;
  bool get arrayClosed => _arrayClosed;
  String? get error => _error;
  String get usedKey => _usedKey;

  List<Map<String, Object?>> feed(String chunk) {
    if (chunk.isNotEmpty) _buffer.write(chunk);
    final String text = _buffer.toString();
    if (!_arrayFound) {
      final RegExpMatch? match = RegExp(
        r'"(questions|cards)"\s*:\s*\[',
      ).firstMatch(text);
      if (match == null) return const <Map<String, Object?>>[];
      if (arrayKey != null && match.group(1) != arrayKey) {
        // Keep scanning only for the requested key.
        final RegExpMatch? wanted = RegExp(
          '"${RegExp.escape(arrayKey!)}"\\s*:\\s*\\[',
        ).firstMatch(text);
        if (wanted == null) return const <Map<String, Object?>>[];
        _usedKey = arrayKey!;
        _cursor = wanted.end;
      } else {
        _usedKey = match.group(1)!;
        _cursor = match.end;
      }
      _arrayFound = true;
    }
    final List<Map<String, Object?>> completed = <Map<String, Object?>>[];
    while (!_arrayClosed && _error == null) {
      // Skip whitespace and separators between array elements.
      while (_cursor < text.length) {
        final String ch = text[_cursor];
        if (ch == ' ' || ch == '\n' || ch == '\r' || ch == '\t' || ch == ',') {
          _cursor++;
        } else {
          break;
        }
      }
      if (_cursor >= text.length) break;
      final String ch = text[_cursor];
      if (ch == ']') {
        _arrayClosed = true;
        _cursor++;
        break;
      }
      if (ch != '{') {
        _error = 'Unexpected character in JSON array: $ch';
        break;
      }
      final int? end = _findObjectEnd(text, _cursor);
      if (end == null) break;
      final String objectText = text.substring(_cursor, end + 1);
      try {
        final Object? decoded = jsonDecode(objectText);
        if (decoded is Map) {
          completed.add(decoded.cast<String, Object?>());
        } else {
          _error = 'Array element was not a JSON object.';
        }
      } on FormatException catch (error) {
        _error = 'Malformed streamed JSON object: ${error.message}';
      }
      _cursor = end + 1;
    }
    return completed;
  }

  /// Returns the index of the closing `}` for the object starting at [start],
  /// or null when the object is not complete yet. Handles strings/escapes and
  /// nested objects/arrays safely.
  int? _findObjectEnd(String text, int start) {
    int depth = 0;
    bool inString = false;
    bool escaped = false;
    for (int i = start; i < text.length; i++) {
      final String ch = text[i];
      if (inString) {
        if (escaped) {
          escaped = false;
        } else if (ch == '\\') {
          escaped = true;
        } else if (ch == '"') {
          inString = false;
        }
        continue;
      }
      if (ch == '"') {
        inString = true;
      } else if (ch == '{' || ch == '[') {
        depth++;
      } else if (ch == '}' || ch == ']') {
        depth--;
        if (depth == 0) {
          return ch == '}' ? i : null;
        }
        if (depth < 0) return null;
      }
    }
    return null;
  }
}
