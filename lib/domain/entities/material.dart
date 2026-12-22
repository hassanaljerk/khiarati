import 'ai_question_type.dart';
import 'progress_breakdown.dart';

/// The highest organizational level: a study material (for example Biology or
/// Physics). A material owns one or more question banks, and each bank holds
/// exactly one question type.
class StudyMaterial {
  const StudyMaterial({
    this.id,
    required this.title,
    this.description = '',
    this.createdAt,
    this.updatedAt,
  });

  final int? id;
  final String title;
  final String description;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  StudyMaterial copyWith({
    int? id,
    String? title,
    String? description,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return StudyMaterial(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

/// A material with aggregate counts across all of its banks.
class MaterialOverview {
  const MaterialOverview({
    required this.material,
    required this.bankCount,
    required this.totalQuestions,
    required this.masteredQuestions,
    required this.principleMasteryQuestions,
    required this.questionTypes,
    required this.updatedAt,
  });

  final StudyMaterial material;
  final int bankCount;
  final int totalQuestions;
  final int masteredQuestions;

  /// Questions answered correctly at least once, including mastered ones.
  final int principleMasteryQuestions;

  final Set<AiQuestionType> questionTypes;
  final DateTime updatedAt;

  ProgressBreakdown get progressBreakdown => ProgressBreakdown.fromCounts(
        total: totalQuestions,
        mastered: masteredQuestions,
        initialMastery: principleMasteryQuestions,
      );

  double get progress => progressBreakdown.overallFraction;
}
