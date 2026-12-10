import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/core/constants/app_constants.dart';
import 'package:khiarati/domain/entities/question_difficulty.dart';
import 'package:khiarati/domain/services/import_models.dart';
import 'package:khiarati/domain/services/import_parser.dart';

void main() {
  const ImportParser parser = ImportParser();
  String fixture(String name) => File('test/fixtures/$name').readAsStringSync();

  bool hasIssue(ImportPreview preview, ImportIssueCode code) =>
      preview.issues.any((ImportIssue i) => i.code == code);

  group('valid payloads', () {
    test('parses an English payload', () {
      final ImportPreview preview = parser.parse(fixture('valid_en.json'));
      expect(preview.hasFatal, isFalse);
      expect(preview.canImport, isTrue);
      expect(preview.title, 'Human Anatomy - Chapter 1');
      expect(preview.language, 'en');
      expect(preview.totalQuestions, 3);
      expect(preview.validCount, 3);
      expect(preview.duplicateCount, 0);
      expect(preview.topics, contains('Cardiovascular System'));
      expect(preview.validQuestions.first.difficulty, QuestionDifficulty.easy);
      expect(preview.validQuestions[1].options.length, 3);
    });

    test('parses an Arabic payload and preserves Arabic text', () {
      final ImportPreview preview = parser.parse(fixture('valid_ar.json'));
      expect(preview.canImport, isTrue);
      expect(preview.language, 'ar');
      expect(preview.validCount, 2);
      expect(preview.validQuestions.first.text, contains('المبتدأ'));
      expect(preview.validQuestions.first.options.first, 'الطالبُ');
    });

    test('parses a mixed-language payload', () {
      final ImportPreview preview = parser.parse(fixture('mixed.json'));
      expect(preview.canImport, isTrue);
      expect(preview.validCount, 2);
      expect(preview.topics.length, 2);
    });

    test('strips a surrounding markdown fence', () {
      final String raw = '```json\n${fixture('valid_en.json')}\n```';
      final ImportPreview preview = parser.parse(raw);
      expect(preview.canImport, isTrue);
      expect(preview.validCount, 3);
    });

    test('supports a two-option question', () {
      const String raw = '''
      {
        "format": "KHIARATI_MCQ_V1",
        "title": "True or False",
        "questions": [
          {"id": "t1", "question": "The sky is blue.", "options": ["True", "False"], "correctAnswerIndex": 0}
        ]
      }
      ''';
      final ImportPreview preview = parser.parse(raw);
      expect(preview.canImport, isTrue);
      expect(preview.validQuestions.first.options.length, 2);
    });

    test('accepts a correctAnswer string matched against the options', () {
      const String raw = '''
      {
        "format": "KHIARATI_MCQ_V1",
        "title": "Fallback",
        "questions": [
          {"id": "f1", "question": "Pick B", "options": ["A", "B", "C"], "correctAnswer": "B"}
        ]
      }
      ''';
      final ImportPreview preview = parser.parse(raw);
      expect(preview.canImport, isTrue);
      expect(preview.validQuestions.first.correctAnswerIndex, 1);
    });
  });

  group('fatal payloads', () {
    test('empty input', () {
      final ImportPreview preview = parser.parse('   ');
      expect(preview.hasFatal, isTrue);
      expect(hasIssue(preview, ImportIssueCode.emptyInput), isTrue);
    });

    test('invalid JSON syntax', () {
      final ImportPreview preview = parser.parse('{ not json ');
      expect(preview.hasFatal, isTrue);
      expect(hasIssue(preview, ImportIssueCode.syntax), isTrue);
    });

    test('a JSON array is not an object', () {
      final ImportPreview preview = parser.parse('[]');
      expect(preview.hasFatal, isTrue);
      expect(hasIssue(preview, ImportIssueCode.notAnObject), isTrue);
    });

    test('wrong protocol id', () {
      const String raw =
          '{"format": "SOME_OTHER_FORMAT", "title": "x", "questions": []}';
      final ImportPreview preview = parser.parse(raw);
      expect(preview.hasFatal, isTrue);
      expect(hasIssue(preview, ImportIssueCode.formatId), isTrue);
      expect(AppConstants.importProtocolId, 'KHIARATI_MCQ_V1');
    });

    test('missing title', () {
      const String raw = '{"format": "KHIARATI_MCQ_V1", "questions": []}';
      final ImportPreview preview = parser.parse(raw);
      expect(preview.hasFatal, isTrue);
      expect(hasIssue(preview, ImportIssueCode.missingTitle), isTrue);
    });

    test('no questions', () {
      const String raw =
          '{"format": "KHIARATI_MCQ_V1", "title": "x", "questions": []}';
      final ImportPreview preview = parser.parse(raw);
      expect(preview.hasFatal, isTrue);
      expect(hasIssue(preview, ImportIssueCode.noQuestions), isTrue);
    });
  });

  group('question-level validation', () {
    String wrap(String questions) =>
        '{"format": "KHIARATI_MCQ_V1", "title": "T", "questions": [$questions]}';

    test('duplicate ids are reported and the first is kept', () {
      final ImportPreview preview = parser.parse(
        wrap(
          '{"id": "dup", "question": "A?", "options": ["1", "2"], "correctAnswerIndex": 0},'
          '{"id": "dup", "question": "B?", "options": ["1", "2"], "correctAnswerIndex": 1}',
        ),
      );
      expect(preview.canImport, isTrue);
      expect(preview.validCount, 1);
      expect(preview.duplicateCount, 1);
      expect(preview.duplicateIds, contains('dup'));
      expect(hasIssue(preview, ImportIssueCode.duplicateId), isTrue);
    });

    test('a missing question id is rejected', () {
      final ImportPreview preview = parser.parse(
        wrap(
          '{"question": "No id", "options": ["1", "2"], "correctAnswerIndex": 0}',
        ),
      );
      expect(preview.validCount, 0);
      expect(hasIssue(preview, ImportIssueCode.missingQuestionId), isTrue);
    });

    test('an out-of-range correct index is rejected', () {
      final ImportPreview preview = parser.parse(
        wrap(
          '{"id": "x", "question": "Q", "options": ["1", "2", "3"], "correctAnswerIndex": 5}',
        ),
      );
      expect(preview.validCount, 0);
      expect(hasIssue(preview, ImportIssueCode.badCorrectIndex), isTrue);
    });

    test('fewer than two options is rejected', () {
      final ImportPreview preview = parser.parse(
        wrap(
          '{"id": "x", "question": "Q", "options": ["only"], "correctAnswerIndex": 0}',
        ),
      );
      expect(preview.validCount, 0);
      expect(hasIssue(preview, ImportIssueCode.tooFewOptions), isTrue);
    });

    test('empty question text is rejected', () {
      final ImportPreview preview = parser.parse(
        wrap(
          '{"id": "x", "question": "   ", "options": ["1", "2"], "correctAnswerIndex": 0}',
        ),
      );
      expect(preview.validCount, 0);
      expect(hasIssue(preview, ImportIssueCode.missingQuestionText), isTrue);
    });

    test('an unknown difficulty is a warning, not an error', () {
      final ImportPreview preview = parser.parse(
        wrap(
          '{"id": "x", "question": "Q", "options": ["1", "2"], "correctAnswerIndex": 0, "difficulty": "insane"}',
        ),
      );
      expect(preview.canImport, isTrue);
      expect(preview.warningCount, 1);
      expect(hasIssue(preview, ImportIssueCode.badDifficulty), isTrue);
      expect(
        preview.validQuestions.first.difficulty,
        QuestionDifficulty.unspecified,
      );
    });

    test('invalidCount counts rejected questions', () {
      final ImportPreview preview = parser.parse(
        wrap(
          '{"id": "ok", "question": "Q", "options": ["1", "2"], "correctAnswerIndex": 0},'
          '{"id": "bad", "question": "Q", "options": ["1"], "correctAnswerIndex": 0}',
        ),
      );
      expect(preview.validCount, 1);
      expect(preview.invalidCount, 1);
    });
  });
}
