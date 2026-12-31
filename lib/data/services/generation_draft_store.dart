import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../../domain/entities/generation_draft.dart';

/// File-backed pending-draft store for Phase 5 accurate mode. No database
/// migration is needed; drafts survive app restarts and are only inserted into
/// the bank after verification acceptance.
class GenerationDraftStore {
  GenerationDraftStore({required this.directory});

  final String directory;
  Future<void> _writeQueue = Future<void>.value();

  String _path(String operationId) => p.join(
        directory,
        'drafts_${operationId.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_')}.json',
      );

  Future<List<GenerationDraft>> load(String operationId) async {
    final File file = File(_path(operationId));
    if (!await file.exists()) return const <GenerationDraft>[];
    try {
      final Object? decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map) return const <GenerationDraft>[];
      final Map<String, Object?> json = decoded.cast<String, Object?>();
      if (json['operationId'] != operationId) return const <GenerationDraft>[];
      final Object? raw = json['drafts'];
      if (raw is! List) return const <GenerationDraft>[];
      final List<GenerationDraft> drafts = <GenerationDraft>[];
      for (final Object? item in raw) {
        final GenerationDraft? draft = GenerationDraft.fromJson(item);
        if (draft != null) drafts.add(draft);
      }
      return drafts;
    } catch (_) {
      return const <GenerationDraft>[];
    }
  }

  Future<void> save(
    String operationId,
    List<GenerationDraft> drafts,
  ) {
    final Future<void> next = _writeQueue.then(
      (_) => _write(operationId, drafts),
    );
    _writeQueue = next.catchError((Object _) {});
    return next;
  }

  Future<void> _write(
    String operationId,
    List<GenerationDraft> drafts,
  ) async {
    final Directory dir = Directory(directory);
    await dir.create(recursive: true);
    final File target = File(_path(operationId));
    if (drafts.isEmpty) {
      if (await target.exists()) await target.delete();
      return;
    }
    final File temp = File('${target.path}.tmp');
    await temp.writeAsString(
      jsonEncode(<String, Object?>{
        'operationId': operationId,
        'drafts': <Map<String, Object?>>[
          for (final GenerationDraft draft in drafts) draft.toJson(),
        ],
        'updatedAt': DateTime.now().toIso8601String(),
      }),
      flush: true,
    );
    await temp.rename(target.path);
  }
}
