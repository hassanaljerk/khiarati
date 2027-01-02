import 'dart:async';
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
import 'package:khiarati/core/widgets/app_button.dart';
import 'package:khiarati/data/database/app_database.dart';
import 'package:khiarati/data/repositories/ai_generation_operation_repository.dart';
import 'package:khiarati/data/repositories/ai_settings_repository.dart';
import 'package:khiarati/data/repositories/bank_repository.dart';
import 'package:khiarati/data/repositories/question_repository.dart';
import 'package:khiarati/data/services/ai_generation_service.dart';
import 'package:khiarati/data/services/ai_service.dart';
import 'package:khiarati/data/services/source_text_extraction_service.dart';
import 'package:khiarati/domain/entities/ai_config.dart';
import 'package:khiarati/domain/entities/ai_generation_operation.dart';
import 'package:khiarati/domain/entities/ai_generation_request.dart';
import 'package:khiarati/domain/entities/material.dart';
import 'package:khiarati/domain/services/source_text_document.dart';
import 'package:khiarati/features/subjects/setup_screen.dart';
import 'package:khiarati/features/subjects/subject_style.dart';
import 'package:khiarati/l10n/app_localizations.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const ValueKey<String> _startKey = ValueKey<String>('subject-start-generation');

class _FakeAiSettingsRepository extends AiSettingsRepository {
  @override
  Future<AiConfig> loadConfig() async => const AiConfig.gemini();

  @override
  Future<String?> readApiKey(AiProviderKind provider) async => 'test-key';
}

class _RecordingAiGenerationService extends AiGenerationService {
  _RecordingAiGenerationService({
    required super.database,
    required super.banks,
    required super.questions,
    required super.operations,
    required super.ai,
    required this.onPrepare,
  });

  final Future<AiGenerationOperation> Function() onPrepare;
  int prepareCalls = 0;

  @override
  Future<AiGenerationOperation> prepare(
    AiGenerationRequest request, {
    required AiConfig config,
  }) {
    prepareCalls++;
    return onPrepare();
  }
}

Future<void> _pumpUntilFinder(
  WidgetTester tester,
  Finder finder, {
  int maxCycles = 300,
}) async {
  for (int i = 0; i < maxCycles; i++) {
    if (finder.evaluate().isNotEmpty) return;
    await tester.pump(const Duration(milliseconds: 16));
  }
}

void main() {
  sqfliteFfiInit();

  late Directory dir;
  late AppDatabase database;
  late BankRepository banks;
  late StudyMaterial material;
  late SubjectSource source;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('khiarati_setup_start');
    database = await AppDatabase.open(
      factory: databaseFactoryFfiNoIsolate,
      path: p.join(dir.path, 'setup.db'),
    );
    banks = BankRepository(database);
    final int materialId =
        await banks.createMaterial(const StudyMaterial(title: 'Biology'));
    final Uint8List pdfBytes = Uint8List.fromList(
      utf8.encode('%PDF-1.4 setup start duplicate test'),
    );
    final File pdfFile = File(p.join(dir.path, 'setup-source.pdf'));
    await pdfFile.writeAsBytes(pdfBytes, flush: true);
    final String fingerprint =
        SourceTextExtractionService.fingerprintFor(pdfBytes);
    final String encoded = SourceTextDocument.encode(
      fingerprint: fingerprint,
      pages: const <String>['Ready PDF setup source text'],
    );
    await banks.addSource(
      SubjectSource(
        materialId: materialId,
        title: 'PDF notes',
        kind: 'pdf',
        fileName: 'setup-source.pdf',
        filePath: pdfFile.path,
        text: encoded,
      ),
    );
    material = (await banks.materialById(materialId))!;
    source = (await banks.sourcesForMaterial(materialId)).single;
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

  Future<void> pumpSetup(
    WidgetTester tester,
    _RecordingAiGenerationService service,
  ) async {
    await tester.binding.setSurfaceSize(const Size(900, 2600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(database),
          aiSettingsRepositoryProvider
              .overrideWithValue(_FakeAiSettingsRepository()),
          aiServiceProvider.overrideWithValue(
            AiService(
              client: MockClient(
                (http.Request request) async => http.Response('{}', 500),
              ),
              retryDelay: Duration.zero,
              maxAttempts: 1,
            ),
          ),
          aiGenerationServiceProvider.overrideWithValue(service),
        ],
        child: localized(
          SetupScreen(
            material: material,
            kind: SubjectKind.multipleChoice,
            selectedSources: <SubjectSource>[source],
          ),
        ),
      ),
    );
    await tester.pump();
    await _pumpUntilFinder(tester, find.byKey(_startKey));
    expect(find.byKey(_startKey), findsOneWidget);
  }

  testWidgets('two rapid Start taps prepare only one operation',
      (WidgetTester tester) async {
    final Completer<AiGenerationOperation> pending =
        Completer<AiGenerationOperation>();
    final _RecordingAiGenerationService service = _RecordingAiGenerationService(
      database: database,
      banks: banks,
      questions: QuestionRepository(database),
      operations: AiGenerationOperationRepository(database),
      ai: AiService(),
      onPrepare: () => pending.future,
    );
    await pumpSetup(tester, service);
    final Finder start = find.byKey(_startKey);

    await tester.tap(start);
    await tester.tap(start);

    for (int i = 0; i < 120 && service.prepareCalls < 2; i++) {
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      });
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(
      service.prepareCalls,
      1,
      reason: 'two rapid Start taps must prepare only one operation',
    );
  });

  testWidgets('Start button works again after a failed attempt',
      (WidgetTester tester) async {
    final _RecordingAiGenerationService service = _RecordingAiGenerationService(
      database: database,
      banks: banks,
      questions: QuestionRepository(database),
      operations: AiGenerationOperationRepository(database),
      ai: AiService(),
      onPrepare: () => Future<AiGenerationOperation>.error(
        const AiGenerationException('sourceTextFailed'),
      ),
    );
    await pumpSetup(tester, service);
    final Finder start = find.byKey(_startKey);

    await tester.tap(start);
    for (int i = 0; i < 120 && service.prepareCalls < 1; i++) {
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      });
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(service.prepareCalls, 1);

    for (int i = 0; i < 60; i++) {
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      });
      await tester.pump(const Duration(milliseconds: 16));
      if (tester.widget<AppButton>(start).onPressed != null) break;
    }
    expect(
      tester.widget<AppButton>(start).onPressed,
      isNotNull,
      reason: 'Start button must be enabled after a failed attempt',
    );

    await tester.tap(start);
    for (int i = 0; i < 120 && service.prepareCalls < 2; i++) {
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      });
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(
      service.prepareCalls,
      2,
      reason: 'Start button must start another attempt after a failure',
    );
  });
}
