import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../domain/entities/ai_generation_operation.dart';
import '../../domain/entities/ai_generation_progress.dart';
import '../../domain/entities/ai_question_type.dart';
import '../../domain/entities/question_difficulty.dart';
import '../database/app_database.dart';

/// Durable storage for AI generation operations. This is what makes the
/// progress screen real (stages/counts come from actual events) and what lets a
/// failed or interrupted operation be resumed without regenerating or deleting
/// questions that were already saved.
class AiGenerationOperationRepository {
  AiGenerationOperationRepository(this._appDatabase);

  final AppDatabase _appDatabase;

  Database get _db => _appDatabase.db;

  Future<void> insert(AiGenerationOperation operation) async {
    await _db.insert(
      'ai_generation_operations',
      _toRow(operation),
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
    await _persistPageProgress(operation);
  }

  Future<void> update(AiGenerationOperation operation) async {
    await updateInTransaction(_db, operation);
    await _persistPageProgress(operation);
  }

  /// Updates the authoritative operation row inside a caller-owned SQLite
  /// transaction (for example, together with saving a generated question).
  Future<void> updateInTransaction(
    DatabaseExecutor executor,
    AiGenerationOperation operation,
  ) async {
    await executor.update(
      'ai_generation_operations',
      _toRow(operation),
      where: 'id = ?',
      whereArgs: <Object?>[operation.id],
    );
  }

  /// Persists only the supplementary progress sidecar when the operation row
  /// was already updated atomically in a transaction.
  Future<void> persistPageProgress(AiGenerationOperation operation) =>
      _persistPageProgress(operation);

  String get _pageProgressPath =>
      p.join(p.dirname(_db.path), 'ai_operation_progress.json');

  static const int _maxPageProgressEntries = 50;
  static const Duration _pageProgressRetention = Duration(days: 7);
  Future<void> _progressWriteQueue = Future<void>.value();

  Future<Map<String, Object?>> _readPageProgress() async {
    final File file = File(_pageProgressPath);
    if (!await file.exists()) return <String, Object?>{};
    try {
      final Object? decoded = jsonDecode(await file.readAsString());
      return decoded is Map
          ? decoded.cast<String, Object?>()
          : <String, Object?>{};
    } catch (_) {
      return <String, Object?>{};
    }
  }

  Future<void> _persistPageProgress(AiGenerationOperation operation) {
    final Future<void> write =
        _progressWriteQueue.then((_) => _writePageProgress(operation));
    _progressWriteQueue = write.catchError((Object _) {});
    return write;
  }

  Future<void> _writePageProgress(AiGenerationOperation operation) async {
    try {
      final bool hasProgress = operation.totalPages > 0 ||
          operation.currentPage > 0 ||
          operation.completedPages > 0 ||
          operation.skippedPages > 0 ||
          operation.failedPages > 0 ||
          operation.timeToFirstQuestionMs > 0 ||
          operation.totalTimeMs > 0 ||
          operation.requestCount > 0 ||
          operation.inputTokens > 0 ||
          operation.outputTokens > 0 ||
          operation.thinkingTokens > 0 ||
          operation.cachedTokens > 0 ||
          operation.rejectedReasons.isNotEmpty ||
          operation.pipelineMode != 'batch' ||
          operation.draftCount > 0;
      final Map<String, Object?> map = await _readPageProgress();
      final int now = DateTime.now().millisecondsSinceEpoch;
      if (hasProgress) {
        map[operation.id] = <String, Object?>{
          'totalPages': operation.totalPages,
          'currentPage': operation.currentPage,
          'completedPages': operation.completedPages,
          'skippedPages': operation.skippedPages,
          'failedPages': operation.failedPages,
          'timeToFirstQuestionMs': operation.timeToFirstQuestionMs,
          'totalTimeMs': operation.totalTimeMs,
          'requestCount': operation.requestCount,
          'inputTokens': operation.inputTokens,
          'outputTokens': operation.outputTokens,
          'thinkingTokens': operation.thinkingTokens,
          'cachedTokens': operation.cachedTokens,
          'rejectedReasons': operation.rejectedReasons,
          'pipelineMode': operation.pipelineMode,
          'draftCount': operation.draftCount,
          'updatedAt': now,
        };
      } else if (!map.containsKey(operation.id)) {
        return;
      } else {
        map.remove(operation.id);
      }
      map.removeWhere((String _, Object? value) {
        if (value is! Map) return true;
        final int updatedAt = (value['updatedAt'] as int?) ?? 0;
        return now - updatedAt > _pageProgressRetention.inMilliseconds;
      });
      if (map.length > _maxPageProgressEntries) {
        final List<MapEntry<String, Object?>> entries = map.entries
            .toList(growable: false)
          ..sort((MapEntry<String, Object?> a, MapEntry<String, Object?> b) {
            final int aTime = ((a.value as Map)['updatedAt'] as int?) ?? 0;
            final int bTime = ((b.value as Map)['updatedAt'] as int?) ?? 0;
            return aTime.compareTo(bTime);
          });
        for (final MapEntry<String, Object?> entry in entries.take(
          map.length - _maxPageProgressEntries,
        )) {
          map.remove(entry.key);
        }
      }
      final File file = File(_pageProgressPath);
      await file.parent.create(recursive: true);
      final File temp = File('${file.path}.tmp');
      await temp.writeAsString(jsonEncode(map), flush: true);
      await temp.rename(file.path);
    } catch (_) {
      // Page progress persistence is supplementary; the operation row remains
      // authoritative and a sidecar failure must not fail generation.
    }
  }

  AiGenerationOperation _withPageProgress(
    AiGenerationOperation operation,
    Map<String, Object?> progress,
  ) {
    final Object? raw = progress[operation.id];
    if (raw is! Map) return operation;
    final Map<String, Object?> data = raw.cast<String, Object?>();
    final Object? rawReasons = data['rejectedReasons'];
    final Map<String, int> rejectedReasons = <String, int>{
      if (rawReasons is Map)
        for (final MapEntry<Object?, Object?> entry in rawReasons.entries)
          if (entry.value is int) '${entry.key}': entry.value as int,
    };
    return operation.copyWith(
      totalPages: (data['totalPages'] as int?) ?? 0,
      currentPage: (data['currentPage'] as int?) ?? 0,
      completedPages: (data['completedPages'] as int?) ?? 0,
      skippedPages: (data['skippedPages'] as int?) ?? 0,
      failedPages: (data['failedPages'] as int?) ?? 0,
      timeToFirstQuestionMs: (data['timeToFirstQuestionMs'] as int?) ?? 0,
      totalTimeMs: (data['totalTimeMs'] as int?) ?? 0,
      requestCount: (data['requestCount'] as int?) ?? 0,
      inputTokens: (data['inputTokens'] as int?) ?? 0,
      outputTokens: (data['outputTokens'] as int?) ?? 0,
      thinkingTokens: (data['thinkingTokens'] as int?) ?? 0,
      cachedTokens: (data['cachedTokens'] as int?) ?? 0,
      rejectedReasons: rejectedReasons,
      pipelineMode: (data['pipelineMode'] as String?) ?? 'batch',
      draftCount: (data['draftCount'] as int?) ?? 0,
    );
  }

  /// Updates the bank title shown by the progress screen after the student
  /// names a bank in the v2 setup step.
  Future<void> updateBankTitle(String id, String bankTitle) async {
    await _db.update(
      'ai_generation_operations',
      <String, Object?>{'bank_title': bankTitle.trim()},
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
  }

  Future<AiGenerationOperation?> byId(String id) async {
    final List<Map<String, Object?>> rows = await _db.query(
      'ai_generation_operations',
      where: 'id = ?',
      whereArgs: <Object?>[id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _withPageProgress(
      _fromRow(rows.first),
      await _readPageProgress(),
    );
  }

  /// The newest operation recorded for one bank, used when the student opens
  /// an incomplete bank from home to stop/resume its generation.
  Future<AiGenerationOperation?> latestForBank(int bankId) async {
    final List<Map<String, Object?>> rows = await _db.query(
      'ai_generation_operations',
      where: 'bank_id = ?',
      whereArgs: <Object?>[bankId],
      orderBy: 'updated_at DESC, created_at DESC',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _withPageProgress(
      _fromRow(rows.first),
      await _readPageProgress(),
    );
  }

  Future<AiGenerationOperation?> activeFor({
    required int materialId,
    required AiQuestionType questionType,
    String resourceKind = 'questions',
  }) async {
    final List<Map<String, Object?>> rows = await _db.query(
      'ai_generation_operations',
      where: 'material_id = ? AND question_type = ? AND resource_kind = ? '
          'AND status = ?',
      whereArgs: <Object?>[
        materialId,
        questionType.name,
        resourceKind,
        'running',
      ],
      orderBy: 'created_at DESC',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _withPageProgress(
      _fromRow(rows.first),
      await _readPageProgress(),
    );
  }

  /// Unfinished (running) and failed operations, newest first, for the
  /// restoration card on the generation screen.
  Future<List<AiGenerationOperation>> incomplete({int limit = 10}) async {
    final List<Map<String, Object?>> rows = await _db.query(
      'ai_generation_operations',
      where: 'status NOT IN (?, ?)',
      whereArgs: <Object?>['completed', 'cancelled'],
      orderBy: 'updated_at DESC',
      limit: limit,
    );
    final Map<String, Object?> progress = await _readPageProgress();
    return rows
        .map((Map<String, Object?> row) =>
            _withPageProgress(_fromRow(row), progress))
        .toList(growable: false);
  }

  Future<void> markStaleRunningAsFailed({
    required DateTime now,
    Duration staleAfter = const Duration(minutes: 30),
  }) async {
    final List<Map<String, Object?>> rows = await _db.query(
      'ai_generation_operations',
      where: 'status = ?',
      whereArgs: <Object?>['running'],
    );
    for (final Map<String, Object?> row in rows) {
      final AiGenerationOperation operation = _fromRow(row);
      if (now.difference(operation.updatedAt) >= staleAfter) {
        await update(
          operation.copyWith(
            status: AiGenerationStatus.failed,
            stage: AiGenerationStage.failed,
            errorCode: 'interrupted',
            errorDetail: 'The operation stopped before a terminal event.',
            updatedAt: now,
          ),
        );
      }
    }
  }

  AiGenerationOperation _fromRow(Map<String, Object?> row) {
    return AiGenerationOperation(
      id: row['id'] as String,
      materialId: row['material_id'] as int,
      materialTitle: (row['material_title'] as String?) ?? '',
      bankId: row['bank_id'] as int?,
      bankTitle: (row['bank_title'] as String?) ?? '',
      questionType: AiQuestionType.fromName(row['question_type'] as String?),
      difficulty: QuestionDifficulty.fromName(row['difficulty'] as String?),
      outputLanguage: (row['output_language'] as String?) ?? 'en',
      requestedCount: (row['requested_count'] as int?) ?? 0,
      generatedCount: (row['generated_count'] as int?) ?? 0,
      completedBatches: (row['completed_batches'] as int?) ?? 0,
      rejectedDuplicates: (row['rejected_duplicates'] as int?) ?? 0,
      status: AiGenerationStatus.fromName(row['status'] as String?),
      stage: AiGenerationStage.fromName(row['stage'] as String?),
      model: (row['model'] as String?) ?? '',
      sourceKind: (row['source_kind'] as String?) ?? 'text',
      sourceTitle: (row['source_title'] as String?) ?? '',
      sourceText: (row['source_text'] as String?) ?? '',
      sourceFilePath: (row['source_file_path'] as String?) ?? '',
      sourceLanguage: (row['source_language'] as String?) ?? 'ar',
      targetLanguage: (row['target_language'] as String?) ?? 'en',
      errorCode: (row['error_code'] as String?) ?? '',
      errorDetail: (row['error_detail'] as String?) ?? '',
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (row['created_at'] as int?) ?? 0,
      ),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(
        (row['updated_at'] as int?) ?? 0,
      ),
      startedAt: _date(row['started_at']),
      finishedAt: _date(row['finished_at']),
      resourceKind: (row['resource_kind'] as String?) ?? 'questions',
      sourceRemoteUri: (row['source_remote_uri'] as String?) ?? '',
      pipelineMode: 'batch',
    );
  }

  Map<String, Object?> _toRow(AiGenerationOperation operation) {
    return <String, Object?>{
      'id': operation.id,
      'material_id': operation.materialId,
      'material_title': operation.materialTitle,
      'bank_id': operation.bankId,
      'bank_title': operation.bankTitle,
      'question_type': operation.questionType.name,
      'difficulty': operation.difficulty.name,
      'output_language': operation.outputLanguage,
      'requested_count': operation.requestedCount,
      'generated_count': operation.generatedCount,
      'completed_batches': operation.completedBatches,
      'rejected_duplicates': operation.rejectedDuplicates,
      'status': operation.status.name,
      'stage': operation.stage.name,
      'model': operation.model,
      'source_kind': operation.sourceKind,
      'source_title': operation.sourceTitle,
      'source_text': operation.sourceText,
      'source_file_path': operation.sourceFilePath,
      'source_remote_uri': operation.sourceRemoteUri,
      'resource_kind': operation.resourceKind,
      'source_language': operation.sourceLanguage,
      'target_language': operation.targetLanguage,
      'error_code': operation.errorCode,
      'error_detail': operation.errorDetail,
      'created_at': operation.createdAt.millisecondsSinceEpoch,
      'updated_at': operation.updatedAt.millisecondsSinceEpoch,
      'started_at': operation.startedAt?.millisecondsSinceEpoch,
      'finished_at': operation.finishedAt?.millisecondsSinceEpoch,
    };
  }

  DateTime? _date(Object? value) {
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    return null;
  }
}
