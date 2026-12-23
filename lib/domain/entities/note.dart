/// A short study note written by the student inside a subject (optionally
/// linked to a lecture). Notes are independent of learning history and travel
/// with the subject in backups.
class Note {
  const Note({
    this.id,
    required this.bankId,
    this.lectureId,
    this.chapterId,
    this.questionId,
    required this.title,
    this.body = '',
    this.createdAt,
    this.updatedAt,
  });

  final int? id;
  final int bankId;
  final int? lectureId;
  final int? chapterId;
  final int? questionId;
  final String title;
  final String body;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  Note copyWith({
    int? id,
    int? bankId,
    int? lectureId,
    bool clearLecture = false,
    int? chapterId,
    int? questionId,
    String? title,
    String? body,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Note(
      id: id ?? this.id,
      bankId: bankId ?? this.bankId,
      lectureId: clearLecture ? null : (lectureId ?? this.lectureId),
      chapterId: chapterId ?? this.chapterId,
      questionId: questionId ?? this.questionId,
      title: title ?? this.title,
      body: body ?? this.body,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

/// A note together with its subject's title (used by All Subjects views).
class NoteView {
  const NoteView({required this.note, required this.bankTitle});

  final Note note;
  final String bankTitle;
}
