import 'dart:convert';

import '../entities/flashcard.dart';
import '../entities/material.dart';
import '../entities/question.dart';
import '../entities/question_bank.dart';

/// Pure material export builder. It preserves the material metadata, all
/// sources, banks, questions with full answer/explanation fields, and
/// flashcards while remaining valid UTF-8 JSON for Arabic/Unicode content.
String buildMaterialExportJson({
  required StudyMaterial material,
  required List<SubjectSource> sources,
  required List<QuestionBank> banks,
  required Map<int, List<Question>> questionsByBank,
  required Map<int, List<FlashcardView>> flashcardsByBank,
  DateTime? exportedAt,
}) {
  final List<Map<String, Object?>> payloadBanks = <Map<String, Object?>>[];
  for (final QuestionBank bank in banks) {
    final int? id = bank.id;
    if (id == null) continue;
    final List<Question> questions = questionsByBank[id] ?? const <Question>[];
    final List<FlashcardView> cards =
        flashcardsByBank[id] ?? const <FlashcardView>[];
    payloadBanks.add(<String, Object?>{
      'title': bank.title,
      'description': bank.description,
      'language': bank.language,
      'type': bank.resourceKind == 'flashcards'
          ? 'flashcards'
          : bank.questionType.name,
      'resourceKind': bank.resourceKind,
      'targetCount': bank.targetCount,
      'questions': <Map<String, Object?>>[
        for (final Question q in questions)
          <String, Object?>{
            'externalId': q.externalId,
            'type': q.type.name,
            'text': q.text,
            'options': <Map<String, Object?>>[
              for (final QuestionOption o in q.options)
                <String, Object?>{'position': o.position, 'text': o.text},
            ],
            'correctAnswerIndex': q.correctAnswerIndex,
            'correctAnswerText': q.correctAnswerText,
            'answerText': q.answerText,
            'acceptedAnswers': q.acceptedAnswers,
            'learningObjective': q.learningObjective,
            'sourceLanguage': q.sourceLanguage,
            'targetLanguage': q.targetLanguage,
            'explanation': q.explanation,
            'topic': q.topic,
            'difficulty': q.difficulty.name,
          },
      ],
      'flashcards': <Map<String, Object?>>[
        for (final FlashcardView c in cards)
          <String, Object?>{
            'front': c.flashcard.front,
            'back': c.flashcard.back,
            'explanation': c.flashcard.explanation,
          },
      ],
    });
  }
  return const JsonEncoder.withIndent('  ').convert(<String, Object?>{
    'format': 'KHIARATI_MATERIAL_V1',
    'version': 1,
    'material': <String, Object?>{
      'title': material.title,
      'description': material.description,
      'sourceKind': material.sourceKind,
      'sourceText': material.sourceText,
      'sourceFileName': material.sourceFileName,
      'icon': material.icon,
    },
    'exportedAt': (exportedAt ?? DateTime.now()).toUtc().toIso8601String(),
    'sources': <Map<String, Object?>>[
      for (final SubjectSource s in sources)
        <String, Object?>{
          'title': s.title,
          'kind': s.kind,
          'text': s.text,
          'fileName': s.fileName,
        },
    ],
    'banks': payloadBanks,
  });
}
