import '../entities/question.dart';

/// Prompts for Gemini educational helpers that are not question generation.
/// The model is asked to ground explanations in the question and its options
/// and to avoid inventing unsupported facts.
class AiEducationalPrompts {
  const AiEducationalPrompts._();

  static String explainQuestion({
    required Question question,
    int? selectedIndex,
    String? existingExplanation,
  }) {
    final StringBuffer buffer = StringBuffer();
    buffer.writeln(
      'Explain the following educational question as a helpful tutor.',
    );
    buffer.writeln(
      'Answer in the same language as the question. Be accurate, concise and '
      'educational. Do not invent facts beyond the question and standard '
      'well-established knowledge; if something is uncertain, say so.',
    );
    buffer.writeln();
    buffer.writeln('Question: ${question.text}');
    for (int i = 0; i < question.options.length; i++) {
      final bool correct = i == question.correctAnswerIndex;
      buffer.writeln(
        '${correct ? "*" : "-"} ${String.fromCharCode(0x41 + i)}. '
        '${question.options[i].text}${correct ? " (correct answer)" : ""}',
      );
    }
    if (selectedIndex != null &&
        selectedIndex >= 0 &&
        selectedIndex < question.options.length &&
        selectedIndex != question.correctAnswerIndex) {
      buffer.writeln();
      buffer.writeln(
        'The student chose: ${question.options[selectedIndex].text}. '
        'Briefly explain why that choice is wrong and why the correct answer '
        'is right.',
      );
    } else {
      buffer.writeln();
      buffer.writeln(
        'Explain why the correct answer is right and why the other choices '
        'are less suitable.',
      );
    }
    final String existing =
        (existingExplanation ?? question.explanation).trim();
    if (existing.isNotEmpty) {
      buffer.writeln();
      buffer.writeln('Existing explanation to build on: $existing');
    }
    buffer.writeln();
    buffer.writeln('Return only the explanation as plain text (no Markdown).');
    return buffer.toString();
  }
}
