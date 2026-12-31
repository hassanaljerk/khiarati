import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/app/providers.dart';
import 'package:khiarati/core/widgets/app_button.dart';
import 'package:khiarati/data/database/app_database.dart';
import 'package:khiarati/data/repositories/bank_repository.dart';
import 'package:khiarati/domain/entities/material.dart';
import 'package:khiarati/features/subjects/source_pick_screen.dart';
import 'package:khiarati/features/workspace/workspace_screen.dart';
import 'package:khiarati/l10n/app_localizations.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> pumpUntil(
  WidgetTester tester,
  Finder finder, {
  int maxFrames = 300,
}) async {
  for (int i = 0; i < maxFrames; i++) {
    if (finder.evaluate().isNotEmpty) return;
    await tester.pump(const Duration(milliseconds: 16));
  }
}

void main() {
  sqfliteFfiInit();

  late Directory dir;
  late AppDatabase database;
  late BankRepository banks;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('khiarati_sources');
    database = await AppDatabase.open(
      factory: databaseFactoryFfiNoIsolate,
      path: p.join(dir.path, 'sources.db'),
    );
    banks = BankRepository(database);
  });

  tearDown(() async {
    await database.close();
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  Widget localized(Widget home) {
    return MaterialApp(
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
  }

  Future<void> pumpScreen(WidgetTester tester, Widget home) async {
    await tester.binding.setSurfaceSize(const Size(800, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(database)],
        child: localized(home),
      ),
    );
    await tester.pump();
  }

  Future<void> openSourceMenu(WidgetTester tester, String action) async {
    await tester.tap(find.byIcon(LucideIcons.moreVertical).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(action));
    await tester.pumpAndSettle();
  }

  testWidgets('workspace sources support add, preview, rename, replace, delete',
      (WidgetTester tester) async {
    final int materialId =
        await banks.createMaterial(const StudyMaterial(title: 'Biology'));

    await pumpScreen(
      tester,
      WorkspaceScreen(
        materialId: materialId,
        initialTitle: 'Biology',
        initialTab: 1,
      ),
    );
    await pumpUntil(tester, find.text('Add source'));
    expect(find.textContaining('No study source yet'), findsOneWidget);

    await tester.tap(find.text('Add source'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Paste text'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey<String>('subject-source-title')),
      'Cell notes',
    );
    await tester.enterText(
      find.byKey(const ValueKey<String>('subject-source-text')),
      'The cell is the basic unit of life.',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    await pumpUntil(tester, find.text('Cell notes'));
    expect(find.text('Cell notes'), findsOneWidget);

    List<SubjectSource> stored = await banks.sourcesForMaterial(materialId);
    expect(stored, hasLength(1));
    expect(stored.single.materialId, materialId);
    expect(stored.single.text, 'The cell is the basic unit of life.');

    // Wait for the invalidated Workspace material provider to rebuild the tabs.
    await pumpUntil(tester, find.text('Overview'));
    // Overview reflects the updated subject source count/title.
    await tester.tap(find.text('Overview'));
    await tester.pumpAndSettle();
    expect(find.text('Cell notes'), findsOneWidget);
    await tester.tap(find.text('Sources').first);
    await tester.pumpAndSettle();
    await pumpUntil(tester, find.text('Cell notes'));

    await openSourceMenu(tester, 'Preview source');
    final SelectableText preview = tester.widget<SelectableText>(
      find.byType(SelectableText),
    );
    expect(preview.data, 'The cell is the basic unit of life.');
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();

    await openSourceMenu(tester, 'Rename source');
    await tester.enterText(
      find.byKey(const ValueKey<String>('source-rename-field')),
      'Renamed cell notes',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    await pumpUntil(tester, find.text('Renamed cell notes'));
    stored = await banks.sourcesForMaterial(materialId);
    expect(stored.single.title, 'Renamed cell notes');

    await openSourceMenu(tester, 'Replace source');
    await tester.tap(find.widgetWithText(FilledButton, 'Replace source'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey<String>('source-replace-text')),
      'Cells contain genetic material.',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    await pumpUntil(tester, find.text('Renamed cell notes'));
    stored = await banks.sourcesForMaterial(materialId);
    expect(stored.single.text, 'Cells contain genetic material.');

    await openSourceMenu(tester, 'Delete');
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();
    await pumpUntil(tester, find.textContaining('No study source yet'));
    stored = await banks.sourcesForMaterial(materialId);
    expect(stored, isEmpty);
  });

  testWidgets(
      'generation source picker only shows the selected subject sources',
      (WidgetTester tester) async {
    final int biologyId =
        await banks.createMaterial(const StudyMaterial(title: 'Biology'));
    final int chemistryId =
        await banks.createMaterial(const StudyMaterial(title: 'Chemistry'));
    await banks.addSource(
      SubjectSource(
        materialId: biologyId,
        title: 'Biology notes',
        text: 'Cells are the basic unit of life.',
      ),
    );
    await banks.addSource(
      SubjectSource(
        materialId: biologyId,
        title: 'Biology PDF',
        kind: 'pdf',
        fileName: 'biology.pdf',
        filePath: p.join(dir.path, 'missing-biology.pdf'),
      ),
    );
    await banks.addSource(
      SubjectSource(
        materialId: chemistryId,
        title: 'Chemistry notes',
        text: 'Atoms combine to form molecules.',
      ),
    );
    final StudyMaterial biology = (await banks.materialById(biologyId))!;

    await pumpScreen(tester, SourcePickScreen(material: biology));
    await pumpUntil(tester, find.text('Biology notes'));
    expect(find.text('Biology notes'), findsOneWidget);
    expect(find.text('Biology PDF'), findsOneWidget);
    expect(find.text('Chemistry notes'), findsNothing);

    await tester.tap(find.text('Biology notes'));
    await tester.pump();
    final AppButton next = tester.widget<AppButton>(
      find.byKey(const ValueKey<String>('source-pick-next')),
    );
    expect(next.onPressed, isNotNull);
  });
}
