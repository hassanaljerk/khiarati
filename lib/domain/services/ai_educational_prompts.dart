import '../entities/flashcard.dart';
import '../entities/question.dart';
import '../entities/question_type.dart';
import '../entities/term.dart';

/// Prompts for Gemini educational helpers that are not question generation.
/// The model is asked to ground explanations in the stored question, answer,
/// options/term and explanation and to avoid inventing unsupported facts.
class AiEducationalPrompts {
  const AiEducationalPrompts._();

  static String _questionTypeLabel(QuestionType type) {
    switch (type) {
      case QuestionType.mcq:
        return 'Multiple Choice';
      case QuestionType.trueFalse:
        return 'True or False';
      case QuestionType.fillBlank:
        return 'Fill in the Blank';
      case QuestionType.questionAnswer:
        return 'Question and Answer';
      case QuestionType.translationWriting:
        return 'English Terminology Extraction';
      case QuestionType.definitions:
        return 'Definitions and Terminology';
      case QuestionType.understandingAnalysis:
        return 'Understanding and Analysis';
    }
  }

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
    buffer.writeln('Question type: ${_questionTypeLabel(question.type)}');
    buffer.writeln('Question: ${question.text}');

    if (question.options.isNotEmpty) {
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
    } else {
      final String modelAnswer = question.answerText.trim().isNotEmpty
          ? question.answerText.trim()
          : (question.correctAnswerText ?? '').trim();
      if (modelAnswer.isNotEmpty) {
        buffer.writeln('Model answer: $modelAnswer');
      }
      if (question.acceptedAnswers.isNotEmpty) {
        buffer.writeln(
          'Also accepted: ${question.acceptedAnswers.join(" · ")}',
        );
      }
      buffer.writeln();
      buffer.writeln(
        'Explain why the model answer is correct, how it follows from the '
        'question, and clarify any important terminology or steps.',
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

  static String explainFlashcard(Flashcard flashcard) {
    final StringBuffer buffer = StringBuffer();
    buffer.writeln('Explain this study flashcard as a helpful tutor.');
    buffer.writeln(
      'Answer in the same language as the card. Be accurate, concise and '
      'educational. Do not invent unsupported facts; if something is uncertain, '
      'say so.',
    );
    buffer.writeln();
    buffer.writeln('Front: ${flashcard.front}');
    buffer.writeln('Back: ${flashcard.back}');
    if (flashcard.explanation.trim().isNotEmpty) {
      buffer.writeln(
        'Existing explanation to build on: ${flashcard.explanation.trim()}',
      );
    }
    buffer.writeln();
    buffer.writeln(
      'Explain why the back is the correct response and connect it to the '
      'front clearly.',
    );
    buffer.writeln('Return only the explanation as plain text (no Markdown).');
    return buffer.toString();
  }

  static String explainTerm(Term term) {
    final StringBuffer buffer = StringBuffer();
    buffer
        .writeln('Explain this terminology entry as a helpful language tutor.');
    buffer.writeln(
      'Be accurate and concise. Answer in Arabic if the Arabic term or note is '
      'present; otherwise use English. Do not invent unsupported facts.',
    );
    buffer.writeln();
    buffer.writeln('Arabic term: ${term.termAr}');
    buffer.writeln('English term: ${term.termEn}');
    if (term.note.trim().isNotEmpty) {
      buffer.writeln('Existing note to build on: ${term.note.trim()}');
    }
    buffer.writeln();
    buffer.writeln(
      'Explain the meaning, usage and relationship between the two terms, and '
      'clarify the existing note when present.',
    );
    buffer.writeln('Return only the explanation as plain text (no Markdown).');
    return buffer.toString();
  }
}
