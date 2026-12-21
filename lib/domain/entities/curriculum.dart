import 'progress_breakdown.dart';

/// A chapter inside a subject (question bank). Chapters group lectures.
class Chapter {
  const Chapter({
    this.id,
    required this.bankId,
    required this.title,
    this.description = '',
    this.position = 0,
    this.createdAt,
    this.updatedAt,
  });

  final int? id;
  final int bankId;
  final String title;
  final String description;
  final int position;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  Chapter copyWith({
    int? id,
    int? bankId,
    String? title,
    String? description,
    int? position,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Chapter(
      id: id ?? this.id,
      bankId: bankId ?? this.bankId,
      title: title ?? this.title,
      description: description ?? this.description,
      position: position ?? this.position,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

/// A lecture inside a chapter. Lectures organize a subject's questions (and
/// terminology); learning progress always stays on the questions themselves.
class Lecture {
  const Lecture({
    this.id,
    required this.chapterId,
    required this.title,
    this.description = '',
    this.position = 0,
    this.createdAt,
    this.updatedAt,
  });

  final int? id;
  final int chapterId;
  final String title;
  final String description;
  final int position;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  Lecture copyWith({
    int? id,
    int? chapterId,
    String? title,
    String? description,
    int? position,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Lecture(
      id: id ?? this.id,
      chapterId: chapterId ?? this.chapterId,
      title: title ?? this.title,
      description: description ?? this.description,
      position: position ?? this.position,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

/// A lecture with its real question count, progress and (when available)
/// terminology count.
class LectureSummary {
  const LectureSummary({
    required this.lecture,
    required this.questionIds,
    required this.questionCount,
    required this.termCount,
    required this.progressBreakdown,
  });

  final Lecture lecture;
  final List<int> questionIds;
  final int questionCount;
  final int termCount;
  final ProgressBreakdown progressBreakdown;

  double get progress => progressBreakdown.overallFraction;
}

/// A chapter with its lectures and aggregated progress.
class ChapterSummary {
  const ChapterSummary({
    required this.chapter,
    required this.lectures,
    required this.questionIds,
    required this.questionCount,
    required this.termCount,
    required this.progressBreakdown,
  });

  final Chapter chapter;
  final List<LectureSummary> lectures;
  final List<int> questionIds;
  final int questionCount;
  final int termCount;
  final ProgressBreakdown progressBreakdown;

  double get progress => progressBreakdown.overallFraction;
}

/// The full chapter > lecture tree of one subject.
class SubjectCurriculum {
  const SubjectCurriculum({
    required this.bankId,
    required this.chapters,
    required this.unassignedQuestionIds,
    required this.totalQuestions,
    required this.termCount,
    required this.progressBreakdown,
  });

  final int bankId;
  final List<ChapterSummary> chapters;

  /// Questions that are in the subject but not assigned to any lecture yet.
  final List<int> unassignedQuestionIds;
  final int totalQuestions;
  final int termCount;
  final ProgressBreakdown progressBreakdown;

  int get chapterCount => chapters.length;

  int get lectureCount => chapters.fold<int>(
      0, (int sum, ChapterSummary c) => sum + c.lectures.length);

  double get progress => progressBreakdown.overallFraction;
}
