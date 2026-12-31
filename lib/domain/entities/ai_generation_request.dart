import 'dart:typed_data';

import 'ai_question_type.dart';
import 'question_difficulty.dart';

/// One dedicated AI generation request. It contains everything needed to show
/// the settings summary, recreate the prompt, resume after a failure and audit
/// which source produced the questions.
class AiGenerationRequest {
  const AiGenerationRequest({
    required this.materialId,
    required this.materialTitle,
    required this.questionType,
    required this.questionCount,
    required this.difficulty,
    required this.outputLanguage,
    required this.lectureTitle,
    required this.sourceKind,
    this.sourceText = '',
    this.pdfBytes,
    this.pdfFilename = '',
    this.sourceLanguage = 'ar',
    this.targetLanguage = 'en',
    this.resourceKind = 'questions',
    this.sourceQuotes = const <String>[],
    this.pipelineMode = 'batch',
  });

  /// Null when the material must be created with [materialTitle].
  final int? materialId;
  final String materialTitle;
  final AiQuestionType questionType;
  final int questionCount;
  final QuestionDifficulty difficulty;

  /// Output language for questions and answers: `ar`, `en`, or `source`
  /// (preserve the source language without automatic translation).
  final String outputLanguage;

  /// Lecture/exercise title shown in the bank and in the generated questions.
  final String lectureTitle;

  /// `text` or `pdf`.
  final String sourceKind;
  final String sourceText;
  final Uint8List? pdfBytes;
  final String pdfFilename;

  /// Source/target language context for the English terminology extraction
  /// content type (the specialized prompt always extracts English terms
  /// literally present in the Arabic source).
  final String sourceLanguage;
  final String targetLanguage;

  /// 'questions' or 'flashcards'.
  final String resourceKind;

  /// Verbatim source quotes supplied by the Phase 3 knowledge map. Used to
  /// validate literal terminology/definitions even when native PDF requests
  /// have no extracted source text.
  final List<String> sourceQuotes;

  /// `batch` (legacy comparison path), `accurate` (Phase 5 model verification,
  /// default in the UI) or `fast` (local checks only).
  final String pipelineMode;

  bool get isLegacyBatchPipeline => pipelineMode == 'batch';
  bool get isStreamingPipeline => pipelineMode != 'batch';
  bool get isAccuratePipeline => pipelineMode == 'accurate';
  bool get isFastPipeline => pipelineMode == 'fast';

  bool get isFlashcards => resourceKind == 'flashcards';

  bool get isPdf => sourceKind == 'pdf';

  /// Technical source to hash for duplicate-session detection. The PDF bytes
  /// are represented by their length plus filename; questions are always
  /// compared semantically and by fingerprint as well.
  String get sourceSignature {
    if (isPdf) {
      return 'pdf:${pdfFilename.trim()}:${pdfBytes?.length ?? 0}';
    }
    return 'text:${sourceText.trim().toLowerCase()}';
  }
}
