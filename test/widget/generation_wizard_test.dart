import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/app/providers.dart';
import 'package:khiarati/data/database/app_database.dart';
import 'package:khiarati/data/repositories/bank_repository.dart';
import 'package:khiarati/domain/entities/material.dart';
import 'package:khiarati/features/subjects/new_subject_screen.dart';
import 'package:khiarati/features/subjects/setup_screen.dart';
import 'package:khiarati/features/subjects/source_pick_screen.dart';
import 'package:khiarati/features/subjects/subject_view_screen.dart';
import 'package:khiarati/features/subjects/type_grid_screen.dart';
import 'package:khiarati/features/subjects/kind_banks_screen.dart';
import 'package:khiarati/l10n/app_localizations.dart';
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

void main() {
  sqfliteFfiInit();

  late Directory dir;
  late AppDatabase database;
  late BankRepository banks;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('khiarati_wizard');
    database = await AppDatabase.open(
      factory: databaseFactoryFfiNoIsolate,
      path: p.join(dir.path, 'wizard.db'),
    );
    banks = BankRepository(database);
  });

  tearDown(() async {
    await database.close();
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  Future<void> pumpScreen(WidgetTester tester, Widget home) async {
    await tester.binding.setSurfaceSize(const Size(800, 2600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(database)],
        child: localized(home),
      ),
    );
    await tester.pump();
  }

  testWidgets('new subject from Subjects opens subject detail', (
    WidgetTester tester,
  ) async {
    await pumpScreen(tester, const NewSubjectScreen());
    await tester.enterText(
      find.byKey(const ValueKey<String>('new-subject-name')),
      'Physics',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey<String>('new-subject-create')));
    await tester.pump();
    await pumpUntil(tester, find.byType(SubjectViewScreen));
    expect(find.byType(SubjectViewScreen), findsOneWidget);

    final List<StudyMaterial> materials =
        (await banks.materials()).map((m) => m.material).toList();
    expect(materials.single.title, 'Physics');
  });

  testWidgets('new subject inside AI flow advances to type selection', (
    WidgetTester tester,
  ) async {
    await pumpScreen(
      tester,
      const NewSubjectScreen(
        destination: NewSubjectDestination.typeSelection,
      ),
    );
    await tester.enterText(
      find.byKey(const ValueKey<String>('new-subject-name')),
      'Chemistry',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey<String>('new-subject-create')));
    await tester.pump();
    await pumpUntil(tester, find.byType(TypeGridScreen));
    expect(find.byType(TypeGridScreen), findsOneWidget);
    final List<StudyMaterial> materials =
        (await banks.materials()).map((m) => m.material).toList();
    expect(materials.single.title, 'Chemistry');
  });

  testWidgets('sources -> icon type grid -> setup count/difficulty/bank name', (
    WidgetTester tester,
  ) async {
    final int materialId =
        await banks.createMaterial(const StudyMaterial(title: 'Biology'));
    await banks.addSource(
      SubjectSource(
        materialId: materialId,
        title: 'Cell notes',
        text: 'The cell is the basic unit of life.',
      ),
    );
    final StudyMaterial material = (await banks.materialById(materialId))!;

    await pumpScreen(tester, SourcePickScreen(material: material));
    await pumpUntil(tester, find.text('Cell notes'));
    await tester.tap(find.text('Cell notes'));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey<String>('source-pick-next')));
    await tester.pump();
    await pumpUntil(tester, find.byType(TypeGridScreen));
    expect(find.text('What do you want to generate?'), findsOneWidget);
    for (final String kind in <String>[
      'multipleChoice',
      'trueFalse',
      'fillBlank',
      'questionAnswer',
      'translationWriting',
      'definitions',
      'understandingAnalysis',
    ]) {
      expect(
        find.byKey(ValueKey<String>('generation-type-$kind')),
        findsOneWidget,
        reason: kind,
      );
    }
    expect(
      find.byKey(const ValueKey<String>('generation-type-flashcards')),
      findsNothing,
    );

    await tester.tap(
      find.byKey(const ValueKey<String>('generation-type-multipleChoice')),
    );
    await tester.pump();
    await pumpUntil(tester, find.byType(SetupScreen));
    expect(find.byKey(const ValueKey<String>('subject-bank-name')),
        findsOneWidget);
    expect(find.byKey(const ValueKey<String>('subject-count')), findsOneWidget);
    expect(find.text('Difficulty'), findsOneWidget);
    expect(find.text('Selected sources: 1'), findsOneWidget);
    expect(find.text('Start generation'), findsOneWidget);
  });

  testWidgets('subject type container opens banks with create-from-source flow',
      (WidgetTester tester) async {
    final int materialId =
        await banks.createMaterial(const StudyMaterial(title: 'Science'));
    await banks.addSource(
      SubjectSource(
        materialId: materialId,
        title: 'Science notes',
        text: 'Energy cannot be created or destroyed.',
      ),
    );

    await pumpScreen(
      tester,
      SubjectViewScreen(materialId: materialId, initialTitle: 'Science'),
    );
    await pumpUntil(
      tester,
      find.byKey(const ValueKey<String>('subject-kind-multipleChoice')),
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey<String>('subject-kind-multipleChoice')),
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('subject-kind-multipleChoice')),
    );
    await tester.pump();
    await pumpUntil(tester, find.byType(KindBanksScreen));
    expect(find.text('No bank yet'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('kind-empty-create')));
    await tester.pump();
    await pumpUntil(tester, find.byType(SourcePickScreen));
    expect(find.text('Science notes'), findsWidgets);
    expect(find.text('Import source'), findsOneWidget);
  });
}
