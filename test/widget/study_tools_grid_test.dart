import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/app/providers.dart';
import 'package:khiarati/data/database/app_database.dart';
import 'package:khiarati/features/study_tools/study_tools_screen.dart';
import 'package:khiarati/features/subjects/subject_picker_screen.dart';
import 'package:khiarati/l10n/app_localizations.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> pumpUntil(
  WidgetTester tester,
  Finder finder, {
  int maxFrames = 200,
}) async {
  for (int i = 0; i < maxFrames; i++) {
    if (finder.evaluate().isNotEmpty) return;
    await tester.pump(const Duration(milliseconds: 16));
  }
}

Widget localized(Widget home, {Locale locale = const Locale('en')}) {
  return MaterialApp(
    locale: locale,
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

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('khiarati_tools_grid');
    database = await AppDatabase.open(
      factory: databaseFactoryFfiNoIsolate,
      path: p.join(dir.path, 'tools_grid.db'),
    );
  });

  tearDown(() async {
    await database.close();
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  Future<void> pumpTools(
    WidgetTester tester, {
    Size size = const Size(320, 900),
    Locale locale = const Locale('en'),
  }) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(database)],
        child: localized(const StudyToolsScreen(), locale: locale),
      ),
    );
    await pumpUntil(
      tester,
      find.byKey(const ValueKey<String>('study-tool-flashcards')),
    );
    await tester.pump();
  }

  List<String> orderedIds() => <String>[
        'flashcards',
        'errors',
        'notes',
        'bookmarks',
        'true_false',
        'terms',
        'exam',
        'smart_review',
      ];

  testWidgets('study tools render as exactly two columns in original order',
      (WidgetTester tester) async {
    await pumpTools(tester, size: const Size(320, 900));
    expect(tester.takeException(), isNull);
    final List<String> ids = orderedIds();
    final List<Rect> rects = <Rect>[
      for (final String id in ids)
        tester.getRect(find.byKey(ValueKey<String>('study-tool-$id'))),
    ];
    expect(rects.length, 8);
    for (int i = 0; i < ids.length; i += 2) {
      expect(rects[i].top, closeTo(rects[i + 1].top, 1.0),
          reason: '${ids[i]} and ${ids[i + 1]} share a row');
      expect(rects[i].left, isNot(closeTo(rects[i + 1].left, 1.0)));
      expect(rects[i].width, greaterThan(0));
      expect(rects[i].height, greaterThan(0));
      if (i > 0) {
        expect(rects[i].top, greaterThan(rects[i - 2].top));
      }
    }
    expect(rects[0].left, lessThan(rects[1].left));

    // Labels must not be arbitrarily truncated with ellipsis.
    for (final String id in ids) {
      final Finder card = find.byKey(ValueKey<String>('study-tool-$id'));
      final Iterable<Text> texts = tester.widgetList<Text>(
        find.descendant(of: card, matching: find.byType(Text)),
      );
      expect(texts, isNotEmpty);
      for (final Text text in texts) {
        expect(text.maxLines, isNull);
        expect(text.overflow, isNot(TextOverflow.ellipsis));
      }
    }

    // Wider phone still uses exactly two columns.
    await tester.binding.setSurfaceSize(const Size(430, 900));
    await tester.pump();
    expect(tester.takeException(), isNull);
    final Rect wideFirst = tester.getRect(
      find.byKey(const ValueKey<String>('study-tool-flashcards')),
    );
    final Rect wideSecond = tester.getRect(
      find.byKey(const ValueKey<String>('study-tool-errors')),
    );
    expect(wideFirst.top, closeTo(wideSecond.top, 1.0));
    expect(wideFirst.left, lessThan(wideSecond.left));
  });

  testWidgets('study tools grid preserves RTL order and two columns',
      (WidgetTester tester) async {
    await pumpTools(
      tester,
      size: const Size(320, 900),
      locale: const Locale('ar'),
    );
    expect(tester.takeException(), isNull);
    expect(
      Directionality.of(tester.element(find.byType(Scaffold))),
      TextDirection.rtl,
    );
    final Rect first = tester.getRect(
      find.byKey(const ValueKey<String>('study-tool-flashcards')),
    );
    final Rect second = tester.getRect(
      find.byKey(const ValueKey<String>('study-tool-errors')),
    );
    expect(first.top, closeTo(second.top, 1.0));
    expect(first.left, greaterThan(second.left));
  });

  testWidgets('study tools cards keep their original navigation callbacks',
      (WidgetTester tester) async {
    await pumpTools(tester, size: const Size(430, 900));
    await tester.tap(
      find.byKey(const ValueKey<String>('study-tool-flashcards')),
    );
    await pumpUntil(tester, find.byType(SubjectPickerScreen));
    expect(find.byType(SubjectPickerScreen), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.binding.handlePopRoute();
    await tester.pump();
    await pumpUntil(
      tester,
      find.byKey(const ValueKey<String>('study-tool-smart_review')),
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('study-tool-smart_review')),
    );
    await pumpUntil(tester, find.byType(SubjectPickerScreen));
    expect(find.byType(SubjectPickerScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
