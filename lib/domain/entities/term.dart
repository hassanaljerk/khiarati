/// A bilingual terminology entry (Arabic and English) owned by a subject.
class Term {
  const Term({
    this.id,
    required this.bankId,
    this.lectureId,
    required this.termAr,
    required this.termEn,
    this.note = '',
    this.createdAt,
    this.updatedAt,
  });

  final int? id;
  final int bankId;
  final int? lectureId;
  final String termAr;
  final String termEn;
  final String note;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  Term copyWith({
    int? id,
    int? bankId,
    int? lectureId,
    bool clearLecture = false,
    String? termAr,
    String? termEn,
    String? note,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Term(
      id: id ?? this.id,
      bankId: bankId ?? this.bankId,
      lectureId: clearLecture ? null : (lectureId ?? this.lectureId),
      termAr: termAr ?? this.termAr,
      termEn: termEn ?? this.termEn,
      note: note ?? this.note,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

/// A term together with its subject title (used by All Subjects views).
class TermView {
  const TermView({required this.term, required this.bankTitle});

  final Term term;
  final String bankTitle;
}
