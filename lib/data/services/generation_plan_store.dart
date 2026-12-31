import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../../domain/entities/generation_plan.dart';

/// File-backed plan/done-item state for the Phase 4 streaming pipeline.
/// No database migration is needed; operation ids keep each plan isolated.
class GenerationPlanStore {
  GenerationPlanStore({required this.directory});

  final String directory;
  Future<void> _writeQueue = Future<void>.value();

  String _path(String operationId) => p.join(
        directory,
        'plan_${operationId.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_')}.json',
      );

  Future<GenerationPlan?> load(String operationId) async {
    final File file = File(_path(operationId));
    if (!await file.exists()) return null;
    try {
      final Object? decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map) return null;
      final Map<String, Object?> json = decoded.cast<String, Object?>();
      if (json['operationId'] != operationId) return null;
      return GenerationPlan.fromJson(json['plan']);
    } catch (_) {
      return null;
    }
  }

  Future<Set<String>> loadDoneItemIds(String operationId) async {
    final File file = File(_path(operationId));
    if (!await file.exists()) return <String>{};
    try {
      final Object? decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map) return <String>{};
      final Object? raw = decoded['doneItemIds'];
      if (raw is! List) return <String>{};
      return <String>{
        for (final Object? item in raw)
          if (item is String && item.trim().isNotEmpty) item,
      };
    } catch (_) {
      return <String>{};
    }
  }

  Future<void> save({
    required String operationId,
    required GenerationPlan plan,
    required Set<String> doneItemIds,
  }) {
    final Future<void> next = _writeQueue.then(
      (_) => _write(
        operationId: operationId,
        plan: plan,
        doneItemIds: doneItemIds,
      ),
    );
    _writeQueue = next.catchError((Object _) {});
    return next;
  }

  Future<void> _write({
    required String operationId,
    required GenerationPlan plan,
    required Set<String> doneItemIds,
  }) async {
    final Directory dir = Directory(directory);
    await dir.create(recursive: true);
    final File target = File(_path(operationId));
    final File temp = File('${target.path}.tmp');
    await temp.writeAsString(
      jsonEncode(<String, Object?>{
        'operationId': operationId,
        'plan': plan.toJson(),
        'doneItemIds': doneItemIds.toList()..sort(),
        'updatedAt': DateTime.now().toIso8601String(),
      }),
      flush: true,
    );
    await temp.rename(target.path);
  }
}
