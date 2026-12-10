/// Optional difficulty label attached to an imported question.
///
/// Unknown or absent difficulty is stored as [QuestionDifficulty.unspecified]
/// and is never rejected — difficulty is metadata, not a correctness gate.
enum QuestionDifficulty {
  easy,
  medium,
  hard,
  unspecified;

  static QuestionDifficulty fromName(String? value) {
    final String normalized = (value ?? '').trim().toLowerCase();
    switch (normalized) {
      case 'easy':
        return QuestionDifficulty.easy;
      case 'medium':
      case 'intermediate':
        return QuestionDifficulty.medium;
      case 'hard':
      case 'difficult':
        return QuestionDifficulty.hard;
      default:
        return QuestionDifficulty.unspecified;
    }
  }

  /// Whether the raw string is one of the values the import protocol accepts.
  static bool isValidProtocolValue(String value) {
    final String normalized = value.trim().toLowerCase();
    return const <String>{
      'easy',
      'medium',
      'intermediate',
      'hard',
      'difficult',
    }.contains(normalized);
  }
}
