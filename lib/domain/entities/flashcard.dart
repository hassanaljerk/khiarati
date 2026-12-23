/// A student-created flashcard, owned by a subject (optionally a lecture).
class Flashcard {
  const Flashcard({
    this.id,
    required this.bankId,
    this.lectureId,
    required this.front,
    required this.back,
    this.explanation = '',
    this.createdAt,
    this.updatedAt,
  });

  final int? id;
  final int bankId;
  final int? lectureId;
  final String front;
  final String back;
  final String explanation;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  Flashcard copyWith({
    int? id,
    int? bankId,
    int? lectureId,
    String? front,
    String? back,
    String? explanation,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Flashcard(
      id: id ?? this.id,
      bankId: bankId ?? this.bankId,
      lectureId: lectureId ?? this.lectureId,
      front: front ?? this.front,
      back: back ?? this.back,
      explanation: explanation ?? this.explanation,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

/// Persistent review stats for a custom flashcard. Mirrors the learning engine
/// rule for mastery (default two consecutive known reviews).
class FlashcardReviewStats {
  const FlashcardReviewStats({
    required this.flashcardId,
    this.knownCount = 0,
    this.unknownCount = 0,
    this.consecutiveKnown = 0,
    this.isMastered = false,
    this.lastReviewedAt,
  });

  final int flashcardId;
  final int knownCount;
  final int unknownCount;
  final int consecutiveKnown;
  final bool isMastered;
  final DateTime? lastReviewedAt;
}

/// A flashcard with its stats and source subject title (All Subjects views).
class FlashcardView {
  const FlashcardView({
    required this.flashcard,
    required this.stats,
    required this.bankTitle,
  });

  final Flashcard flashcard;
  final FlashcardReviewStats? stats;
  final String bankTitle;
}
