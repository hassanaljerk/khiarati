import 'package:sqflite/sqflite.dart';

import '../../core/constants/app_constants.dart';
import '../../domain/entities/flashcard.dart';
import '../database/app_database.dart';

/// Custom flashcards and their review stats. Stats are kept per card so
/// identity and progress survive edits, restarts and backups.
class FlashcardRepository {
  FlashcardRepository(this._appDatabase);

  final AppDatabase _appDatabase;

  Database get _db => _appDatabase.db;

  Future<List<FlashcardView>> allForBank(int bankId) async {
    final List<Map<String, Object?>> rows = await _db.rawQuery(
      '''
      SELECT f.*, b.title AS bank_title, r.known_count, r.unknown_count,
             r.consecutive_known, r.is_mastered, r.last_reviewed_at
      FROM flashcards f
      JOIN banks b ON b.id = f.bank_id
      LEFT JOIN flashcard_reviews r ON r.flashcard_id = f.id
      WHERE f.bank_id = ?
      ORDER BY COALESCE(r.unknown_count, 0) DESC, f.id ASC
    ''',
      <Object?>[bankId],
    );
    return rows.map(_viewFromRow).toList(growable: false);
  }

  Future<List<FlashcardView>> allCards() async {
    final List<Map<String, Object?>> rows = await _db.rawQuery(
      '''
      SELECT f.*, b.title AS bank_title, r.known_count, r.unknown_count,
             r.consecutive_known, r.is_mastered, r.last_reviewed_at
      FROM flashcards f
      JOIN banks b ON b.id = f.bank_id
      LEFT JOIN flashcard_reviews r ON r.flashcard_id = f.id
      ORDER BY COALESCE(r.unknown_count, 0) DESC, f.id ASC
    ''',
    );
    return rows.map(_viewFromRow).toList(growable: false);
  }

  Future<int> createCard(Flashcard card, {DateTime? now}) async {
    final DateTime stamp = now ?? DateTime.now();
    return _db.insert('flashcards', <String, Object?>{
      'bank_id': card.bankId,
      'lecture_id': card.lectureId,
      'front': card.front.trim(),
      'back': card.back.trim(),
      'explanation': card.explanation.trim(),
      'created_at': stamp.millisecondsSinceEpoch,
      'updated_at': stamp.millisecondsSinceEpoch,
    });
  }

  /// Inserts several cards atomically inside the provided transaction.
  Future<void> insertCards(
    List<Flashcard> cards, {
    DatabaseExecutor? executor,
    DateTime? now,
  }) async {
    if (cards.isEmpty) return;
    final DateTime stamp = now ?? DateTime.now();
    Future<void> run(DatabaseExecutor ex) async {
      for (final Flashcard card in cards) {
        await ex.insert('flashcards', <String, Object?>{
          'bank_id': card.bankId,
          'lecture_id': card.lectureId,
          'front': card.front.trim(),
          'back': card.back.trim(),
          'explanation': card.explanation.trim(),
          'created_at': stamp.millisecondsSinceEpoch,
          'updated_at': stamp.millisecondsSinceEpoch,
        });
      }
    }

    if (executor != null) {
      await run(executor);
      return;
    }
    await _db.transaction<void>((Transaction txn) => run(txn));
  }

  Future<void> updateCard(
    int id, {
    required String front,
    required String back,
    String explanation = '',
    DateTime? now,
  }) async {
    await _db.update(
      'flashcards',
      <String, Object?>{
        'front': front.trim(),
        'back': back.trim(),
        'explanation': explanation.trim(),
        'updated_at': (now ?? DateTime.now()).millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
  }

  /// Deleting a card cascades only its own review stats.
  Future<void> deleteCard(int id) async {
    await _db.delete('flashcards', where: 'id = ?', whereArgs: <Object?>[id]);
  }

  /// Records a "knew it" / "didn't know" review atomically and returns the
  /// updated stats. [masteryThreshold] matches the learning engine default.
  Future<FlashcardReviewStats> recordReview(
    int flashcardId, {
    required bool known,
    DateTime? now,
    int masteryThreshold = AppConstants.defaultMasteryThreshold,
  }) {
    final DateTime stamp = now ?? DateTime.now();
    return _db.transaction<FlashcardReviewStats>((Transaction txn) async {
      final List<Map<String, Object?>> rows = await txn.query(
        'flashcard_reviews',
        where: 'flashcard_id = ?',
        whereArgs: <Object?>[flashcardId],
        limit: 1,
      );
      FlashcardReviewStats current = FlashcardReviewStats(
        flashcardId: flashcardId,
      );
      if (rows.isNotEmpty) {
        final Map<String, Object?> row = rows.first;
        current = FlashcardReviewStats(
          flashcardId: flashcardId,
          knownCount: (row['known_count'] as int?) ?? 0,
          unknownCount: (row['unknown_count'] as int?) ?? 0,
          consecutiveKnown: (row['consecutive_known'] as int?) ?? 0,
          isMastered: ((row['is_mastered'] as int?) ?? 0) == 1,
          lastReviewedAt: _date(row['last_reviewed_at']),
        );
      }
      final int threshold =
          AppConstants.normalizeMasteryThreshold(masteryThreshold);
      final int consecutive = known ? current.consecutiveKnown + 1 : 0;
      final FlashcardReviewStats updated = FlashcardReviewStats(
        flashcardId: flashcardId,
        knownCount: current.knownCount + (known ? 1 : 0),
        unknownCount: current.unknownCount + (known ? 0 : 1),
        consecutiveKnown: consecutive,
        isMastered:
            known ? (current.isMastered || consecutive >= threshold) : false,
        lastReviewedAt: stamp,
      );
      await txn.insert(
        'flashcard_reviews',
        <String, Object?>{
          'flashcard_id': flashcardId,
          'known_count': updated.knownCount,
          'unknown_count': updated.unknownCount,
          'consecutive_known': updated.consecutiveKnown,
          'is_mastered': updated.isMastered ? 1 : 0,
          'last_reviewed_at': stamp.millisecondsSinceEpoch,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      return updated;
    });
  }

  FlashcardView _viewFromRow(Map<String, Object?> row) {
    final int id = row['id'] as int;
    final Flashcard card = Flashcard(
      id: id,
      bankId: row['bank_id'] as int,
      lectureId: row['lecture_id'] as int?,
      front: (row['front'] as String?) ?? '',
      back: (row['back'] as String?) ?? '',
      explanation: (row['explanation'] as String?) ?? '',
      createdAt: _date(row['created_at']),
      updatedAt: _date(row['updated_at']),
    );
    final FlashcardReviewStats? stats = row['known_count'] == null &&
            row['unknown_count'] == null &&
            row['last_reviewed_at'] == null
        ? null
        : FlashcardReviewStats(
            flashcardId: id,
            knownCount: (row['known_count'] as int?) ?? 0,
            unknownCount: (row['unknown_count'] as int?) ?? 0,
            consecutiveKnown: (row['consecutive_known'] as int?) ?? 0,
            isMastered: ((row['is_mastered'] as int?) ?? 0) == 1,
            lastReviewedAt: _date(row['last_reviewed_at']),
          );
    return FlashcardView(
      flashcard: card,
      stats: stats,
      bankTitle: (row['bank_title'] as String?) ?? '',
    );
  }

  DateTime? _date(Object? value) {
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    return null;
  }
}
