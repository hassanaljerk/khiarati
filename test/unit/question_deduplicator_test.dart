import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/domain/entities/ai_generated_question.dart';
import 'package:khiarati/domain/entities/ai_question_type.dart';
import 'package:khiarati/domain/entities/question_difficulty.dart';
import 'package:khiarati/domain/services/content_fingerprint.dart';
import 'package:khiarati/domain/services/question_deduplicator.dart';

void main() {
  const QuestionDeduplicator dedupe = QuestionDeduplicator();

  AiGeneratedQuestion generated(
    String question,
    String answer, {
    String objective = '',
  }) {
    return AiGeneratedQuestion(
      question: question,
      correctAnswer: answer,
      questionType: AiQuestionType.questionAnswer,
      difficulty: QuestionDifficulty.medium,
      learningObjective: objective,
    );
  }

  test('normalizes case, punctuation, Arabic diacritics and alef variants', () {
    expect(
      dedupe.normalize('  مَا هِيَ الخَلِيَّةُ؟  '),
      dedupe.normalize('ما هي الخليه'),
    );
    expect(
      dedupe.normalize('Which ORGANELLE produces ATP?!'),
      'which organelle produces atp',
    );
    expect(
      dedupe.normalize('أين توجد النواة؟'),
      dedupe.normalize('اين توجد النواه'),
    );
  });

  test('detects exact duplicates after normalization', () {
    final DedupeRecord a = DedupeRecord.fromGenerated(
      generated('Which organelle produces ATP?', 'Mitochondrion'),
    );
    final DedupeRecord b = DedupeRecord.fromGenerated(
      generated('  which organelle produces ATP ? ', 'mitochondrion'),
    );
    expect(dedupe.isDuplicate(a, b), isTrue);
  });

  test('detects differently worded questions testing the same answer', () {
    final DedupeRecord a = DedupeRecord.fromGenerated(
      generated(
        'Which organelle produces most of the cell energy?',
        'Mitochondrion',
      ),
    );
    final DedupeRecord b = DedupeRecord.fromGenerated(
      generated(
        'What organelle produces most cell energy?',
        'Mitochondrion',
      ),
    );
    expect(dedupe.isDuplicate(a, b), isTrue);
  });

  test('detects same learning objective with related wording', () {
    final DedupeRecord a = DedupeRecord.fromGenerated(
      generated(
        'Which structure controls substances entering the cell?',
        'Cell membrane',
        objective: 'Describe the function of the cell membrane',
      ),
    );
    final DedupeRecord b = DedupeRecord.fromGenerated(
      generated(
        'What structure controls substances entering the cell?',
        'Cell wall',
        objective: 'Describe the function of the cell membrane',
      ),
    );
    expect(dedupe.isDuplicate(a, b), isTrue);
  });

  test('keeps legitimate questions with different objectives and wording', () {
    final DedupeRecord a = DedupeRecord.fromGenerated(
      generated(
        'Which organelle produces most ATP?',
        'Mitochondrion',
        objective: 'Identify the energy organelle',
      ),
    );
    final DedupeRecord b = DedupeRecord.fromGenerated(
      generated(
        'Which structure stores genetic material?',
        'Nucleus',
        objective: 'Identify the organelle holding DNA',
      ),
    );
    expect(dedupe.isDuplicate(a, b), isFalse);
  });

  test('filter removes duplicates within one batch and against existing', () {
    final List<AiGeneratedQuestion> accepted = dedupe.filter(
      <AiGeneratedQuestion>[
        generated('What is the basic unit of life?', 'The cell',
            objective: 'Cell definition'),
        generated('what is the basic unit of life', 'the cell',
            objective: 'Cell definition'),
        generated('Which organelle produces ATP?', 'Mitochondrion',
            objective: 'Energy organelle'),
        generated('Which organelle makes most ATP?', 'Mitochondrion',
            objective: 'Energy organelle'),
      ],
      existing: <DedupeRecord>[
        DedupeRecord.fromGenerated(
          generated('Name the basic unit of life.', 'The cell',
              objective: 'Cell definition'),
        ),
      ],
    );
    expect(accepted.length, 1);
    expect(accepted.single.question, contains('organelle produces ATP'));
  });

  test('fingerprint uses shared SHA-256 and separates different content', () {
    final String a = dedupe.fingerprint(question: 'Q?', answer: 'A');
    final String b = dedupe.fingerprint(question: ' q? ', answer: 'a');
    final String c = dedupe.fingerprint(question: 'Q?', answer: 'B');
    final String d = dedupe.fingerprint(question: 'Different?', answer: 'A');
    final String qHash = ContentFingerprint.sha256Hex(utf8.encode('q'));
    final String aHash = ContentFingerprint.sha256Hex(utf8.encode('a'));
    expect(a, '$qHash|$aHash');
    expect(RegExp(r'^[0-9a-f]{64}\|[0-9a-f]{64}$').hasMatch(a), isTrue);
    expect(a, b);
    expect(a, isNot(c));
    expect(a, isNot(d));
  });
}
