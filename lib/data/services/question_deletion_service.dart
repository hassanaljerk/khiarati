import 'dart:convert';

import '../../domain/entities/question.dart';
import '../repositories/bank_repository.dart';
import '../repositories/question_repository.dart';

/// Preview of a JSON-based question deletion. Nothing is deleted until
/// [QuestionDeletionService.commit] is called after explicit confirmation.
class DeletionPreview {
  const DeletionPreview({
    required this.bankId,
    required this.bankTitle,
    required this.found,
    required this.unknownIds,
    required this.wrongSubjectIds,
    required this.duplicateIds,
    required this.invalidEntries,
    this.errorCode,
  });

  final int? bankId;
  final String bankTitle;
  final List<Question> found;
  final List<String> unknownIds;

  /// Identifiers that exist only in a different subject and are never deleted.
  final List<String> wrongSubjectIds;
  final List<String> duplicateIds;
  final List<String> invalidEntries;

  /// syntax | format | bank
  final String? errorCode;

  bool get canDelete => errorCode == null && found.isNotEmpty;
}

class QuestionDeletionService {
  QuestionDeletionService(this._banks, this._questions);

  final BankRepository _banks;
  final QuestionRepository _questions;

  static const String formatId = 'KHIARATI_DELETE_V1';

  Future<DeletionPreview> preview({
    required int? bankId,
    required String raw,
  }) async {
    if (bankId == null) {
      return const DeletionPreview(
        bankId: null,
        bankTitle: '',
        found: <Question>[],
        unknownIds: <String>[],
        wrongSubjectIds: <String>[],
        duplicateIds: <String>[],
        invalidEntries: <String>[],
        errorCode: 'bank',
      );
    }
    final String bankTitle = (await _banks.getById(bankId))?.title ?? '';
    final Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException {
      return DeletionPreview(
        bankId: bankId,
        bankTitle: bankTitle,
        found: const <Question>[],
        unknownIds: const <String>[],
        wrongSubjectIds: const <String>[],
        duplicateIds: const <String>[],
        invalidEntries: const <String>[],
        errorCode: 'syntax',
      );
    }
    if (decoded is! Map) {
      return DeletionPreview(
        bankId: bankId,
        bankTitle: bankTitle,
        found: const <Question>[],
        unknownIds: const <String>[],
        wrongSubjectIds: const <String>[],
        duplicateIds: const <String>[],
        invalidEntries: const <String>[],
        errorCode: 'format',
      );
    }
    final Map<String, Object?> root = decoded.map(
      (Object? key, Object? value) => MapEntry<String, Object?>('$key', value),
    );
    if (root['format'] != formatId || root['questionIds'] is! List) {
      return DeletionPreview(
        bankId: bankId,
        bankTitle: bankTitle,
        found: const <Question>[],
        unknownIds: const <String>[],
        wrongSubjectIds: const <String>[],
        duplicateIds: const <String>[],
        invalidEntries: const <String>[],
        errorCode: 'format',
      );
    }
    final List<String> requested = <String>[];
    final List<String> invalid = <String>[];
    final List<String> duplicates = <String>[];
    final Set<String> seen = <String>{};
    for (final Object? entry in root['questionIds']! as List<Object?>) {
      String? id;
      if (entry is String) {
        id = entry.trim();
      } else if (entry is int) {
        id = '$entry';
      }
      if (id == null || id.isEmpty) {
        invalid.add('$entry');
        continue;
      }
      if (!seen.add(id)) {
        duplicates.add(id);
        continue;
      }
      requested.add(id);
    }

    final List<Question> bankQuestions = await _questions.getByBank(bankId);
    final Map<String, Question> byExternalId = <String, Question>{
      for (final Question q in bankQuestions) q.externalId: q,
    };
    final List<Question> found = <Question>[];
    final List<String> unknown = <String>[];
    for (final String id in requested) {
      final Question? match = byExternalId[id];
      if (match != null) {
        found.add(match);
      } else {
        unknown.add(id);
      }
    }
    final Set<String> inOther =
        await _questions.externalIdsInOtherBanks(requested, bankId);
    final List<String> wrongSubject = <String>[
      for (final String id in unknown)
        if (inOther.contains(id)) id,
    ];
    final List<String> trulyUnknown = <String>[
      for (final String id in unknown)
        if (!inOther.contains(id)) id,
    ];
    return DeletionPreview(
      bankId: bankId,
      bankTitle: bankTitle,
      found: found,
      unknownIds: trulyUnknown,
      wrongSubjectIds: wrongSubject,
      duplicateIds: duplicates,
      invalidEntries: invalid,
    );
  }

  /// Soft-deletes only the matched questions in the selected subject. Their
  /// ids, statistics, attempts and references remain stored for history.
  Future<int> commit(DeletionPreview preview) async {
    final int? bankId = preview.bankId;
    if (bankId == null || !preview.canDelete) return 0;
    final List<int> ids = <int>[
      for (final Question q in preview.found)
        if (q.id != null) q.id!,
    ];
    return _questions.softDeleteInBank(bankId, ids);
  }
}

/// Shared format identifier helper for documentation/tests.
const String jsonDeleteFormatId = QuestionDeletionService.formatId;
