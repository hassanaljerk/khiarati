import 'dart:io';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:path/path.dart' as p;

import '../../app/providers.dart';
import '../../core/constants/app_constants.dart';
import '../../core/widgets/dialogs.dart';
import '../../domain/entities/material.dart';
import '../../l10n/app_localizations.dart';

/// Adds a pasted-text source to a subject and returns the saved row.
Future<SubjectSource?> addTextSourceToSubject(
  BuildContext context,
  WidgetRef ref,
  StudyMaterial material,
) async {
  final AppLocalizations l10n = AppLocalizations.of(context);
  final int? materialId = material.id;
  if (materialId == null) return null;
  final TextEditingController title = TextEditingController();
  final TextEditingController body = TextEditingController();
  String? error;
  final (String, String)? result = await showDialog<(String, String)>(
    context: context,
    builder: (BuildContext dialogContext) => StatefulBuilder(
      builder: (BuildContext context, StateSetter setDialogState) {
        void submit() {
          final String text = body.text.trim();
          if (text.isEmpty) {
            setDialogState(() => error = l10n.v2SourceContentRequired);
            return;
          }
          final String heading = title.text.trim().isEmpty
              ? l10n.workspaceSourceTextType
              : title.text.trim();
          Navigator.of(dialogContext).pop((heading, text));
        }

        return AlertDialog(
          title: Text(l10n.v2SourceTextTitle),
          content: SizedBox(
            width: 480,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                TextField(
                  key: const ValueKey<String>('subject-source-title'),
                  controller: title,
                  autofocus: true,
                  decoration: InputDecoration(
                    labelText: l10n.v2SourceTitleLabel,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  key: const ValueKey<String>('subject-source-text'),
                  controller: body,
                  minLines: 7,
                  maxLines: 12,
                  decoration: InputDecoration(
                    labelText: l10n.v2SourceTextLabel,
                    hintText: l10n.v2SourceTextHint,
                    errorText: error,
                  ),
                ),
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(l10n.commonCancel),
            ),
            FilledButton(onPressed: submit, child: Text(l10n.commonSave)),
          ],
        );
      },
    ),
  );
  if (result == null || !context.mounted) return null;
  try {
    final int id = await ref.read(bankRepositoryProvider).addSource(
          SubjectSource(
            materialId: materialId,
            title: result.$1,
            kind: 'text',
            text: result.$2,
          ),
        );
    ref.invalidate(sourcesProvider(materialId));
    ref.invalidate(materialsProvider);
    if (context.mounted) showAppSnack(context, l10n.workspaceSourceSaved);
    return SubjectSource(
      id: id,
      materialId: materialId,
      title: result.$1,
      kind: 'text',
      text: result.$2,
    );
  } catch (_) {
    if (context.mounted) showAppSnack(context, l10n.errorUnexpected);
    return null;
  }
}

/// Picks a PDF, stores a copy under the app's material sources directory and
/// records it as a source of the given subject.
Future<SubjectSource?> addPdfSourceToSubject(
  BuildContext context,
  WidgetRef ref,
  StudyMaterial material,
) async {
  final AppLocalizations l10n = AppLocalizations.of(context);
  final int? materialId = material.id;
  if (materialId == null) return null;
  try {
    const XTypeGroup group = XTypeGroup(
      label: 'PDF',
      extensions: <String>['pdf'],
      mimeTypes: <String>['application/pdf'],
    );
    final XFile? file = await openFile(
      acceptedTypeGroups: const <XTypeGroup>[group],
    );
    if (file == null || !context.mounted) return null;
    final Uint8List bytes = await file.readAsBytes();
    if (!context.mounted) return null;
    if (bytes.isEmpty) {
      showAppSnack(context, l10n.aiSourceMissing);
      return null;
    }
    if (bytes.length > AppConstants.aiMaxPdfBytes) {
      showAppSnack(context, l10n.aiSourceTooLarge);
      return null;
    }
    final String dbPath = ref.read(appDatabaseProvider).db.path;
    final Directory dir = Directory(
      p.join(p.dirname(dbPath), 'material_sources'),
    );
    await dir.create(recursive: true);
    final File target = File(
      p.join(
        dir.path,
        'material_${materialId}_${DateTime.now().microsecondsSinceEpoch}.pdf',
      ),
    );
    await target.writeAsBytes(bytes, flush: true);
    final int id = await ref.read(bankRepositoryProvider).addSource(
          SubjectSource(
            materialId: materialId,
            title: file.name,
            kind: 'pdf',
            fileName: file.name,
            filePath: target.path,
          ),
        );
    ref.invalidate(sourcesProvider(materialId));
    ref.invalidate(materialsProvider);
    if (context.mounted) showAppSnack(context, l10n.workspaceSourceSaved);
    return SubjectSource(
      id: id,
      materialId: materialId,
      title: file.name,
      kind: 'pdf',
      fileName: file.name,
      filePath: target.path,
    );
  } catch (_) {
    if (context.mounted) showAppSnack(context, l10n.errorUnexpected);
    return null;
  }
}

/// Small chooser used by subject screens: pick PDF or paste text.
Future<SubjectSource?> pickAndAddSource(
  BuildContext context,
  WidgetRef ref,
  StudyMaterial material,
) async {
  final AppLocalizations l10n = AppLocalizations.of(context);
  final String? mode = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (BuildContext sheetContext) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          ListTile(
            leading: const Icon(LucideIcons.fileUp),
            title: Text(l10n.aiSourcePdf),
            subtitle: Text(
                l10n.aiPdfLimit(AppConstants.aiMaxPdfBytes ~/ (1024 * 1024))),
            onTap: () => Navigator.of(sheetContext).pop('pdf'),
          ),
          ListTile(
            leading: const Icon(LucideIcons.fileText),
            title: Text(l10n.aiSourceText),
            onTap: () => Navigator.of(sheetContext).pop('text'),
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
  if (mode == null || !context.mounted) return null;
  if (mode == 'pdf') {
    return addPdfSourceToSubject(context, ref, material);
  }
  return addTextSourceToSubject(context, ref, material);
}
