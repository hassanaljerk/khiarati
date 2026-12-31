import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/domain/entities/question.dart';
import 'package:khiarati/domain/services/option_shuffler.dart';

void main() {
  const OptionShuffler shuffler = OptionShuffler();

  const Question question = Question(
    id: 1,
    bankId: 1,
    externalId: 'q1',
    text: 'Pick A',
    options: <QuestionOption>[
      QuestionOption(position: 0, text: 'A'),
      QuestionOption(position: 1, text: 'B'),
      QuestionOption(position: 2, text: 'C'),
      QuestionOption(position: 3, text: 'D'),
    ],
    correctAnswerIndex: 0,
  );

  test('keeps every option and the same correct answer', () {
    final ShuffledQuestion shuffled =
        shuffler.shuffle(question, random: Random(1));

    expect(
      shuffled.question.options.map((QuestionOption o) => o.text).toSet(),
      <String>{'A', 'B', 'C', 'D'},
    );
    expect(shuffled.question.correctAnswerText, 'A');
    expect(
      shuffled.question.options[shuffled.question.correctAnswerIndex].text,
      'A',
    );
  });

  test('maps a display index back to the canonical option index', () {
    final ShuffledQuestion shuffled =
        shuffler.shuffle(question, random: Random(1));

    expect(shuffled.canonicalIndexes.length, 4);
    expect(shuffled.canonicalIndexes.toSet(), <int>{0, 1, 2, 3});
    expect(
      shuffled.canonicalIndexes[shuffled.question.correctAnswerIndex],
      0,
    );
    for (int display = 0; display < 4; display++) {
      final int canonical = shuffled.canonicalIndexes[display];
      expect(shuffled.question.options[display].text,
          question.options[canonical].text);
    }
  });

  test('never mutates the stored question', () {
    shuffler.shuffle(question, random: Random(3));

    expect(question.correctAnswerIndex, 0);
    expect(
      question.options.map((QuestionOption o) => o.text).toList(),
      <String>['A', 'B', 'C', 'D'],
    );
  });

  test('is deterministic for a seed', () {
    final ShuffledQuestion a = shuffler.shuffle(question, random: Random(7));
    final ShuffledQuestion b = shuffler.shuffle(question, random: Random(7));

    expect(
      a.question.options.map((QuestionOption o) => o.text).toList(),
      b.question.options.map((QuestionOption o) => o.text).toList(),
    );
    expect(a.canonicalIndexes, b.canonicalIndexes);
    expect(a.question.correctAnswerIndex, b.question.correctAnswerIndex);
  });

  test('a new session can produce a different order', () {
    final Set<String> orders = <String>{};
    for (int seed = 0; seed < 24; seed++) {
      final ShuffledQuestion shuffled =
          shuffler.shuffle(question, random: Random(seed));
      orders.add(
        shuffled.question.options.map((QuestionOption o) => o.text).join(),
      );
    }
    expect(orders.length, greaterThan(1));
  });

  test('order-dependent options are never reordered', () {
    const Question dependent = Question(
      bankId: 1,
      externalId: 'dependent',
      text: 'Pick one',
      options: <QuestionOption>[
        QuestionOption(position: 0, text: 'First'),
        QuestionOption(position: 1, text: 'Second'),
        QuestionOption(position: 2, text: 'All of the above'),
        QuestionOption(position: 3, text: 'None of the above'),
      ],
      correctAnswerIndex: 2,
    );
    expect(
      OptionShuffler.hasOrderDependentOptions(
        dependent.options.map((QuestionOption o) => o.text),
      ),
      isTrue,
    );
    final ShuffledQuestion shuffled =
        shuffler.shuffle(dependent, random: Random(1));
    expect(
      shuffled.question.options.map((QuestionOption o) => o.text).toList(),
      <String>['First', 'Second', 'All of the above', 'None of the above'],
    );
    expect(shuffled.question.correctAnswerIndex, 2);
    expect(shuffled.canonicalIndexes, <int>[0, 1, 2, 3]);
  });

  test('single-option and empty questions are safe', () {
    const Question one = Question(
      bankId: 1,
      externalId: 'one',
      text: 'One',
      options: <QuestionOption>[QuestionOption(position: 0, text: 'Only')],
      correctAnswerIndex: 0,
    );
    final ShuffledQuestion shuffledOne =
        shuffler.shuffle(one, random: Random(1));
    expect(shuffledOne.question.correctAnswerIndex, 0);
    expect(shuffledOne.canonicalIndexes, <int>[0]);
    expect(shuffledOne.question.correctAnswerText, 'Only');

    const Question empty = Question(
      bankId: 1,
      externalId: 'empty',
      text: 'Empty',
    );
    final ShuffledQuestion shuffledEmpty =
        shuffler.shuffle(empty, random: Random(1));
    expect(shuffledEmpty.question.options, isEmpty);
    expect(shuffledEmpty.canonicalIndexes, isEmpty);
  });
}
