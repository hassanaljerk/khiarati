import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/domain/entities/term.dart';
import 'package:khiarati/features/study_tools/terms_practice_screen.dart';
import 'package:khiarati/l10n/app_localizations.dart';

void main() {
  testWidgets('default English term writing prompts Arabic and accepts English',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const <LocalizationsDelegate<Object>>[
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: const TermsPracticeScreen(
          bankTitle: 'Unit 1',
          terms: <Term>[
            Term(bankId: 1, termAr: 'كتاب', termEn: 'book'),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('كتاب'), findsOneWidget);
    final TextField field = tester.widget<TextField>(
      find.byKey(const ValueKey<String>('term-answer-field')),
    );
    expect(field.textDirection, TextDirection.ltr);

    await tester.enterText(
      find.byKey(const ValueKey<String>('term-answer-field')),
      'book',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey<String>('term-check')));
    await tester.pumpAndSettle();
    expect(find.text('Correct spelling!'), findsOneWidget);
  });
}
