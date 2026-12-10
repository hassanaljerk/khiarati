import 'package:sqflite/sqflite.dart';

import '../../domain/entities/question.dart';
import '../../domain/entities/question_bank.dart';
import '../../domain/services/import_models.dart';
import '../database/app_database.dart';
import '../repositories/bank_repository.dart';
import '../repositories/question_repository.dart';

/// Commits a validated [ImportPreview] to the database.
///
/// Duplicate identity is the pair (bank, `externalId`). Policy, chosen to
/// protect the student's history:
///  * A new `externalId` is inserted.
///  * An existing `externalId` with identical content is skipped.
///  * An existing `externalId` whose content changed is updated **in place**;
///    its row id (and therefore all learning history) is preserved. If the
///    question text or the correct answer changed, mastery is revoked but the
///    counts and attempts remain, so the student must earn mastery again.
///  * Questions with the same text but a different `externalId` are kept as
///    distinct questions (the app never guesses that they are duplicates).
///  * Existing questions absent from the new payload are left untouched.
class ImportService {
  ImportService(this._appDatabase, this._banks, this._questions);

  final AppDatabase _appDatabase;
  final BankRepository _banks;
  final QuestionRepository _questions;

  Future<ImportReport> commit(
    ImportPreview preview, {
    int? existingBankId,
    DateTime? now,
  }) async {
    if (!preview.canImport) {
      throw ArgumentError('Cannot import a preview with no valid questions');
    }
    final DateTime stamp = now ?? DateTime.now();

    // Read the existing rows outside the write transaction; the app is
    // single-user, so there is no concurrent writer to race with.
    final Map<String, Question> existing = <String, Question>{};
    if (existingBankId != null) {
      for (final Question question in await _questions.getByBank(
        existingBankId,
      )) {
        existing[question.externalId] = question;
      }
    }

    return _appDatabase.db.transaction<ImportReport>((Transaction txn) async {
      final int bankId =
          existingBankId ??
          await _banks.create(
            QuestionBank(
              title: preview.title,
              description: preview.description,
              language: preview.language,
            ),
            now: stamp,
            executor: txn,
          );
      if (existingBankId != null) {
        await _banks.touch(existingBankId, now: stamp, executor: txn);
      }

      int inserted = 0;
      int updated = 0;
      int skipped = 0;

      for (final ParsedQuestion parsed in preview.validQuestions) {
        final Question incoming = Question(
          bankId: bankId,
          externalId: parsed.externalId,
          text: parsed.text,
          options: <QuestionOption>[
            for (int i = 0; i < parsed.options.length; i++)
              QuestionOption(position: i, text: parsed.options[i]),
          ],
          correctAnswerIndex: parsed.correctAnswerIndex,
          explanation: parsed.explanation,
          topic: parsed.topic,
          difficulty: parsed.difficulty,
        );

        final Question? match = existing[parsed.externalId];
        if (match == null) {
          await _questions.insert(incoming, executor: txn, now: stamp);
          inserted++;
          continue;
        }

        if (_sameContent(match, incoming)) {
          skipped++;
          continue;
        }

        final bool significant = _significantChange(match, incoming);
        await _questions.updateContent(
          incoming.copyWith(id: match.id),
          executor: txn,
          now: stamp,
        );
        if (significant && match.id != null) {
          // Revoke mastery but keep every count and attempt.
          await txn.update(
            'question_stats',
            <String, Object?>{'is_mastered': 0, 'consecutive_correct': 0},
            where: 'question_id = ?',
            whereArgs: <Object?>[match.id],
          );
        }
        updated++;
      }

      return ImportReport(
        bankId: bankId,
        bankTitle: preview.title,
        inserted: inserted,
        updated: updated,
        skipped: skipped,
      );
    });
  }

  bool _sameContent(Question a, Question b) {
    if (a.text != b.text) return false;
    if (a.explanation != b.explanation) return false;
    if (a.topic != b.topic) return false;
    if (a.difficulty != b.difficulty) return false;
    if (a.correctAnswerIndex != b.correctAnswerIndex) return false;
    if (a.options.length != b.options.length) return false;
    for (int i = 0; i < a.options.length; i++) {
      if (a.options[i].text != b.options[i].text) return false;
    }
    return true;
  }

  /// A change to the question wording or to which answer is correct can
  /// invalidate prior mastery. Option reordering with the same correct text is
  /// not, by itself, significant.
  bool _significantChange(Question a, Question b) {
    if (a.text != b.text) return true;
    return a.correctAnswerText != b.correctAnswerText;
  }
}
