import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/domain/entities/question.dart';
import 'package:khiarati/domain/services/true_false_builder.dart';

Question _question({int optionCount = 4}) {
  return Question(
    id: 1,
    bankId: 1,
    externalId: 'q1',
    text: 'What is the charge of a proton?',
    options: <QuestionOption>[
      for (int i = 0; i < optionCount; i++)
        QuestionOption(position: i, text: 'Option $i'),
    ],
    correctAnswerIndex: optionCount > 1 ? 1 : 0,
  );
}

void main() {
  test('true item proposes the correct option', () {
    // A seeded source that always returns true for nextBool is emulated by a
    // custom Random subclass.
    final TrueFalseItem? item = const TrueFalseBuilder()
        .buildItem(_question(), random: _FixedRandom(value: true));
    expect(item, isNotNull);
    expect(item!.isTrue, isTrue);
    expect(item.proposedOptionIndex, 1);
    expect(item.proposedOptionText, 'Option 1');
  });

  test('false item proposes a wrong option', () {
    final TrueFalseItem? item = const TrueFalseBuilder()
        .buildItem(_question(), random: _FixedRandom(value: false, index: 0));
    expect(item, isNotNull);
    expect(item!.isTrue, isFalse);
    expect(item.proposedOptionIndex, isNot(1));
    expect(item.proposedOptionText, isNot('Option 1'));
  });

  test('a single-option question is always truthful', () {
    final TrueFalseItem? item = const TrueFalseBuilder().buildItem(
        _question(optionCount: 1),
        random: _FixedRandom(value: false));
    expect(item, isNotNull);
    expect(item!.isTrue, isTrue);
    expect(item.proposedOptionIndex, 0);
  });

  test('buildAll skips questions without options', () {
    final Question empty = const Question(
      id: 2,
      bankId: 1,
      externalId: 'q2',
      text: 'Empty',
    );
    final List<TrueFalseItem> items =
        const TrueFalseBuilder().buildAll(<Question>[_question(), empty]);
    expect(items.length, 1);
  });

  test('buildAll is deterministic with a seeded Random', () {
    final List<Question> questions = <Question>[
      for (int i = 0; i < 10; i++)
        Question(
          id: i + 1,
          bankId: 1,
          externalId: 'q$i',
          text: 'Question $i',
          options: const <QuestionOption>[
            QuestionOption(position: 0, text: 'A'),
            QuestionOption(position: 1, text: 'B'),
            QuestionOption(position: 2, text: 'C'),
          ],
          correctAnswerIndex: 2,
        ),
    ];
    final List<TrueFalseItem> a =
        const TrueFalseBuilder().buildAll(questions, random: Random(7));
    final List<TrueFalseItem> b =
        const TrueFalseBuilder().buildAll(questions, random: Random(7));
    expect(a.map((TrueFalseItem i) => i.proposedOptionIndex),
        b.map((TrueFalseItem i) => i.proposedOptionIndex));
    for (final TrueFalseItem item in a) {
      expect(item.isTrue, item.proposedOptionIndex == 2);
      if (!item.isTrue) expect(item.proposedOptionIndex, isNot(2));
    }
  });
}

class _FixedRandom implements Random {
  _FixedRandom({this.value = false, this.index = 0});

  final bool value;
  final int index;

  @override
  bool nextBool() => value;

  @override
  double nextDouble() => 0;

  @override
  int nextInt(int max) => index % max;
}
