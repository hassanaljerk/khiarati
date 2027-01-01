import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/data/database/app_database.dart';
import 'package:khiarati/data/repositories/bank_repository.dart';
import 'package:khiarati/data/repositories/curriculum_repository.dart';
import 'package:khiarati/data/repositories/learning_repository.dart';
import 'package:khiarati/data/repositories/question_repository.dart';
import 'package:khiarati/data/repositories/term_repository.dart';
import 'package:khiarati/data/services/bank_transfer_service.dart';
import 'package:khiarati/data/services/question_deletion_service.dart';
import 'package:khiarati/domain/entities/ai_question_type.dart';
import 'package:khiarati/domain/entities/curriculum.dart';
import 'package:khiarati/domain/entities/question.dart';
import 'package:khiarati/domain/entities/question_bank.dart';
import 'package:khiarati/domain/entities/question_type.dart';
import 'package:khiarati/domain/entities/term.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late Directory dir;
  late AppDatabase database;
  late BankRepository banks;
  late QuestionRepository questions;
  late LearningRepository learning;
  late CurriculumRepository curriculum;
  late TermRepository terms;
  late QuestionDeletionService deletion;
  late BankTransferService transfer;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('khiarati_json');
    database = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: p.join(dir.path, 'json.db'),
    );
    banks = BankRepository(database);
    questions = QuestionRepository(database);
    learning = LearningRepository(database);
    curriculum = CurriculumRepository(database, questions, learning);
    terms = TermRepository(database);
    deletion = QuestionDeletionService(banks, questions);
    transfer = BankTransferService(
      banks: banks,
      questions: questions,
      curriculum: curriculum,
      terms: terms,
    );
  });

  tearDown(() async {
    await database.close();
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  Future<int> addQuestion(
    int bankId,
    String externalId, {
    String? text,
    int? lectureId,
    QuestionType type = QuestionType.mcq,
  }) {
    return questions.insert(
      Question(
        bankId: bankId,
        externalId: externalId,
        text: text ?? 'Question $externalId',
        options: const <QuestionOption>[
          QuestionOption(position: 0, text: 'A'),
          QuestionOption(position: 1, text: 'B'),
        ],
        correctAnswerIndex: 0,
        explanation: 'Because A.',
        lectureId: lectureId,
        type: type,
      ),
    );
  }

  test('JSON deletion previews and soft-deletes only target subject questions',
      () async {
    final int bankA = await banks.create(const QuestionBank(title: 'A'));
    final int bankB = await banks.create(const QuestionBank(title: 'B'));
    final int q1 = await addQuestion(bankA, 'a1');
    await addQuestion(bankA, 'a2');
    await addQuestion(bankB, 'b1');
    for (int i = 0; i < 2; i++) {
      await learning.recordAnswer(
        questionId: q1,
        selectedIndex: 0,
        correct: true,
        now: DateTime(2026, 1, 1, 10, i),
        masteryThreshold: 2,
      );
    }

    const String payload = '''
{"format":"KHIARATI_DELETE_V1","questionIds":["a1","a2","b1","missing",7,""]}
''';
    final DeletionPreview preview =
        await deletion.preview(bankId: bankA, raw: payload);
    expect(preview.errorCode, isNull);
    expect(preview.found.map((Question q) => q.externalId).toSet(),
        <String>{'a1', 'a2'});
    expect(preview.wrongSubjectIds, <String>['b1']);
    // 7 is a valid id string, unknown in this bank; '' is invalid.
    expect(preview.unknownIds, <String>['missing', '7']);
    expect(preview.invalidEntries, <String>['']);

    final int deleted = await deletion.commit(preview);
    expect(deleted, 2);
    expect(await questions.getByBank(bankA), isEmpty);
    final List<Question> all =
        await questions.getByBank(bankA, includeDeleted: true);
    expect(all.length, 2);
    expect(all.every((Question q) => q.isDeleted), isTrue);
    // History and attempts survive soft deletion.
    final stats = await learning.statsForQuestion(q1);
    expect(stats, isNotNull);
    expect(stats!.isMastered, isTrue);
    expect(stats.totalAttempts, 2);
    expect(await learning.attemptsForQuestion(q1), hasLength(2));
    // The other subject is untouched.
    final List<Question> bankBQuestions = await questions.getByBank(bankB);
    expect(bankBQuestions.single.externalId, 'b1');

    // Malformed / wrong format / missing subject are rejected safely.
    expect((await deletion.preview(bankId: bankA, raw: 'not json')).errorCode,
        'syntax');
    expect(
      (await deletion.preview(
        bankId: bankA,
        raw: '{"format":"OTHER","questionIds":[]}',
      ))
          .errorCode,
      'format',
    );
    expect(
        (await deletion.preview(bankId: null, raw: payload)).errorCode, 'bank');
  });

  test('subject export validates and re-imports preserving relationships',
      () async {
    final int bankId = await banks.create(
      const QuestionBank(title: 'Biology', language: 'en'),
    );
    final int chapterId = await curriculum.createChapter(bankId, 'Cells');
    final int lectureId =
        await curriculum.createLecture(chapterId, 'Cell structure');
    final int q1 = await addQuestion(
      bankId,
      'q1',
      lectureId: lectureId,
    );
    await addQuestion(
      bankId,
      'tf1',
      text: 'Cells have a nucleus.',
      type: QuestionType.trueFalse,
    );
    await terms.createTerm(
      Term(
        bankId: bankId,
        lectureId: lectureId,
        termAr: 'خلية',
        termEn: 'cell',
        note: 'basic unit',
      ),
    );
    expect(q1, isPositive);

    final String exported = await transfer.exportBank(bankId);
    final Map<String, Object?> root =
        (jsonDecode(exported) as Map).cast<String, Object?>();
    expect(root['format'], BankTransferService.formatId);
    expect(jsonEncode(root), isNot(contains('api_key')));
    expect((root['bank'] as Map)['title'], 'Biology');
    expect((root['chapters'] as List).length, 1);
    expect((root['lectures'] as List).length, 1);
    final List<Object?> exportedQuestions = root['questions']! as List<Object?>;
    expect(exportedQuestions.length, 2);
    final Map<String, Object?> tf = (exportedQuestions[1] as Map)
        .map((Object? k, Object? v) => MapEntry<String, Object?>('$k', v));
    expect(tf['type'], 'trueFalse');
    expect((root['terms'] as List).length, 1);

    // Remove the original subject, then import the export as a new subject.
    await banks.delete(bankId);
    final BankImportPreview preview = await transfer.previewImport(exported);
    expect(preview.isValid, isTrue);
    expect(preview.existingBankId, isNull);
    expect(preview.newQuestions, 2);
    expect(preview.newChapters, 1);
    expect(preview.newLectures, 1);
    expect(preview.newTerms, 1);
    final BankImportReport report = await transfer.commitImport(preview);
    expect(report.createdBank, isTrue);
    expect(report.addedQuestions, 2);
    expect(report.addedChapters, 1);
    expect(report.addedLectures, 1);
    expect(report.addedTerms, 1);

    final List<Question> restored = await questions.getByBank(report.bankId);
    expect(restored.length, 2);
    expect(restored.map((Question q) => q.externalId).toSet(),
        <String>{'q1', 'tf1'});
    final Question restoredTf =
        restored.firstWhere((Question q) => q.externalId == 'tf1');
    expect(restoredTf.type, QuestionType.trueFalse);
    final Question restoredQ1 =
        restored.firstWhere((Question q) => q.externalId == 'q1');
    expect(restoredQ1.lectureId, isNotNull);
    final ({int total, Map<int, int> byLecture}) termCounts =
        await terms.termCountsForBank(report.bankId);
    expect(termCounts.total, 1);
    final SubjectCurriculum tree = await curriculum.curriculumForBank(
      report.bankId,
      termCountsByLecture: termCounts.byLecture,
      termCount: termCounts.total,
    );
    expect(tree.chapterCount, 1);
    expect(tree.lectureCount, 1);
    expect(tree.chapters.single.lectures.single.termCount, 1);
    expect((await terms.termsForBank(report.bankId)).single.termAr, 'خلية');

    // Re-importing the identical export is detected: nothing new, no overwrite.
    final BankImportPreview again = await transfer.previewImport(exported);
    expect(again.existingBankId, report.bankId);
    expect(again.newQuestions, 0);
    expect(again.existingQuestions, 2);
    expect(again.conflictQuestions, 0);
    expect(again.canImport, isFalse);

    // A conflicting identifier is reported and skipped, never overwritten.
    final Map<String, Object?> modified =
        jsonDecode(exported) as Map<String, Object?>;
    final List<Object?> modQuestions = modified['questions']! as List<Object?>;
    final Map<String, Object?> first = (modQuestions[0] as Map)
        .map((Object? k, Object? v) => MapEntry<String, Object?>('$k', v));
    first['text'] = 'Changed text?';
    modQuestions[0] = first;
    final BankImportPreview conflictPreview =
        await transfer.previewImport(jsonEncode(modified));
    expect(conflictPreview.conflictQuestions, 1);
    expect(conflictPreview.newQuestions, 0);
    final BankImportReport conflictReport =
        await transfer.commitImport(conflictPreview);
    expect(conflictReport.conflictQuestions, 1);
    final Question kept = (await questions.getByBank(report.bankId))
        .firstWhere((Question q) => q.externalId == 'q1');
    expect(kept.text, 'Question q1');

    // Invalid export structures and entries are rejected safely.
    expect(
      (await transfer.previewImport('nope')).errorCode,
      'syntax',
    );
    expect(
      (await transfer.previewImport('{"format":"OTHER"}')).errorCode,
      'format',
    );
  });

  test('unknown bank language metadata remains exportable and importable',
      () async {
    final int bankId = await banks.create(
      const QuestionBank(title: 'Unknown language', language: 'unknown'),
    );
    await addQuestion(bankId, 'q1');
    final String exported = await transfer.exportBank(bankId);
    final Map<String, Object?> root =
        (jsonDecode(exported) as Map).cast<String, Object?>();
    expect((root['bank'] as Map)['language'], 'unknown');
    final BankImportPreview preview = await transfer.previewImport(exported);
    expect(preview.isValid, isTrue);
    expect(preview.document?.language, 'unknown');
  });

  test('subject import validates version, language, arrays and types',
      () async {
    final int bankId = await banks.create(
      const QuestionBank(title: 'Validation', language: 'en'),
    );
    await addQuestion(bankId, 'q1');
    final String exported = await transfer.exportBank(bankId);
    final Map<String, Object?> root =
        (jsonDecode(exported) as Map).cast<String, Object?>();
    Map<String, Object?> clone() =>
        (jsonDecode(jsonEncode(root)) as Map).cast<String, Object?>();

    expect((await transfer.previewImport(exported)).isValid, isTrue);

    final Map<String, Object?> noVersion = clone()..remove('version');
    expect(
      (await transfer.previewImport(jsonEncode(noVersion))).errorCode,
      'format',
    );
    final Map<String, Object?> wrongVersion = clone()..['version'] = 2;
    expect(
      (await transfer.previewImport(jsonEncode(wrongVersion))).errorCode,
      'format',
    );

    final Map<String, Object?> badLanguage = clone();
    final Map<String, Object?> bank =
        (badLanguage['bank']! as Map).cast<String, Object?>();
    bank['language'] = 'fr';
    expect(
      (await transfer.previewImport(jsonEncode(badLanguage))).errorCode,
      'bank',
    );
    final Map<String, Object?> missingLanguage = clone();
    ((missingLanguage['bank']! as Map).cast<String, Object?>())
        .remove('language');
    expect(
      (await transfer.previewImport(jsonEncode(missingLanguage))).errorCode,
      'bank',
    );

    for (final String field in <String>[
      'chapters',
      'lectures',
      'questions',
      'terms',
    ]) {
      final Map<String, Object?> wrongType = clone()..[field] = 'bad';
      expect(
        (await transfer.previewImport(jsonEncode(wrongType))).errorCode,
        'format',
        reason: field,
      );
      final Map<String, Object?> missing = clone()..remove(field);
      expect(
        (await transfer.previewImport(jsonEncode(missing))).errorCode,
        'format',
        reason: 'missing $field',
      );
    }

    final Map<String, Object?> unknownType = clone();
    final List<Object?> rawQuestions =
        unknownType['questions']! as List<Object?>;
    final Map<String, Object?> question =
        (rawQuestions.first as Map).cast<String, Object?>();
    question['type'] = 'madeUp';
    final BankImportPreview preview =
        await transfer.previewImport(jsonEncode(unknownType));
    expect(preview.isValid, isTrue);
    expect(preview.invalidQuestions, 1);
    expect(preview.document!.questions, isEmpty);
  });

  test(
      'reusable export uses KQ2 for valid MCQ and portable full fields for answer-based banks',
      () async {
    final int mcqBank = await banks.create(
      const QuestionBank(
        title: 'Generated MCQ',
        questionType: AiQuestionType.multipleChoice,
      ),
    );
    await questions.insert(
      const Question(
        bankId: mcqBank,
        externalId: 'g1',
        text: 'Which organelle produces ATP?',
        options: const <QuestionOption>[
          QuestionOption(position: 0, text: 'Nucleus'),
          QuestionOption(position: 1, text: 'Ribosome'),
          QuestionOption(position: 2, text: 'Mitochondrion'),
          QuestionOption(position: 3, text: 'Vacuole'),
        ],
        correctAnswerIndex: 2,
        explanation: 'Mitochondria produce ATP.',
        learningObjective: 'Identify ATP organelle',
      ),
    );
    final String kq2 = await transfer.exportReusableJson(mcqBank);
    final Map<String, Object?> kq2Root =
        (jsonDecode(kq2) as Map).cast<String, Object?>();
    expect(kq2Root['f'], 'KQ2');
    expect((kq2Root['q'] as List).length, 1);

    final int answerBank = await banks.create(
      const QuestionBank(
        title: 'Generated Answers',
        questionType: AiQuestionType.fillBlank,
        language: 'ar',
      ),
    );
    await questions.insert(
      const Question(
        bankId: answerBank,
        externalId: 'a1',
        text: 'ما وحدة الحياة؟',
        options: const <QuestionOption>[],
        correctAnswerIndex: 0,
        answerText: 'الخلية',
        acceptedAnswers: const <String>['خلية'],
        learningObjective: 'تعريف الخلية',
        sourceLanguage: 'ar',
        targetLanguage: 'en',
        explanation: 'الخلية هي الوحدة الأساسية للحياة.',
        type: QuestionType.fillBlank,
      ),
    );
    final String portable = await transfer.exportReusableJson(answerBank);
    final Map<String, Object?> root =
        (jsonDecode(portable) as Map).cast<String, Object?>();
    expect(root['format'], 'KHIARATI_BANK_V1');
    final Map<String, Object?> bank =
        (root['bank']! as Map).cast<String, Object?>();
    expect(bank['questionType'], 'fillBlank');
    final Map<String, Object?> question =
        ((root['questions']! as List).first as Map).cast<String, Object?>();
    expect(question['answerText'], 'الخلية');
    expect(question['acceptedAnswers'], <String>['خلية']);
    expect(question['learningObjective'], 'تعريف الخلية');

    // Clone into a new bank title and verify the portable format round-trips
    // every answer-based field without inventing options.
    final Map<String, Object?> clone =
        (jsonDecode(portable) as Map).cast<String, Object?>();
    ((clone['bank']! as Map).cast<String, Object?>())['title'] =
        'Generated Answers Copy';
    final List<Object?> q = clone['questions']! as List<Object?>;
    ((q.first! as Map).cast<String, Object?>())['externalId'] = 'a-copy';
    final BankImportPreview preview =
        await transfer.previewImport(jsonEncode(clone));
    expect(preview.isValid, isTrue);
    expect(preview.newQuestions, 1);
    final BankImportReport report = await transfer.commitImport(preview);
    final List<Question> stored = await questions.getByBank(report.bankId);
    expect(stored.length, 1);
    expect(stored.single.type, QuestionType.fillBlank);
    expect(stored.single.answerText, 'الخلية');
    expect(stored.single.acceptedAnswers, <String>['خلية']);
    expect(stored.single.learningObjective, 'تعريف الخلية');
  });
}
