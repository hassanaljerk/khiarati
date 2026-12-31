import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/data/database/app_database.dart';
import 'package:khiarati/data/repositories/bank_repository.dart';
import 'package:khiarati/data/repositories/learning_repository.dart';
import 'package:khiarati/data/repositories/question_repository.dart';
import 'package:khiarati/data/repositories/study_group_repository.dart';
import 'package:khiarati/data/services/import_service.dart';
import 'package:khiarati/domain/entities/ai_question_type.dart';
import 'package:khiarati/domain/entities/material.dart';
import 'package:khiarati/domain/entities/question_bank.dart';
import 'package:khiarati/domain/entities/question_type.dart';
import 'package:khiarati/domain/services/import_models.dart';
import 'package:khiarati/domain/services/import_parser.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  const ImportParser parser = ImportParser();
  final String kq2 = jsonEncode(<String, Object?>{
    'f': 'KQ2',
    'n': 'Imported MCQ',
    'l': 'en',
    'q': <Object?>[
      <String, Object?>{
        'i': 'q1',
        't': 'What is the basic unit of life?',
        'o': <String>['Cell', 'Tissue', 'Organ', 'System'],
        'a': 'Cell',
        'e': 'The cell is the basic unit of life.',
      },
    ],
  });

  late Directory dir;
  late AppDatabase database;
  late BankRepository banks;
  late QuestionRepository questions;
  late ImportService importService;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('khiarati_import_types');
    database = await AppDatabase.open(
      factory: databaseFactoryFfiNoIsolate,
      path: p.join(dir.path, 'import_types.db'),
    );
    banks = BankRepository(database);
    questions = QuestionRepository(database);
    final LearningRepository learning = LearningRepository(database);
    importService = ImportService(
      database,
      banks,
      questions,
      StudyGroupRepository(database, learning),
    );
  });

  tearDown(() async {
    await database.close();
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  test('material import requires explicit type and rejects non-MCQ banks',
      () async {
    final int materialId =
        await banks.createMaterial(const StudyMaterial(title: 'Biology'));
    final ImportPreview preview = parser.parse(kq2);
    expect(preview.canImport, isTrue);

    await expectLater(
      importService.commit(preview, materialId: materialId),
      throwsA(isA<ArgumentError>()),
    );
    expect(await banks.overviews(materialId: materialId), isEmpty);

    for (final AiQuestionType type in AiQuestionType.values) {
      if (type == AiQuestionType.multipleChoice) continue;
      await expectLater(
        importService.commit(
          preview,
          materialId: materialId,
          questionType: type,
        ),
        throwsA(isA<ArgumentError>()),
        reason: type.name,
      );
      expect(
        await banks.overviews(materialId: materialId),
        isEmpty,
        reason: '${type.name} must not create a bank',
      );
    }
    await expectLater(
      importService.commit(
        preview,
        materialId: materialId,
        questionType: AiQuestionType.multipleChoice,
        resourceKind: 'flashcards',
      ),
      throwsA(isA<ArgumentError>()),
    );
    await expectLater(
      importService.commit(
        preview,
        materialId: materialId,
        questionType: AiQuestionType.multipleChoice,
        resourceKind: 'invalid',
      ),
      throwsA(isA<ArgumentError>()),
    );
    expect(await banks.overviews(materialId: materialId), isEmpty);
  });

  test('MCQ import into a material retains subject, type and resource kind',
      () async {
    final int biologyId =
        await banks.createMaterial(const StudyMaterial(title: 'Biology'));
    final int chemistryId =
        await banks.createMaterial(const StudyMaterial(title: 'Chemistry'));
    final ImportPreview preview = parser.parse(kq2);

    final ImportReport report = await importService.commit(
      preview,
      materialId: chemistryId,
      questionType: AiQuestionType.multipleChoice,
      resourceKind: 'questions',
    );
    final QuestionBank? bank = await banks.getById(report.bankId);
    expect(bank, isNotNull);
    expect(bank!.materialId, chemistryId);
    expect(bank.materialId, isNot(biologyId));
    expect(bank.questionType, AiQuestionType.multipleChoice);
    expect(bank.resourceKind, 'questions');
    final stored = await questions.getByBank(report.bankId);
    expect(stored, hasLength(1));
    expect(stored.single.type, QuestionType.mcq);
  });

  test('legacy and KQ2 payloads keep creating MCQ banks without material args',
      () async {
    final ImportReport kq2Report =
        await importService.commit(parser.parse(kq2));
    final QuestionBank? kq2Bank = await banks.getById(kq2Report.bankId);
    expect(kq2Bank!.questionType, AiQuestionType.multipleChoice);
    expect(kq2Bank.resourceKind, 'questions');

    final String legacy =
        File('test/fixtures/valid_en.json').readAsStringSync();
    final ImportReport legacyReport =
        await importService.commit(parser.parse(legacy));
    final QuestionBank? legacyBank = await banks.getById(legacyReport.bankId);
    expect(legacyBank!.questionType, AiQuestionType.multipleChoice);
    expect(legacyBank.resourceKind, 'questions');
    expect((await questions.getByBank(legacyReport.bankId)).length, 3);
  });

  test('existing destination must be a matching multiple-choice bank',
      () async {
    final int materialId =
        await banks.createMaterial(const StudyMaterial(title: 'Biology'));
    final int mcqBank = await banks.create(
      QuestionBank(
        title: 'MCQ bank',
        materialId: materialId,
        questionType: AiQuestionType.multipleChoice,
      ),
    );
    final int answerBank = await banks.create(
      QuestionBank(
        title: 'Fill blank bank',
        materialId: materialId,
        questionType: AiQuestionType.fillBlank,
      ),
    );
    final int trueFalseBank = await banks.create(
      QuestionBank(
        title: 'True false bank',
        materialId: materialId,
        questionType: AiQuestionType.trueFalse,
      ),
    );
    final int cardsBank = await banks.create(
      QuestionBank(
        title: 'Cards bank',
        materialId: materialId,
        resourceKind: 'flashcards',
      ),
    );
    final ImportPreview preview = parser.parse(kq2);

    for (final int bankId in <int>[answerBank, trueFalseBank, cardsBank]) {
      await expectLater(
        importService.resolve(preview, existingBankId: bankId),
        throwsA(isA<ArgumentError>()),
        reason: 'resolve bank $bankId',
      );
      await expectLater(
        importService.commit(preview, existingBankId: bankId),
        throwsA(isA<ArgumentError>()),
        reason: 'bank $bankId',
      );
      expect(await questions.getByBank(bankId), isEmpty);
    }
    await expectLater(
      importService.commit(
        preview,
        existingBankId: mcqBank,
        questionType: AiQuestionType.fillBlank,
      ),
      throwsA(isA<ArgumentError>()),
    );
    final int otherMaterial =
        await banks.createMaterial(const StudyMaterial(title: 'Physics'));
    await expectLater(
      importService.commit(
        preview,
        existingBankId: mcqBank,
        materialId: otherMaterial,
      ),
      throwsA(isA<ArgumentError>()),
    );

    final ImportReport report = await importService.commit(
      preview,
      existingBankId: mcqBank,
      questionType: AiQuestionType.multipleChoice,
      resourceKind: 'questions',
    );
    expect(report.bankId, mcqBank);
    expect((await questions.getByBank(mcqBank)).single.type, QuestionType.mcq);
  });
}
