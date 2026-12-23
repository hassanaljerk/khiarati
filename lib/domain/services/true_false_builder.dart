import 'dart:math';

import '../entities/question.dart';

/// One true/false judgement derived from a multiple-choice question: the
/// question is shown together with a proposed answer, and the student decides
/// whether that proposed answer is correct.
class TrueFalseItem {
  const TrueFalseItem({
    required this.question,
    required this.proposedOptionIndex,
    required this.isTrue,
  });

  final Question question;

  /// Canonical index of the option shown as the proposed answer.
  final int proposedOptionIndex;

  /// True when the proposed answer is the question's correct option.
  final bool isTrue;

  String? get proposedOptionText {
    if (proposedOptionIndex < 0 ||
        proposedOptionIndex >= question.options.length) {
      return null;
    }
    return question.options[proposedOptionIndex].text;
  }
}

/// Builds true/false items from existing multiple-choice questions without
/// modifying the bank or its history. Pure apart from the supplied [Random].
class TrueFalseBuilder {
  const TrueFalseBuilder();

  TrueFalseItem? buildItem(Question question, {Random? random}) {
    final Random source = random ?? Random();
    final int count = question.options.length;
    if (count == 0 ||
        question.correctAnswerIndex < 0 ||
        question.correctAnswerIndex >= count) {
      return null;
    }
    // Prefer a mix of true and false statements. A question with a single
    // option can only be presented truthfully.
    final bool makeTrue = count == 1 || source.nextBool();
    if (makeTrue) {
      return TrueFalseItem(
        question: question,
        proposedOptionIndex: question.correctAnswerIndex,
        isTrue: true,
      );
    }
    final List<int> wrong = <int>[
      for (int i = 0; i < count; i++)
        if (i != question.correctAnswerIndex) i,
    ];
    final int picked = wrong[source.nextInt(wrong.length)];
    return TrueFalseItem(
      question: question,
      proposedOptionIndex: picked,
      isTrue: false,
    );
  }

  List<TrueFalseItem> buildAll(List<Question> questions, {Random? random}) {
    final Random source = random ?? Random();
    final List<TrueFalseItem> items = <TrueFalseItem>[];
    for (final Question question in questions) {
      final TrueFalseItem? item = buildItem(question, random: source);
      if (item != null) items.add(item);
    }
    return items;
  }
}
