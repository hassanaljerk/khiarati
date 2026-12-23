import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/domain/services/term_spelling.dart';

void main() {
  const TermSpelling spelling = TermSpelling();

  test('marks each English letter green/red by position', () {
    final TermSpellingResult result = spelling.compare(
      expected: 'compound',
      typed: 'compuond',
      arabic: false,
    );
    expect(result.isCorrect, isFalse);
    expect(result.marks.length, 8);
    expect(result.marks.map((TermLetterMark m) => m.correct), <bool>[
      true,
      true,
      true,
      true,
      false,
      false,
      true,
      true,
    ]);
    expect(result.marks[4].typed, 'u');
    expect(result.marks[4].expected, 'o');
    expect(result.wrongLetters, <String>['u', 'o']);
  });

  test('English comparison ignores case and outer whitespace', () {
    final TermSpellingResult result = spelling.compare(
      expected: 'Compound',
      typed: '  compound ',
      arabic: false,
    );
    expect(result.isCorrect, isTrue);
    expect(result.wrongLetters, isEmpty);
  });

  test('detects missing and extra letters', () {
    final TermSpellingResult short = spelling.compare(
      expected: 'acid',
      typed: 'ac',
      arabic: false,
    );
    expect(short.isCorrect, isFalse);
    expect(short.marks.length, 4);
    expect(short.marks[2].missing, isTrue);
    expect(short.marks[2].correct, isFalse);

    final TermSpellingResult long = spelling.compare(
      expected: 'acid',
      typed: 'acids',
      arabic: false,
    );
    expect(long.isCorrect, isFalse);
    expect(long.marks.length, 5);
    expect(long.marks.last.typed, 's');
    expect(long.marks.last.correct, isFalse);
  });

  test('Arabic comparison ignores diacritics and alef variants', () {
    final TermSpellingResult result = spelling.compare(
      expected: 'مُرَكَّب',
      typed: 'مركب',
      arabic: true,
    );
    expect(result.isCorrect, isTrue);
    final TermSpellingResult variant = spelling.compare(
      expected: 'أكسيد',
      typed: 'اكسيد',
      arabic: true,
    );
    expect(variant.isCorrect, isTrue);
    final TermSpellingResult wrong = spelling.compare(
      expected: 'مركب',
      typed: 'مركب',
      arabic: true,
    );
    expect(wrong.isCorrect, isTrue);
  });
}
