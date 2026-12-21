/// One position in a typed terminology answer, marked green or red by
/// comparing it with the expected spelling character by character.
class TermLetterMark {
  const TermLetterMark({
    required this.expected,
    required this.typed,
    required this.correct,
    required this.missing,
  });

  final String expected;
  final String typed;
  final bool correct;

  /// True when the student typed fewer characters than the correct spelling.
  final bool missing;
}

/// Result of comparing a typed term with its correct spelling.
class TermSpellingResult {
  const TermSpellingResult({
    required this.marks,
    required this.wrongLetters,
  });

  final List<TermLetterMark> marks;

  /// The typed letters that are wrong (or missing expected letters), in order.
  final List<String> wrongLetters;

  bool get isCorrect =>
      marks.isNotEmpty && marks.every((TermLetterMark m) => m.correct);

  bool get isEmpty => marks.isEmpty;
}

/// Pure comparison rules for terminology writing practice.
///
/// English answers are compared case-insensitively; Arabic answers ignore
/// diacritics and common alef/ya/ta-marbuta variants while still marking the
/// student's answer letter by letter by position.
class TermSpelling {
  const TermSpelling();

  TermSpellingResult compare({
    required String expected,
    required String typed,
    required bool arabic,
  }) {
    final List<String> expectedLetters = _letters(_normalize(expected, arabic));
    final List<String> typedLetters = _letters(_normalize(typed, arabic));
    final int length = expectedLetters.length > typedLetters.length
        ? expectedLetters.length
        : typedLetters.length;
    final List<TermLetterMark> marks = <TermLetterMark>[];
    final List<String> wrong = <String>[];
    for (int i = 0; i < length; i++) {
      final String e = i < expectedLetters.length ? expectedLetters[i] : '';
      final String t = i < typedLetters.length ? typedLetters[i] : '';
      final bool correct = e.isNotEmpty && t.isNotEmpty && e == t;
      final bool missing = t.isEmpty;
      marks.add(
        TermLetterMark(
            expected: e, typed: t, correct: correct, missing: missing),
      );
      if (!correct) {
        final String shown = t.isNotEmpty ? t : e;
        if (shown.isNotEmpty) wrong.add(shown);
      }
    }
    return TermSpellingResult(marks: marks, wrongLetters: wrong);
  }

  String _normalize(String input, bool arabic) {
    if (arabic) {
      return input
          .trim()
          .replaceAll(RegExp(r'[\u064B-\u065F\u0670\u0640]'), '')
          .replaceAll(RegExp(r'[أإآ]'), 'ا')
          .replaceAll('ى', 'ي')
          .replaceAll('ة', 'ه')
          .replaceAll(RegExp(r'\s+'), ' ');
    }
    return input.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  }

  List<String> _letters(String value) =>
      value.runes.map((int rune) => String.fromCharCode(rune)).toList();
}
