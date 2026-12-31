import 'ai_generated_question.dart';
import 'knowledge_map.dart';

/// A locally-valid question kept in the file draft store as "checking" until
/// the Phase 5 model verification accepts it. Drafts never enter the database,
/// exams or review until accepted.
class GenerationDraft {
  const GenerationDraft({
    required this.item,
    required this.candidate,
    required this.batchIndex,
    this.regenerateAttempted = false,
  });

  final KnowledgeItem item;
  final AiGeneratedQuestion candidate;
  final int batchIndex;
  final bool regenerateAttempted;

  String get statusLabel => 'checking';

  Map<String, Object?> toJson() => <String, Object?>{
        'item': item.toJson(),
        'candidate': candidate.toJson(),
        'batchIndex': batchIndex,
        'regenerateAttempted': regenerateAttempted,
        'status': statusLabel,
      };

  static GenerationDraft? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final Map<String, Object?> json = raw.cast<String, Object?>();
    final KnowledgeItem? item = KnowledgeItem.fromJson(json['item'], page: 0);
    if (item == null) return null;
    final Object? rawItem = json['item'];
    final int page = rawItem is Map ? ((rawItem['page'] as int?) ?? 0) : 0;
    if (page < 1) return null;
    final AiGeneratedQuestion? candidate =
        AiGeneratedQuestion.fromJson(json['candidate']);
    if (candidate == null) return null;
    return GenerationDraft(
      item: KnowledgeItem(
        id: item.id,
        kind: item.kind,
        statement: item.statement,
        quote: item.quote,
        importance: item.importance,
        page: page,
      ),
      candidate: candidate,
      batchIndex: (json['batchIndex'] as int?) ?? 1,
      regenerateAttempted: json['regenerateAttempted'] == true,
    );
  }

  GenerationDraft copyWith({
    AiGeneratedQuestion? candidate,
    bool? regenerateAttempted,
  }) {
    return GenerationDraft(
      item: item,
      candidate: candidate ?? this.candidate,
      batchIndex: batchIndex,
      regenerateAttempted: regenerateAttempted ?? this.regenerateAttempted,
    );
  }
}
