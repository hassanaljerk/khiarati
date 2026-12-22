/// The real stages of an AI generation operation. The UI may only present a
/// stage as completed/active after the application actually reached it; no
/// timer invents progress.
enum AiGenerationStage {
  receivingContent,
  preparingText,
  analyzingContent,
  identifyingInformation,
  generatingQuestions,
  validatingQuestions,
  savingBank,
  completed,
  failed;

  static const List<AiGenerationStage> pipeline = <AiGenerationStage>[
    AiGenerationStage.receivingContent,
    AiGenerationStage.preparingText,
    AiGenerationStage.analyzingContent,
    AiGenerationStage.identifyingInformation,
    AiGenerationStage.generatingQuestions,
    AiGenerationStage.validatingQuestions,
    AiGenerationStage.savingBank,
  ];

  static AiGenerationStage fromName(String? value) {
    for (final AiGenerationStage stage in AiGenerationStage.values) {
      if (stage.name == value) return stage;
    }
    return AiGenerationStage.receivingContent;
  }

  int get indexInPipeline {
    final int index = pipeline.indexOf(this);
    return index == -1 ? pipeline.length : index;
  }

  bool get isTerminal =>
      this == AiGenerationStage.completed || this == AiGenerationStage.failed;
}
