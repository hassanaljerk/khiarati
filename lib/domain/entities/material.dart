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
    this.sourceKind = '',
    this.sourceText = '',
    this.sourceFileName = '',
    this.sourceFilePath = '',
    this.icon = '',
    this.createdAt,
    this.updatedAt,
  });

  final int? id;
  final String title;
  final String description;
  final String sourceKind;
  final String sourceText;
  final String sourceFileName;
  final String sourceFilePath;

  /// Stable key of the subject icon chosen by the student (see
  /// `subject_style.dart`). Empty for existing materials, which fall back to
  /// the default flask icon in the UI.
  final String icon;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  StudyMaterial copyWith({
    int? id,
    String? title,
    String? description,
    String? sourceKind,
    String? sourceText,
    String? sourceFileName,
    String? sourceFilePath,
    String? icon,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return StudyMaterial(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      sourceKind: sourceKind ?? this.sourceKind,
      sourceText: sourceText ?? this.sourceText,
      sourceFileName: sourceFileName ?? this.sourceFileName,
      sourceFilePath: sourceFilePath ?? this.sourceFilePath,
      icon: icon ?? this.icon,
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
    this.sourceCount = 0,
  });

  final StudyMaterial material;
  final int bankCount;
  final int totalQuestions;
  final int masteredQuestions;

  /// Questions answered correctly at least once, including mastered ones.
  final int principleMasteryQuestions;

  final Set<AiQuestionType> questionTypes;
  final DateTime updatedAt;

  /// Number of study sources stored for this subject.
  final int sourceCount;

  ProgressBreakdown get progressBreakdown => ProgressBreakdown.fromCounts(
        total: totalQuestions,
        mastered: masteredQuestions,
        initialMastery: principleMasteryQuestions,
      );

  double get progress => progressBreakdown.overallFraction;
}

/// One study source that belongs to a subject (material). A subject can hold
/// several sources: pasted text and/or PDF files.
class SubjectSource {
  const SubjectSource({
    this.id,
    required this.materialId,
    required this.title,
    this.kind = 'text',
    this.text = '',
    this.fileName = '',
    this.filePath = '',
    this.createdAt,
    this.updatedAt,
  });

  final int? id;
  final int materialId;
  final String title;

  /// `text` or `pdf`.
  final String kind;
  final String text;
  final String fileName;
  final String filePath;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isPdf => kind == 'pdf';

  SubjectSource copyWith({
    int? id,
    int? materialId,
    String? title,
    String? kind,
    String? text,
    String? fileName,
    String? filePath,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return SubjectSource(
      id: id ?? this.id,
      materialId: materialId ?? this.materialId,
      title: title ?? this.title,
      kind: kind ?? this.kind,
      text: text ?? this.text,
      fileName: fileName ?? this.fileName,
      filePath: filePath ?? this.filePath,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
