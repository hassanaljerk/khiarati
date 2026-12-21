/// A short study note written by the student inside a subject (optionally
/// linked to a lecture). Notes are independent of learning history and travel
/// with the subject in backups.
class Note {
  const Note({
    this.id,
    required this.bankId,
    this.lectureId,
    required this.title,
    this.body = '',
    this.createdAt,
    this.updatedAt,
  });

  final int? id;
  final int bankId;
  final int? lectureId;
  final String title;
  final String body;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  Note copyWith({
    int? id,
    int? bankId,
    int? lectureId,
    bool clearLecture = false,
    String? title,
    String? body,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Note(
      id: id ?? this.id,
      bankId: bankId ?? this.bankId,
      lectureId: clearLecture ? null : (lectureId ?? this.lectureId),
      title: title ?? this.title,
      body: body ?? this.body,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
