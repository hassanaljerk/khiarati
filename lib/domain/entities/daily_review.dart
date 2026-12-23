import 'question.dart';

/// Questions due for today's cross-subject Smart Review, already ordered by
/// priority (mistakes first, then new, then learning) using SmartReview rules.
class DailyReview {
  const DailyReview({
    required this.questions,
    required this.wrongCount,
  });

  const DailyReview.empty()
      : questions = const <Question>[],
        wrongCount = 0;

  final List<Question> questions;

  /// Due questions that the student has answered incorrectly before.
  final int wrongCount;

  int get dueCount => questions.length;

  bool get isEmpty => questions.isEmpty;
}
