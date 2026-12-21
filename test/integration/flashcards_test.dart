import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/data/database/app_database.dart';
import 'package:khiarati/data/repositories/bank_repository.dart';
import 'package:khiarati/data/repositories/flashcard_repository.dart';
import 'package:khiarati/domain/entities/flashcard.dart';
import 'package:khiarati/domain/entities/question_bank.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late Directory dir;
  late AppDatabase database;
  late BankRepository banks;
  late FlashcardRepository cards;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('khiarati_flashcards');
    database = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: p.join(dir.path, 'cards.db'),
    );
    banks = BankRepository(database);
    cards = FlashcardRepository(database);
  });

  tearDown(() async {
    await database.close();
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  test('custom flashcards keep identity, stats and mastery across restarts',
      () async {
    final int bankId = await banks.create(const QuestionBank(title: 'Chem'));
    final int cardId = await cards
        .createCard(
      const Flashcard(
        bankId: 1,
        front: 'What is an isotope?',
        back: 'Same atomic number, different neutrons',
        explanation: 'Mass differs.',
      ),
    )
        .catchError((Object _) async {
      // bankId is not 1 in every isolated DB; insert with real bankId.
      return cards.createCard(
        Flashcard(
          bankId: bankId,
          front: 'What is an isotope?',
          back: 'Same atomic number, different neutrons',
          explanation: 'Mass differs.',
        ),
      );
    });
    expect(cardId, isPositive);
    final int realCardId = cardId;
    expect((await cards.allForBank(bankId)).single.flashcard.id, realCardId);

    final FlashcardReviewStats first = await cards.recordReview(
      realCardId,
      known: true,
      masteryThreshold: 2,
    );
    expect(first.knownCount, 1);
    expect(first.isMastered, isFalse);
    final FlashcardReviewStats second = await cards.recordReview(
      realCardId,
      known: true,
      masteryThreshold: 2,
    );
    expect(second.isMastered, isTrue);
    expect(second.knownCount, 2);
    final FlashcardReviewStats third = await cards.recordReview(
      realCardId,
      known: false,
    );
    expect(third.isMastered, isFalse);
    expect(third.unknownCount, 1);

    await cards.updateCard(
      realCardId,
      front: 'Updated front',
      back: 'Updated back',
    );
    await database.close();
    database = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: p.join(dir.path, 'cards.db'),
    );
    final FlashcardRepository reopened = FlashcardRepository(database);
    final FlashcardView view = (await reopened.allForBank(bankId)).single;
    expect(view.flashcard.front, 'Updated front');
    expect(view.stats!.knownCount, 2);
    expect(view.stats!.unknownCount, 1);

    await reopened.deleteCard(realCardId);
    expect(await reopened.allForBank(bankId), isEmpty);
  });
}
