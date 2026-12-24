import 'dart:math';

import '../entities/question.dart';

/// A question whose answer options have been permuted for one study session.
class ShuffledQuestion {
  const ShuffledQuestion({
    required this.question,
    required this.canonicalIndexes,
  });

  /// The question as it should be displayed. Its [Question.correctAnswerIndex]
  /// is remapped to the shuffled order, and its options are in display order.
  final Question question;

  /// `canonicalIndexes[displayIndex]` is the option's index in the bank's
  /// canonical order. The learning history stores this canonical index, so a
  /// later session with a different shuffle still points at the same answer.
  final List<int> canonicalIndexes;
}

/// Shuffles a question's options for display.
///
/// The database keeps one canonical option order. This service prepares a
/// per-session view: it never mutates the stored question and never touches
/// learning history. It is pure apart from the supplied [Random], so the same
/// seed always yields the same order in tests.
class OptionShuffler {
  const OptionShuffler();

  ShuffledQuestion shuffle(Question question, {Random? random}) {
    final int count = question.options.length;
    final List<int> order = List<int>.generate(count, (int index) => index);
    if (count > 1) {
      order.shuffle(random ?? Random());
    }

    final int correct = order.indexOf(question.correctAnswerIndex);
    return ShuffledQuestion(
      question: question.copyWith(
        options: <QuestionOption>[
          for (final int canonicalIndex in order)
            question.options[canonicalIndex],
        ],
        correctAnswerIndex: correct < 0 ? question.correctAnswerIndex : correct,
      ),
      canonicalIndexes: order,
    );
  }

  /// Shuffles every question with one [random] source, so each question gets an
  /// independent order while a seeded source stays deterministic.
  List<ShuffledQuestion> shuffleAll(List<Question> questions,
      {Random? random}) {
    final Random source = random ?? Random();
    return <ShuffledQuestion>[
      for (final Question question in questions)
        shuffle(question, random: source),
    ];
  }
}
