import '../entities/ai_generated_question.dart';
import '../entities/question.dart';
import '../entities/question_type.dart';

/// One comparable record for duplicate prevention.
class DedupeRecord {
  const DedupeRecord({
    required this.question,
    required this.answer,
    this.learningObjective = '',
  });

  final String question;
  final String answer;
  final String learningObjective;

  factory DedupeRecord.fromGenerated(AiGeneratedQuestion question) {
    return DedupeRecord(
      question: question.question,
      answer: question.answerText,
      learningObjective: question.learningObjective,
    );
  }

  factory DedupeRecord.fromQuestion(Question question) {
    final String answer = question.answerText.trim().isNotEmpty
        ? question.answerText
        : (question.correctAnswerText ?? '');
    return DedupeRecord(
      question: question.text,
      answer: answer,
      learningObjective: question.learningObjective,
    );
  }
}

/// Deterministic duplicate prevention used independently of the model prompt.
///
/// Duplicate if any of:
///  * normalized question + normalized answer is identical;
///  * normalized question is identical (paraphrase with the same wording);
///  * the answers are identical and the questions share substantial wording;
///  * the learning objectives are equivalent and the questions are related;
///  * the question token similarity is very high even with different answers.
///
/// This deliberately treats differently-worded questions that test the same
/// fact/answer as duplicates, while keeping questions with different objectives
/// that merely share a topic.
class QuestionDeduplicator {
  const QuestionDeduplicator();

  static final RegExp _arabicDiacritics = RegExp(
    r'[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640]',
  );
  static final RegExp _punctuation = RegExp(
    r'[^a-z0-9\u0621-\u064A\s]+',
  );
  static final RegExp _spaces = RegExp(r'\s+');

  /// Normalizes text for comparison: Arabic diacritics/tatweel removed,
  /// alef/ya/ta-marbuta variants unified, lowercased, punctuation stripped and
  /// whitespace collapsed.
  String normalize(String input) {
    String value = input
        .toLowerCase()
        .replaceAll(_arabicDiacritics, '')
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ى', 'ي')
        .replaceAll('ة', 'ه')
        .replaceAll(_punctuation, ' ')
        .replaceAll(_spaces, ' ')
        .trim();
    return value;
  }

  /// Stable database fingerprint for the pair (question, answer).
  String fingerprint({
    required String question,
    required String answer,
  }) {
    final String q = normalize(question);
    final String a = normalize(answer);
    if (q.isEmpty) return '';
    return '${_shortHash(q)}|${_shortHash(a)}';
  }

  Set<String> tokens(String input) {
    return <String>{
      for (final String token in normalize(input).split(' '))
        if (token.length > 2 || RegExp(r'\d').hasMatch(token)) token,
    };
  }

  double similarity(String a, String b) {
    final Set<String> left = tokens(a);
    final Set<String> right = tokens(b);
    if (left.isEmpty || right.isEmpty) return 0;
    final int intersection = left.intersection(right).length;
    final int union = left.union(right).length;
    return union == 0 ? 0 : intersection / union;
  }

  bool isDuplicate(DedupeRecord candidate, DedupeRecord existing) {
    final String cq = normalize(candidate.question);
    final String eq = normalize(existing.question);
    if (cq.isEmpty || eq.isEmpty) return false;
    final String ca = normalize(candidate.answer);
    final String ea = normalize(existing.answer);
    if (cq == eq && ca == ea) return true;
    if (cq == eq) return true;

    final double questionSimilarity = similarity(cq, eq);
    final bool sameAnswer = ca.isNotEmpty && ca == ea;
    if (sameAnswer && questionSimilarity >= 0.45) return true;

    final String co = normalize(candidate.learningObjective);
    final String eo = normalize(existing.learningObjective);
    if (co.isNotEmpty && eo.isNotEmpty) {
      final double objectiveSimilarity = similarity(co, eo);
      if (objectiveSimilarity >= 0.7 && questionSimilarity >= 0.45) {
        return true;
      }
      if (co == eo) return true;
    }
    return questionSimilarity >= 0.84;
  }

  /// Returns the accepted questions with duplicates removed against both the
  /// existing material records and earlier accepted items in this operation.
  List<AiGeneratedQuestion> filter(
    List<AiGeneratedQuestion> candidates, {
    required List<DedupeRecord> existing,
  }) {
    final List<DedupeRecord> seen = List<DedupeRecord>.of(existing);
    final List<AiGeneratedQuestion> accepted = <AiGeneratedQuestion>[];
    for (final AiGeneratedQuestion candidate in candidates) {
      final DedupeRecord record = DedupeRecord.fromGenerated(candidate);
      if (seen.any((DedupeRecord item) => isDuplicate(record, item))) {
        continue;
      }
      seen.add(record);
      accepted.add(candidate);
    }
    return accepted;
  }

  String _shortHash(String value) {
    int hash = 0x811c9dc5;
    for (final int code in value.codeUnits) {
      hash ^= code;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    return hash.toRadixString(16).padLeft(8, '0');
  }

  /// Whether a question type participates in material-wide duplicate
  /// prevention. All generated types do; legacy questions are comparable too.
  bool comparesType(QuestionType type) => true;
}
