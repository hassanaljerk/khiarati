import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/core/constants/app_constants.dart';
import 'package:khiarati/domain/entities/question_difficulty.dart';
import 'package:khiarati/domain/services/import_models.dart';
import 'package:khiarati/domain/services/import_parser.dart';
import 'package:khiarati/domain/services/import_validation.dart';

void main() {
  const ImportParser parser = ImportParser();
  String fixture(String name) => File('test/fixtures/$name').readAsStringSync();

  bool hasIssue(ImportPreview preview, ImportIssueCode code) =>
      preview.issues.any((ImportIssue i) => i.code == code);

  group('KQ2 valid payloads', () {
    test('parses the English KQ2 fixture with exact answer matching', () {
      final ImportPreview preview = parser.parse(fixture('valid_kq2.json'));
      expect(preview.hasFatal, isFalse);
      expect(preview.canImport, isTrue);
      expect(preview.title, 'Human Anatomy');
      expect(preview.language, 'en');
      expect(preview.totalQuestions, 3);
      expect(preview.validCount, 3);
      expect(preview.duplicateCount, 0);
      expect(preview.invalidCount, 0);
      expect(preview.validQuestions.first.externalId, '1');
      expect(
        preview.validQuestions.first.text,
        'Which organ pumps blood throughout the body?',
      );
      expect(preview.validQuestions.first.options, <String>[
        'Liver',
        'Heart',
        'Lung',
        'Kidney',
      ]);
      expect(preview.validQuestions.first.correctAnswerIndex, 1);
      expect(
        preview.validQuestions.first.explanation,
        'The heart pumps blood throughout the body through the circulatory '
        'system.',
      );
      expect(preview.validQuestions[1].correctAnswerIndex, 1);
      expect(preview.validQuestions[2].options.length, 4);
      expect(preview.validQuestions[2].correctAnswerIndex, 2);
    });

    test('parses an Arabic KQ2 payload and preserves the Arabic text', () {
      final ImportPreview preview = parser.parse(fixture('valid_kq2_ar.json'));
      expect(preview.canImport, isTrue);
      expect(preview.title, 'اللغة العربية - النحو');
      expect(preview.language, 'ar');
      expect(preview.validCount, 2);
      expect(preview.validQuestions.first.text, contains('المبتدأ'));
      expect(preview.validQuestions.first.options.first, 'الطالبُ');
      expect(preview.validQuestions.first.explanation, contains('المبتدأ'));
    });

    test('supports mixed-language content in one bank', () {
      const String raw = '''
      {
        "f": "KQ2",
        "n": "Mixed bank",
        "l": "mixed",
        "q": [
          {"i": "m1", "t": "What is the capital of Egypt?", "o": ["Cairo", "Giza"], "a": "Cairo", "e": "Cairo is the capital."},
          {"i": "m2", "t": "ما عاصمة مصر؟", "o": ["القاهرة", "الجيزة"], "a": "القاهرة", "e": "القاهرة هي العاصمة."}
        ]
      }
      ''';
      final ImportPreview preview = parser.parse(raw);
      expect(preview.canImport, isTrue);
      expect(preview.language, 'mixed');
      expect(preview.validCount, 2);
    });

    test('strips a surrounding markdown fence', () {
      final String raw = '```json\n${fixture('valid_kq2.json')}\n```';
      final ImportPreview preview = parser.parse(raw);
      expect(preview.canImport, isTrue);
      expect(preview.validCount, 3);
    });

    test('supports a two-option question and ignores extra metadata', () {
      const String raw = '''
      {
        "f": "KQ2",
        "n": "True or False",
        "l": "en",
        "q": [
          {"i": "t1", "t": "The sky is blue.", "o": ["True", "False"], "a": "True", "e": "Rayleigh scattering makes the sky look blue.", "difficulty": "easy", "topic": "Light"}
        ]
      }
      ''';
      final ImportPreview preview = parser.parse(raw);
      expect(preview.canImport, isTrue);
      expect(preview.validQuestions.first.options.length, 2);
      expect(preview.validQuestions.first.correctAnswerIndex, 0);
      expect(preview.validQuestions.first.topic, isEmpty);
      expect(
        preview.validQuestions.first.difficulty,
        QuestionDifficulty.unspecified,
      );
    });

    test('accepts integer ids as strings and defaults a missing language', () {
      const String raw = '''
      {
        "f": "KQ2",
        "n": "Numbers",
        "q": [
          {"i": 1, "t": "Pick A", "o": ["A", "B"], "a": "A", "e": "A is correct."}
        ]
      }
      ''';
      final ImportPreview preview = parser.parse(raw);
      expect(preview.canImport, isTrue);
      expect(preview.language, 'en');
      expect(preview.validQuestions.first.externalId, '1');
    });

    test('missing or null language defaults to en', () {
      final ImportPreview nullLanguage = parser.parse(
        '{"f":"KQ2","n":"T","l":null,"q":['
        '{"i":"1","t":"Q","o":["a","b"],"a":"a","e":"x"}]}',
      );
      expect(nullLanguage.canImport, isTrue);
      expect(nullLanguage.language, 'en');
    });

    test('normalizes supported language identifiers', () {
      for (final String rawLanguage in <String>[' AR ', 'En', 'Mixed']) {
        final ImportPreview preview = parser.parse(
          jsonEncode(<String, Object?>{
            'f': 'KQ2',
            'n': 'T',
            'l': rawLanguage,
            'q': <Map<String, Object?>>[
              <String, Object?>{
                'i': '1',
                't': 'Q',
                'o': <String>['a', 'b'],
                'a': 'a',
                'e': 'why',
              },
            ],
          }),
        );
        expect(preview.canImport, isTrue);
        expect(preview.language, rawLanguage.trim().toLowerCase());
      }
    });
  });

  group('KQ2 language validation', () {
    String payload(Object? language) => jsonEncode(<String, Object?>{
          'f': 'KQ2',
          'n': 'T',
          'l': language,
          'q': <Map<String, Object?>>[
            <String, Object?>{
              'i': '1',
              't': 'Q',
              'o': <String>['a', 'b'],
              'a': 'a',
              'e': 'why',
            },
          ],
        });

    test('rejects unsupported non-empty language identifiers', () {
      for (final String language in <String>[
        'fr',
        'es',
        'ar-EG',
        'en-US',
        'english',
        'german',
      ]) {
        final ImportPreview preview = parser.parse(payload(language));
        expect(preview.hasFatal, isTrue, reason: language);
        expect(preview.canImport, isFalse, reason: language);
        expect(hasIssue(preview, ImportIssueCode.unsupportedLanguage), isTrue,
            reason: language);
        final ImportIssue issue = preview.issues.firstWhere(
            (ImportIssue i) => i.code == ImportIssueCode.unsupportedLanguage);
        expect(issue.detail, language);
      }
    });

    test('rejects non-string and blank language identifiers', () {
      for (final Object language in <Object>[123, true, '', '   ']) {
        final ImportPreview preview = parser.parse(payload(language));
        expect(preview.hasFatal, isTrue, reason: '$language');
        expect(hasIssue(preview, ImportIssueCode.unsupportedLanguage), isTrue,
            reason: '$language');
      }
    });
  });

  group('format detection', () {
    const String kq2Question =
        '{"i":"1","t":"Q","o":["a","b"],"a":"a","e":"why"}';
    const String legacyQuestion =
        '{"id":"1","question":"Q","options":["a","b"],"correctAnswerIndex":0}';

    test('legacy payload with an unrelated f field is parsed as legacy', () {
      for (final Object? unrelatedF in <Object?>['not-a-format', 123, null]) {
        final String raw = jsonEncode(<String, Object?>{
          'format': 'KHIARATI_MCQ_V1',
          'f': unrelatedF,
          'title': 'Legacy with extra field',
          'language': 'en',
          'questions': <Object?>[
            jsonDecode(legacyQuestion),
          ],
        });
        final ImportPreview preview = parser.parse(raw);
        expect(preview.hasFatal, isFalse, reason: '$unrelatedF');
        expect(preview.canImport, isTrue, reason: '$unrelatedF');
        expect(preview.title, 'Legacy with extra field');
        expect(preview.validCount, 1);
      }
    });

    test('conflicting KQ2 and legacy markers are rejected as ambiguous', () {
      final String raw = jsonEncode(<String, Object?>{
        'f': 'KQ2',
        'format': 'KHIARATI_MCQ_V1',
        'n': 'T',
        'title': 'T',
        'l': 'en',
        'q': <Object?>[jsonDecode(kq2Question)],
        'questions': <Object?>[jsonDecode(legacyQuestion)],
      });
      final ImportPreview preview = parser.parse(raw);
      expect(preview.hasFatal, isTrue);
      expect(preview.canImport, isFalse);
      expect(hasIssue(preview, ImportIssueCode.formatId), isTrue);
      final ImportIssue issue = preview.issues
          .firstWhere((ImportIssue i) => i.code == ImportIssueCode.formatId);
      expect(issue.detail, contains('conflicting'));
    });

    test('KQ2 marker in format without f is rejected', () {
      final ImportPreview preview = parser.parse(
        '{"format":"KQ2","n":"T","l":"en","q":[$kq2Question]}',
      );
      expect(preview.hasFatal, isTrue);
      expect(hasIssue(preview, ImportIssueCode.formatId), isTrue);
    });

    test('legacy fields without the explicit format marker are rejected', () {
      final ImportPreview preview = parser.parse(
        '{"title":"T","questions":[$legacyQuestion]}',
      );
      expect(preview.hasFatal, isTrue);
      expect(hasIssue(preview, ImportIssueCode.formatId), isTrue);
      final ImportIssue issue = preview.issues
          .firstWhere((ImportIssue i) => i.code == ImportIssueCode.formatId);
      expect(issue.detail, contains('missing format'));
    });

    test('KQ2 fields without f are rejected', () {
      final ImportPreview preview = parser.parse(
        '{"n":"T","l":"en","q":[$kq2Question]}',
      );
      expect(preview.hasFatal, isTrue);
      expect(hasIssue(preview, ImportIssueCode.formatId), isTrue);
    });
  });

  group('KQ2 validation', () {
    String wrap(String questions) =>
        '{"f":"KQ2","n":"T","l":"en","q":[$questions]}';

    test('empty input and invalid syntax are fatal', () {
      final ImportPreview empty = parser.parse('   ');
      expect(empty.hasFatal, isTrue);
      expect(hasIssue(empty, ImportIssueCode.emptyInput), isTrue);

      final ImportPreview syntax = parser.parse('{ not json ');
      expect(syntax.hasFatal, isTrue);
      expect(hasIssue(syntax, ImportIssueCode.syntax), isTrue);

      final ImportPreview array = parser.parse('[]');
      expect(array.hasFatal, isTrue);
      expect(hasIssue(array, ImportIssueCode.notAnObject), isTrue);
    });

    test('wrong or missing format identifier is fatal', () {
      final ImportPreview missing = parser.parse(
        '{"n":"T","l":"en","q":[]}',
      );
      expect(missing.hasFatal, isTrue);
      expect(hasIssue(missing, ImportIssueCode.formatId), isTrue);

      final ImportPreview wrong = parser.parse(
        '{"f":"KQ1","n":"T","l":"en","q":[]}',
      );
      expect(wrong.hasFatal, isTrue);
      expect(hasIssue(wrong, ImportIssueCode.formatId), isTrue);

      expect(AppConstants.importProtocolIdKq2, 'KQ2');
      expect(AppConstants.importProtocolId, 'KHIARATI_MCQ_V1');
    });

    test('missing bank name and empty question list are fatal', () {
      final ImportPreview noName = parser.parse(
        '{"f":"KQ2","l":"en","q":[{"i":"1","t":"Q","o":["a","b"],"a":"a","e":"x"}]}',
      );
      expect(noName.hasFatal, isTrue);
      expect(hasIssue(noName, ImportIssueCode.missingTitle), isTrue);

      final ImportPreview noQuestions = parser.parse(
        '{"f":"KQ2","n":"T","l":"en","q":[]}',
      );
      expect(noQuestions.hasFatal, isTrue);
      expect(hasIssue(noQuestions, ImportIssueCode.noQuestions), isTrue);
    });

    test('duplicate ids are reported and the first is kept', () {
      final ImportPreview preview = parser.parse(
        wrap(
          '{"i":"dup","t":"A?","o":["1","2"],"a":"1","e":"e1"},'
          '{"i":"dup","t":"B?","o":["1","2"],"a":"2","e":"e2"}',
        ),
      );
      expect(preview.canImport, isTrue);
      expect(preview.validCount, 1);
      expect(preview.duplicateCount, 1);
      expect(preview.duplicateIds, contains('dup'));
      expect(preview.validQuestions.single.text, 'A?');
      expect(hasIssue(preview, ImportIssueCode.duplicateId), isTrue);
    });

    test('missing id and missing question text are rejected', () {
      final ImportPreview noId = parser.parse(
        wrap('{"t":"No id","o":["1","2"],"a":"1","e":"e"}'),
      );
      expect(noId.validCount, 0);
      expect(hasIssue(noId, ImportIssueCode.missingQuestionId), isTrue);

      final ImportPreview noText = parser.parse(
        wrap('{"i":"x","t":"   ","o":["1","2"],"a":"1","e":"e"}'),
      );
      expect(noText.validCount, 0);
      expect(hasIssue(noText, ImportIssueCode.missingQuestionText), isTrue);
    });

    test('fewer than two options and empty options are rejected', () {
      final ImportPreview one = parser.parse(
        wrap('{"i":"x","t":"Q","o":["only"],"a":"only","e":"e"}'),
      );
      expect(one.validCount, 0);
      expect(hasIssue(one, ImportIssueCode.tooFewOptions), isTrue);

      final ImportPreview empty = parser.parse(
        wrap('{"i":"x","t":"Q","o":["a","  "],"a":"a","e":"e"}'),
      );
      expect(empty.validCount, 0);
      expect(hasIssue(empty, ImportIssueCode.emptyOption), isTrue);
    });

    test('duplicate answer choices are rejected', () {
      final ImportPreview preview = parser.parse(
        wrap('{"i":"x","t":"Q","o":["a","a","b"],"a":"a","e":"e"}'),
      );
      expect(preview.validCount, 0);
      expect(hasIssue(preview, ImportIssueCode.duplicateOption), isTrue);
      expect(preview.issues.first.detail, 'a');
    });

    test('the correct answer must match an option exactly', () {
      final ImportPreview mismatch = parser.parse(
        wrap('{"i":"x","t":"Q","o":["Heart","Liver"],"a":"heart","e":"e"}'),
      );
      expect(mismatch.validCount, 0);
      expect(hasIssue(mismatch, ImportIssueCode.badCorrectAnswer), isTrue);

      final ImportPreview index = parser.parse(
        wrap('{"i":"x","t":"Q","o":["Heart","Liver"],"a":1,"e":"e"}'),
      );
      expect(index.validCount, 0);
      expect(hasIssue(index, ImportIssueCode.badCorrectAnswer), isTrue);

      final ImportPreview missing = parser.parse(
        wrap('{"i":"x","t":"Q","o":["Heart","Liver"],"e":"e"}'),
      );
      expect(missing.validCount, 0);
      expect(hasIssue(missing, ImportIssueCode.badCorrectAnswer), isTrue);
    });

    test('every KQ2 question requires a non-empty explanation', () {
      final ImportPreview missing = parser.parse(
        wrap('{"i":"x","t":"Q","o":["a","b"],"a":"a"}'),
      );
      expect(missing.validCount, 0);
      expect(hasIssue(missing, ImportIssueCode.missingExplanation), isTrue);

      final ImportPreview blank = parser.parse(
        wrap('{"i":"x","t":"Q","o":["a","b"],"a":"a","e":"   "}'),
      );
      expect(blank.validCount, 0);
      expect(hasIssue(blank, ImportIssueCode.missingExplanation), isTrue);
    });

    test('invalid questions are reported with their index and id, not dropped',
        () {
      final ImportPreview preview = parser.parse(
        wrap(
          '{"i":"ok","t":"Q","o":["1","2"],"a":"1","e":"because"},'
          '{"i":"bad","t":"Q","o":["1","2"],"a":"3","e":"because"}',
        ),
      );
      expect(preview.validCount, 1);
      expect(preview.invalidCount, 1);
      final ImportIssue issue = preview.issues.firstWhere(
        (ImportIssue i) => i.code == ImportIssueCode.badCorrectAnswer,
      );
      expect(issue.questionIndex, 2);
      expect(issue.questionId, 'bad');
      expect(issue.isError, isTrue);
    });

    test('a question that is not an object is reported', () {
      final ImportPreview preview = parser.parse(wrap('"not an object"'));
      expect(preview.validCount, 0);
      expect(hasIssue(preview, ImportIssueCode.questionNotObject), isTrue);
    });
  });

  group('legacy KHIARATI_MCQ_V1 compatibility', () {
    test('parses an English legacy payload', () {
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

    test('parses an Arabic legacy payload and preserves Arabic text', () {
      final ImportPreview preview = parser.parse(fixture('valid_ar.json'));
      expect(preview.canImport, isTrue);
      expect(preview.language, 'ar');
      expect(preview.validCount, 2);
      expect(preview.validQuestions.first.text, contains('المبتدأ'));
      expect(preview.validQuestions.first.options.first, 'الطالبُ');
    });

    test('parses a mixed-language legacy payload', () {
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

    test('supports a two-option question and defaults missing language to en',
        () {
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
      expect(preview.language, 'en');
      expect(preview.validQuestions.first.options.length, 2);
    });

    test('rejects unsupported or non-string legacy languages', () {
      for (final Object? language in <Object?>['fr', 'ar-EG', '', 42, true]) {
        final String raw = jsonEncode(<String, Object?>{
          'format': 'KHIARATI_MCQ_V1',
          'title': 'T',
          'language': language,
          'questions': <Map<String, Object?>>[
            <String, Object?>{
              'id': '1',
              'question': 'Q',
              'options': <String>['a', 'b'],
              'correctAnswerIndex': 0,
            },
          ],
        });
        final ImportPreview preview = parser.parse(raw);
        expect(preview.hasFatal, isTrue, reason: '$language');
        expect(hasIssue(preview, ImportIssueCode.unsupportedLanguage), isTrue,
            reason: '$language');
      }
    });

    test('rejects duplicate options in legacy questions', () {
      final ImportPreview preview = parser.parse('''
      {
        "format": "KHIARATI_MCQ_V1",
        "title": "T",
        "questions": [
          {"id": "x", "question": "Q", "options": ["a", "a", "b"], "correctAnswerIndex": 0}
        ]
      }
      ''');
      expect(preview.validCount, 0);
      expect(hasIssue(preview, ImportIssueCode.duplicateOption), isTrue);
    });

    test('rejects non-string legacy description as a fatal invalid field', () {
      final ImportPreview preview = parser.parse('''
      {
        "format": "KHIARATI_MCQ_V1",
        "title": "T",
        "description": 123,
        "questions": [
          {"id": "x", "question": "Q", "options": ["a", "b"], "correctAnswerIndex": 0}
        ]
      }
      ''');
      expect(preview.hasFatal, isTrue);
      final ImportIssue issue = preview.issues.firstWhere(
          (ImportIssue i) => i.code == ImportIssueCode.invalidField);
      expect(issue.detail, 'description');
    });

    test('rejects invalid optional field types in legacy questions', () {
      for (final MapEntry<String, Object> entry in <String, Object>{
        'explanation': 123,
        'topic': <String>['topic'],
        'difficulty': 5,
      }.entries) {
        final String raw = jsonEncode(<String, Object?>{
          'format': 'KHIARATI_MCQ_V1',
          'title': 'T',
          'questions': <Map<String, Object?>>[
            <String, Object?>{
              'id': 'bad',
              'question': 'Q',
              'options': <String>['a', 'b'],
              'correctAnswerIndex': 0,
              entry.key: entry.value,
            },
          ],
        });
        final ImportPreview preview = parser.parse(raw);
        expect(preview.validCount, 0, reason: entry.key);
        expect(hasIssue(preview, ImportIssueCode.invalidField), isTrue,
            reason: entry.key);
        final ImportIssue issue = preview.issues.firstWhere(
            (ImportIssue i) => i.code == ImportIssueCode.invalidField);
        expect(issue.detail, entry.key);
      }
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

    test('wrong protocol id, missing title and no questions are fatal', () {
      final ImportPreview wrong = parser.parse(
        '{"format": "SOME_OTHER_FORMAT", "title": "x", "questions": []}',
      );
      expect(wrong.hasFatal, isTrue);
      expect(hasIssue(wrong, ImportIssueCode.formatId), isTrue);

      final ImportPreview noTitle = parser.parse(
        '{"format": "KHIARATI_MCQ_V1", "questions": []}',
      );
      expect(noTitle.hasFatal, isTrue);
      expect(hasIssue(noTitle, ImportIssueCode.missingTitle), isTrue);

      final ImportPreview noQuestions = parser.parse(
        '{"format": "KHIARATI_MCQ_V1", "title": "x", "questions": []}',
      );
      expect(noQuestions.hasFatal, isTrue);
      expect(hasIssue(noQuestions, ImportIssueCode.noQuestions), isTrue);
    });

    test('legacy duplicate ids, missing ids and bad answers are reported', () {
      final ImportPreview duplicate = parser.parse('''
      {
        "format": "KHIARATI_MCQ_V1",
        "title": "T",
        "questions": [
          {"id": "dup", "question": "A?", "options": ["1", "2"], "correctAnswerIndex": 0},
          {"id": "dup", "question": "B?", "options": ["1", "2"], "correctAnswerIndex": 1}
        ]
      }
      ''');
      expect(duplicate.validCount, 1);
      expect(duplicate.duplicateCount, 1);
      expect(hasIssue(duplicate, ImportIssueCode.duplicateId), isTrue);

      final ImportPreview missingId = parser.parse('''
      {
        "format": "KHIARATI_MCQ_V1",
        "title": "T",
        "questions": [
          {"question": "No id", "options": ["1", "2"], "correctAnswerIndex": 0}
        ]
      }
      ''');
      expect(missingId.validCount, 0);
      expect(hasIssue(missingId, ImportIssueCode.missingQuestionId), isTrue);

      final ImportPreview outOfRange = parser.parse('''
      {
        "format": "KHIARATI_MCQ_V1",
        "title": "T",
        "questions": [
          {"id": "x", "question": "Q", "options": ["1", "2", "3"], "correctAnswerIndex": 5}
        ]
      }
      ''');
      expect(outOfRange.validCount, 0);
      expect(hasIssue(outOfRange, ImportIssueCode.badCorrectIndex), isTrue);
    });

    test('legacy unknown difficulty is a warning, not an error', () {
      final ImportPreview preview = parser.parse('''
      {
        "format": "KHIARATI_MCQ_V1",
        "title": "T",
        "questions": [
          {"id": "x", "question": "Q", "options": ["1", "2"], "correctAnswerIndex": 0, "difficulty": "insane"}
        ]
      }
      ''');
      expect(preview.canImport, isTrue);
      expect(preview.warningCount, 1);
      expect(hasIssue(preview, ImportIssueCode.badDifficulty), isTrue);
      expect(
        preview.validQuestions.first.difficulty,
        QuestionDifficulty.unspecified,
      );
    });

    test('legacy invalidCount counts rejected questions', () {
      final ImportPreview preview = parser.parse('''
      {
        "format": "KHIARATI_MCQ_V1",
        "title": "T",
        "questions": [
          {"id": "ok", "question": "Q", "options": ["1", "2"], "correctAnswerIndex": 0},
          {"id": "bad", "question": "Q", "options": ["1"], "correctAnswerIndex": 0}
        ]
      }
      ''');
      expect(preview.validCount, 1);
      expect(preview.invalidCount, 1);
      expect(hasIssue(preview, ImportIssueCode.tooFewOptions), isTrue);
    });
  });

  group('TASK 06 validation hardening', () {
    test('duplicate ids include detail and normalize surrounding whitespace',
        () {
      final ImportPreview preview = parser.parse(
        '{"f":"KQ2","n":"T","l":"en","q":['
        '{"i":" q1 ","t":"First?","o":["a","b"],"a":"a","e":"why"},'
        '{"i":"q1","t":"Second?","o":["a","b"],"a":"a","e":"why"}]}',
      );
      expect(preview.validCount, 1);
      expect(preview.duplicateCount, 1);
      expect(preview.validQuestions.single.externalId, 'q1');
      final ImportIssue duplicate = preview.issues.firstWhere(
          (ImportIssue issue) => issue.code == ImportIssueCode.duplicateId);
      expect(duplicate.detail, 'q1');
      expect(duplicate.questionId, 'q1');
      expect(duplicate.questionIndex, 2);
    });

    test('legacy duplicate ids include detail and normalize whitespace', () {
      final ImportPreview preview = parser.parse('''
      {
        "format": "KHIARATI_MCQ_V1",
        "title": "T",
        "questions": [
          {"id": " x ", "question": "A?", "options": ["1", "2"], "correctAnswerIndex": 0},
          {"id": "x", "question": "B?", "options": ["1", "2"], "correctAnswerIndex": 1}
        ]
      }
      ''');
      expect(preview.validCount, 1);
      expect(preview.validQuestions.single.externalId, 'x');
      final ImportIssue duplicate = preview.issues.firstWhere(
          (ImportIssue issue) => issue.code == ImportIssueCode.duplicateId);
      expect(duplicate.detail, 'x');
      expect(duplicate.questionId, 'x');
    });

    test('invalid first occurrence does not reserve duplicate id', () {
      final ImportPreview preview = parser.parse(
        '{"f":"KQ2","n":"T","l":"en","q":['
        '{"i":"dup","t":"Invalid?","o":["a","b"],"a":"wrong","e":"why"},'
        '{"i":"dup","t":"Valid?","o":["a","b"],"a":"a","e":"why"}]}',
      );
      expect(preview.validCount, 1);
      expect(preview.duplicateCount, 0);
      expect(preview.validQuestions.single.text, 'Valid?');
      expect(hasIssue(preview, ImportIssueCode.badCorrectAnswer), isTrue);
      expect(hasIssue(preview, ImportIssueCode.duplicateId), isFalse);
    });

    test('legacy invalid first occurrence does not reserve duplicate id', () {
      final ImportPreview preview = parser.parse('''
      {
        "format": "KHIARATI_MCQ_V1",
        "title": "T",
        "questions": [
          {"id": "dup", "question": "Invalid?", "options": ["1", "2"], "correctAnswerIndex": 9},
          {"id": "dup", "question": "Valid?", "options": ["1", "2"], "correctAnswerIndex": 0}
        ]
      }
      ''');
      expect(preview.validCount, 1);
      expect(preview.duplicateCount, 0);
      expect(preview.validQuestions.single.text, 'Valid?');
      expect(hasIssue(preview, ImportIssueCode.badCorrectIndex), isTrue);
      expect(hasIssue(preview, ImportIssueCode.duplicateId), isFalse);
    });

    test('unknown difficulty warning is not emitted for rejected questions',
        () {
      final ImportPreview preview = parser.parse('''
      {
        "format": "KHIARATI_MCQ_V1",
        "title": "T",
        "questions": [
          {"id": "bad", "question": "   ", "options": ["1", "2"], "correctAnswerIndex": 0, "difficulty": "insane"}
        ]
      }
      ''');
      expect(preview.validCount, 0);
      expect(preview.warningCount, 0);
      expect(hasIssue(preview, ImportIssueCode.badDifficulty), isFalse);
      expect(hasIssue(preview, ImportIssueCode.missingQuestionText), isTrue);
    });

    test('rejects strict wrong field types and conflicting legacy answers', () {
      final ImportPreview badTitle =
          parser.parse('{"f":"KQ2","n":123,"l":"en","q":[]}');
      expect(badTitle.hasFatal, isTrue);
      expect(
        badTitle.issues.single.code,
        ImportIssueCode.invalidField,
      );
      expect(badTitle.issues.single.detail, 'n');

      final ImportPreview badFields = parser.parse(
        '{"f":"KQ2","n":"T","l":"en","q":['
        '{"i":"1","t":123,"o":"ab","a":"a","e":123}]}',
      );
      expect(badFields.validCount, 0);
      expect(
        badFields.issues
            .where((ImportIssue issue) =>
                issue.code == ImportIssueCode.invalidField)
            .map((ImportIssue issue) => issue.detail),
        containsAll(<String>['t', 'o', 'e']),
      );

      final ImportPreview conflicting = parser.parse('''
      {
        "format": "KHIARATI_MCQ_V1",
        "title": "T",
        "questions": [
          {"id": "x", "question": "Q", "options": ["A", "B"], "correctAnswerIndex": 0, "correctAnswer": "B"}
        ]
      }
      ''');
      expect(conflicting.validCount, 0);
      expect(hasIssue(conflicting, ImportIssueCode.badCorrectAnswer), isTrue);

      final ImportPreview badIndexType = parser.parse('''
      {
        "format": "KHIARATI_MCQ_V1",
        "title": "T",
        "questions": [
          {"id": "x", "question": "Q", "options": ["A", "B"], "correctAnswerIndex": "0", "correctAnswer": "A"}
        ]
      }
      ''');
      expect(badIndexType.validCount, 0);
      final ImportIssue invalid = badIndexType.issues.firstWhere(
          (ImportIssue issue) => issue.code == ImportIssueCode.invalidField);
      expect(invalid.detail, 'correctAnswerIndex');
    });

    test('enforces payload, question-count and field limits', () {
      final ImportPreview payload = parser.parse(
        'a' * (ImportLimits.maxPayloadCharacters + 1),
      );
      expect(payload.hasFatal, isTrue);
      expect(hasIssue(payload, ImportIssueCode.limitExceeded), isTrue);
      expect(payload.issues.single.detail, 'payload too large');

      final List<Map<String, Object?>> tooMany =
          List<Map<String, Object?>>.generate(
        ImportLimits.maxQuestions + 1,
        (int i) => <String, Object?>{
          'i': '$i',
          't': 'Q',
          'o': <String>['a', 'b'],
          'a': 'a',
          'e': 'why',
        },
      );
      final ImportPreview count = parser.parse(jsonEncode(<String, Object?>{
        'f': 'KQ2',
        'n': 'T',
        'l': 'en',
        'q': tooMany,
      }));
      expect(count.hasFatal, isTrue);
      expect(hasIssue(count, ImportIssueCode.limitExceeded), isTrue);

      final ImportPreview field = parser.parse(jsonEncode(<String, Object?>{
        'f': 'KQ2',
        'n': 'T',
        'l': 'en',
        'q': <Map<String, Object?>>[
          <String, Object?>{
            'i': '1',
            't': 'x' * (ImportLimits.maxQuestionTextLength + 1),
            'o': <String>['a', 'b'],
            'a': 'a',
            'e': 'why',
          },
        ],
      }));
      expect(field.validCount, 0);
      final ImportIssue limit = field.issues.firstWhere(
          (ImportIssue issue) => issue.code == ImportIssueCode.limitExceeded);
      expect(limit.detail, 'question text too long');
    });
  });
}
