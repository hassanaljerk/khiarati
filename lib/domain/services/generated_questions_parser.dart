import 'import_models.dart';
import 'import_parser.dart';

/// Extracts the first complete JSON object from raw model text. Models may
/// still wrap JSON in Markdown fences or add short prose despite instructions;
/// this never invents content, it only isolates the JSON object before strict
/// KQ2 validation by [ImportParser].
String extractJsonObject(String raw) {
  final String text = raw.replaceFirst('\uFEFF', '').trim();
  final int start = text.indexOf('{');
  if (start == -1) return text;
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
    } else if (ch == '{') {
      depth++;
    } else if (ch == '}') {
      depth--;
      if (depth == 0) {
        return text.substring(start, i + 1);
      }
    }
  }
  return text.substring(start);
}

/// Parses a Gemini question-generation response into an [ImportPreview] using
/// the same strict KQ2 parser as manual import.
class GeneratedQuestionsParser {
  const GeneratedQuestionsParser({this.parser = const ImportParser()});

  final ImportParser parser;

  ImportPreview parse(String raw) {
    final String extracted = extractJsonObject(raw);
    return parser.parse(extracted);
  }
}
