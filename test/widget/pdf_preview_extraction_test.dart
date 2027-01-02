import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:khiarati/app/providers.dart';
import 'package:khiarati/data/database/app_database.dart';
import 'package:khiarati/data/repositories/ai_settings_repository.dart';
import 'package:khiarati/data/repositories/bank_repository.dart';
import 'package:khiarati/data/services/ai_service.dart';
import 'package:khiarati/data/services/source_text_extraction_service.dart';
import 'package:khiarati/domain/entities/ai_config.dart';
import 'package:khiarati/domain/entities/material.dart';
import 'package:khiarati/domain/services/source_text_document.dart';
import 'package:khiarati/features/workspace/workspace_screen.dart';
import 'package:khiarati/l10n/app_localizations.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _FakeAiSettingsRepository extends AiSettingsRepository {
  @override
  Future<AiConfig> loadConfig() async => const AiConfig.gemini();

  @override
  Future<String?> readApiKey(AiProviderKind provider) async => 'test-key';
}

http.Response _extractionResponse(String pageText) => http.Response(
      jsonEncode(<String, Object?>{
        'candidates': <Object?>[
          <String, Object?>{
            'content': <String, Object?>{
              'parts': <Object?>[
                <String, Object?>{
                  'text': jsonEncode(<String, Object?>{
                    'totalPages': 1,
                    'pages': <Object?>[
                      <String, Object?>{'page': 1, 'text': pageText},
                    ],
                  }),
                },
              ],
            },
            'finishReason': 'STOP',
          },
        ],
      }),
      200,
      headers: <String, String>{
        'content-type': 'application/json; charset=utf-8',
      },
    );

Future<void> _pumpUntilFinder(
  WidgetTester tester,
  Finder finder, {
  int maxCycles = 400,
}) async {
  for (int i = 0; i < maxCycles; i++) {
    if (finder.evaluate().isNotEmpty) return;
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    });
    await tester.pump(const Duration(milliseconds: 16));
  }
}

void main() {
  sqfliteFfiInit();

  late Directory dir;
  late AppDatabase database;
  late BankRepository banks;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('khiarati_preview_pdf');
    database = await AppDatabase.open(
      factory: databaseFactoryFfiNoIsolate,
      path: p.join(dir.path, 'preview.db'),
    );
    banks = BankRepository(database);
  });

  tearDown(() async {
    await database.close();
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  Widget localized(Widget home) => MaterialApp(
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const <LocalizationsDelegate<Object>>[
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: home,
      );

  testWidgets(
      'preview of unextracted PDF shows extracted text after extraction '
      'completes without reopening', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(900, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final int materialId =
        await banks.createMaterial(const StudyMaterial(title: 'Biology'));
    final Uint8List pdfBytes =
        Uint8List.fromList(utf8.encode('%PDF-1.4 preview extraction test'));
    final File pdfFile = File(p.join(dir.path, 'preview-source.pdf'));
    await pdfFile.writeAsBytes(pdfBytes, flush: true);
    final int sourceId = await banks.addSource(
      SubjectSource(
        materialId: materialId,
        title: 'Preview PDF',
        kind: 'pdf',
        fileName: 'preview-source.pdf',
        filePath: pdfFile.path,
      ),
    );
    final AiService fakeAi = AiService(
      client: MockClient((http.Request request) async {
        return _extractionResponse('Extracted preview text.');
      }),
      retryDelay: Duration.zero,
      maxAttempts: 1,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(database),
          aiServiceProvider.overrideWithValue(fakeAi),
          aiSettingsRepositoryProvider
              .overrideWithValue(_FakeAiSettingsRepository()),
        ],
        child: localized(
          WorkspaceScreen(
            materialId: materialId,
            initialTitle: 'Biology',
            initialTab: 1,
          ),
        ),
      ),
    );
    await tester.pump();
    await _pumpUntilFinder(tester, find.text('Preview PDF'));
    expect(find.text('Preview PDF'), findsOneWidget);

    await tester.tap(find.byIcon(LucideIcons.moreVertical).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Preview source'));
    await tester.pump();

    // Verify extraction actually completes in the background while the open
    // dialog stays mounted, then wait (bounded) for its extracted text to show.
    bool extractionCompleted = false;
    final String expectedFingerprint =
        SourceTextExtractionService.fingerprintFor(pdfBytes);
    for (int i = 0; i < 400; i++) {
      final SubjectSource? current = await tester.runAsync<SubjectSource?>(
        () async => await banks.sourceById(sourceId),
      );
      if (current != null &&
          SourceTextDocument.decodeReady(
                current.text,
                fingerprint: expectedFingerprint,
              ) !=
              null) {
        extractionCompleted = true;
        break;
      }
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      });
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(
      extractionCompleted,
      isTrue,
      reason: 'fake AI extraction should finish while preview remains open',
    );

    final Finder extracted =
        find.byKey(const ValueKey<String>('source-extracted-text'));
    await _pumpUntilFinder(tester, extracted, maxCycles: 100);
    expect(extracted, findsOneWidget);
    expect(find.textContaining('Extracted preview text.'), findsOneWidget);
  });
}
