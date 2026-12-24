import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/app/providers.dart';
import 'package:khiarati/data/database/app_database.dart';
import 'package:khiarati/data/repositories/question_repository.dart';
import 'package:khiarati/domain/entities/app_preferences.dart';
import 'package:khiarati/domain/entities/app_settings.dart';
import 'package:khiarati/domain/entities/question.dart';
import 'package:khiarati/domain/entities/question_type.dart';
import 'package:khiarati/domain/entities/study_mode.dart';
import 'package:khiarati/features/quiz/quiz_screen.dart';
import 'package:khiarati/l10n/app_localizations.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late Directory dir;
  late AppDatabase database;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('khiarati_quiz_race');
    database = await AppDatabase.open(
      factory: databaseFactoryFfiNoIsolate,
      path: p.join(dir.path, 'quiz_race.db'),
    );
  });

  tearDown(() async {
    await database.close();
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  Future<void> pumpUntil(
    WidgetTester tester,
    Finder finder, {
    int maxFrames = 200,
    Duration step = const Duration(milliseconds: 16),
  }) async {
    for (int i = 0; i < maxFrames; i++) {
      if (finder.evaluate().isNotEmpty) return;
      await tester.pump(step);
    }
  }

  Future<void> pumpFrames(WidgetTester tester) async {
    for (int i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  Question question(int id, String text) {
    return Question(
      id: id,
      bankId: 1,
      externalId: 'q$id',
      text: text,
      options: const <QuestionOption>[
        QuestionOption(position: 0, text: 'A'),
        QuestionOption(position: 1, text: 'B'),
      ],
      correctAnswerIndex: 0,
    );
  }

  Future<void> pumpQuiz(
    WidgetTester tester,
    _ControlledQuestionRepository repository,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(database),
          questionRepositoryProvider.overrideWithValue(repository),
          bootstrapSettingsProvider.overrideWithValue(
            const AppSettings(language: AppLanguage.english),
          ),
        ],
        child: const MaterialApp(
          locale: Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: <LocalizationsDelegate<Object>>[
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: QuizScreen(
            bankId: 1,
            bankTitle: 'Race Bank',
            mode: StudyMode.allQuestions,
            randomOrder: false,
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('older success after newer success keeps the newer data', (
    WidgetTester tester,
  ) async {
    final _ControlledQuestionRepository repository =
        _ControlledQuestionRepository(database);
    addTearDown(repository.completeAllPending);
    await pumpQuiz(tester, repository);
    expect(repository.requests, hasLength(1));

    final QuizScreenState state = tester.state<QuizScreenState>(
      find.byType(QuizScreen),
    );
    state.reloadForTesting();
    await tester.pump();
    expect(repository.requests, hasLength(2));

    repository.requests[1].complete(<Question>[question(2, 'Newer question')]);
    await pumpUntil(tester, find.text('Newer question'));
    expect(find.text('Newer question'), findsOneWidget);
    expect(state.errorForTesting, isNull);
    expect(state.loadingForTesting, isFalse);

    repository.requests[0].complete(<Question>[question(1, 'Older question')]);
    await pumpFrames(tester);

    expect(find.text('Newer question'), findsOneWidget);
    expect(find.text('Older question'), findsNothing);
    expect(state.errorForTesting, isNull);
    expect(state.loadingForTesting, isFalse);
  });

  testWidgets('older failure after newer success does not replace success', (
    WidgetTester tester,
  ) async {
    final _ControlledQuestionRepository repository =
        _ControlledQuestionRepository(database);
    addTearDown(repository.completeAllPending);
    await pumpQuiz(tester, repository);

    final QuizScreenState state = tester.state<QuizScreenState>(
      find.byType(QuizScreen),
    );
    state.reloadForTesting();
    await tester.pump();
    expect(repository.requests, hasLength(2));

    repository.requests[1].complete(<Question>[question(2, 'Newer question')]);
    await pumpUntil(tester, find.text('Newer question'));
    expect(find.text('Newer question'), findsOneWidget);

    repository.requests[0].completeError(StateError('older failed'));
    await pumpFrames(tester);

    expect(find.text('Newer question'), findsOneWidget);
    expect(find.text('Something went wrong'), findsNothing);
    expect(state.errorForTesting, isNull);
    expect(state.loadingForTesting, isFalse);
  });

  testWidgets('older success after newer failure does not replace the error', (
    WidgetTester tester,
  ) async {
    final _ControlledQuestionRepository repository =
        _ControlledQuestionRepository(database);
    addTearDown(repository.completeAllPending);
    await pumpQuiz(tester, repository);

    final QuizScreenState state = tester.state<QuizScreenState>(
      find.byType(QuizScreen),
    );
    state.reloadForTesting();
    await tester.pump();
    expect(repository.requests, hasLength(2));

    final StateError newerError = StateError('newer failed');
    repository.requests[1].completeError(newerError);
    await pumpUntil(tester, find.text('Something went wrong'));
    expect(identical(state.errorForTesting, newerError), isTrue);
    expect(state.loadingForTesting, isFalse);

    repository.requests[0].complete(<Question>[question(1, 'Older question')]);
    await pumpFrames(tester);

    expect(identical(state.errorForTesting, newerError), isTrue);
    expect(find.text('Something went wrong'), findsOneWidget);
    expect(find.text('Older question'), findsNothing);
    expect(state.loadingForTesting, isFalse);
  });

  testWidgets('older failure after newer failure keeps the newer error', (
    WidgetTester tester,
  ) async {
    final _ControlledQuestionRepository repository =
        _ControlledQuestionRepository(database);
    addTearDown(repository.completeAllPending);
    await pumpQuiz(tester, repository);

    final QuizScreenState state = tester.state<QuizScreenState>(
      find.byType(QuizScreen),
    );
    state.reloadForTesting();
    await tester.pump();
    expect(repository.requests, hasLength(2));

    final StateError newerError = StateError('newer failed');
    repository.requests[1].completeError(newerError);
    await pumpUntil(tester, find.text('Something went wrong'));
    expect(identical(state.errorForTesting, newerError), isTrue);

    final StateError olderError = StateError('older failed');
    repository.requests[0].completeError(olderError);
    await pumpFrames(tester);

    expect(identical(state.errorForTesting, newerError), isTrue);
    expect(identical(state.errorForTesting, olderError), isFalse);
    expect(find.text('Something went wrong'), findsOneWidget);
    expect(state.loadingForTesting, isFalse);
  });
}

class _ControlledQuestionRepository extends QuestionRepository {
  _ControlledQuestionRepository(super.database);

  final List<Completer<List<Question>>> requests =
      <Completer<List<Question>>>[];

  @override
  Future<List<Question>> getByBank(
    int bankId, {
    bool includeDeleted = false,
    QuestionType? type,
  }) {
    final Completer<List<Question>> completer = Completer<List<Question>>();
    requests.add(completer);
    return completer.future;
  }

  void completeAllPending() {
    for (final Completer<List<Question>> completer in requests) {
      if (!completer.isCompleted) {
        completer.complete(const <Question>[]);
      }
    }
  }
}
