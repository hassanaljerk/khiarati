import '../database/app_database.dart';
import '../../domain/entities/bank_overview.dart';
import '../../domain/entities/statistics.dart';
import 'bank_repository.dart';

/// Computes every figure shown on the Statistics screen from stored rows.
///
/// There are no synthetic or hardcoded numbers anywhere in the pipeline: this
/// is the only place the dashboard reads from.
class StatisticsRepository {
  StatisticsRepository(this._appDatabase, this._banks);

  final AppDatabase _appDatabase;
  final BankRepository _banks;

  Future<StatisticsSnapshot> snapshot({
    DateTime? now,
    int recentDays = 7,
    int weakLimit = 8,
  }) async {
    final DateTime moment = now ?? DateTime.now();
    final List<BankOverview> banks = await _banks.overviews();

    final List<Map<String, Object?>> globalRows =
        await _appDatabase.db.rawQuery('''
      SELECT
        (SELECT COUNT(*) FROM banks) AS banks,
        (SELECT COUNT(*) FROM questions) AS total,
        (SELECT COUNT(*) FROM question_stats WHERE is_mastered = 1) AS mastered,
        (SELECT COUNT(*) FROM question_stats
           WHERE is_mastered = 0 AND correct_attempts > 0) AS initial_mastery,
        (SELECT COUNT(*) FROM question_stats WHERE total_attempts > 0) AS attempted,
        (SELECT COALESCE(SUM(total_attempts), 0) FROM question_stats) AS attempts,
        (SELECT COALESCE(SUM(correct_attempts), 0) FROM question_stats) AS correct,
        (SELECT COALESCE(SUM(incorrect_attempts), 0) FROM question_stats) AS incorrect
    ''');
    final Map<String, Object?> g =
        globalRows.isEmpty ? const <String, Object?>{} : globalRows.first;

    final int total = (g['total'] as int?) ?? 0;
    final int mastered = (g['mastered'] as int?) ?? 0;
    final int initialMastery = (g['initial_mastery'] as int?) ?? 0;
    final int attempted = (g['attempted'] as int?) ?? 0;

    final GlobalStatistics global = GlobalStatistics(
      totalBanks: (g['banks'] as int?) ?? 0,
      totalQuestions: total,
      masteredQuestions: mastered,
      initialMasteryQuestions: initialMastery,
      unmasteredQuestions: (total - mastered).clamp(0, total),
      unansweredQuestions: (total - attempted).clamp(0, total),
      totalAttempts: (g['attempts'] as int?) ?? 0,
      correctAttempts: (g['correct'] as int?) ?? 0,
      incorrectAttempts: (g['incorrect'] as int?) ?? 0,
    );

    final List<DailyActivity> activity = await _recentActivity(
      moment,
      recentDays,
    );
    final List<WeakQuestion> weak = await _weakQuestions(weakLimit);
    final List<WeakTopic> weakTopics = await _weakTopics(weakLimit);

    return StatisticsSnapshot(
      global: global,
      banks: banks,
      recentActivity: activity,
      weakQuestions: weak,
      weakTopics: weakTopics,
    );
  }

  Future<List<DailyActivity>> _recentActivity(
    DateTime now,
    int recentDays,
  ) async {
    final DateTime startOfToday = DateTime(now.year, now.month, now.day);
    final DateTime firstDay = startOfToday.subtract(
      Duration(days: recentDays - 1),
    );

    final List<Map<String, Object?>> rows = await _appDatabase.db.query(
      'attempts',
      columns: <String>['attempted_at', 'is_correct'],
      where: 'attempted_at >= ?',
      whereArgs: <Object?>[firstDay.millisecondsSinceEpoch],
    );

    final Map<int, int> attemptsByDay = <int, int>{};
    final Map<int, int> correctByDay = <int, int>{};
    for (final Map<String, Object?> row in rows) {
      final int stamp = (row['attempted_at'] as int?) ?? 0;
      final DateTime date = DateTime.fromMillisecondsSinceEpoch(stamp);
      final int key = DateTime(
        date.year,
        date.month,
        date.day,
      ).millisecondsSinceEpoch;
      attemptsByDay[key] = (attemptsByDay[key] ?? 0) + 1;
      if (((row['is_correct'] as int?) ?? 0) == 1) {
        correctByDay[key] = (correctByDay[key] ?? 0) + 1;
      }
    }

    final List<DailyActivity> days = <DailyActivity>[];
    for (int i = 0; i < recentDays; i++) {
      final DateTime day = firstDay.add(Duration(days: i));
      final int key = day.millisecondsSinceEpoch;
      days.add(
        DailyActivity(
          date: day,
          attempts: attemptsByDay[key] ?? 0,
          correct: correctByDay[key] ?? 0,
        ),
      );
    }
    return days;
  }

  Future<List<WeakTopic>> _weakTopics(int limit) async {
    final List<Map<String, Object?>> rows = await _appDatabase.db.rawQuery(
      '''
      SELECT
        COALESCE(NULLIF(TRIM(q.topic), ''), l.title, b.title) AS topic,
        b.id AS bank_id,
        b.title AS bank_title,
        GROUP_CONCAT(q.id) AS ids,
        COUNT(*) AS total,
        SUM(CASE WHEN s.is_mastered = 1 THEN 1 ELSE 0 END) AS mastered,
        SUM(CASE WHEN s.is_mastered = 0 AND s.correct_attempts > 0
                 THEN 1 ELSE 0 END) AS initial_mastery,
        COALESCE(SUM(s.incorrect_attempts), 0) AS incorrect,
        COALESCE(SUM(s.total_attempts), 0) AS attempts,
        COALESCE(SUM(s.correct_attempts), 0) AS correct
      FROM questions q
      JOIN banks b ON b.id = q.bank_id
      LEFT JOIN lectures l ON l.id = q.lecture_id
      LEFT JOIN question_stats s ON s.question_id = q.id
      GROUP BY COALESCE(NULLIF(TRIM(q.topic), ''), l.title, b.title),
               b.id, b.title
      HAVING COALESCE(SUM(s.incorrect_attempts), 0) > 0
      ORDER BY incorrect DESC, attempts DESC, topic ASC
      LIMIT ?
    ''',
      <Object?>[limit],
    );

    return rows.map((Map<String, Object?> row) {
      final String rawIds = (row['ids'] as String?) ?? '';
      final List<int> ids = <int>[
        for (final String part in rawIds.split(','))
          if (int.tryParse(part.trim()) != null) int.parse(part.trim()),
      ];
      return WeakTopic(
        topic: (row['topic'] as String?) ?? '',
        bankId: (row['bank_id'] as int?) ?? 0,
        bankTitle: (row['bank_title'] as String?) ?? '',
        questionIds: ids,
        totalQuestions: (row['total'] as int?) ?? 0,
        masteredQuestions: (row['mastered'] as int?) ?? 0,
        initialMasteryQuestions: (row['initial_mastery'] as int?) ?? 0,
        incorrectAttempts: (row['incorrect'] as int?) ?? 0,
        totalAttempts: (row['attempts'] as int?) ?? 0,
        correctAttempts: (row['correct'] as int?) ?? 0,
      );
    }).toList(growable: false);
  }

  Future<List<WeakQuestion>> _weakQuestions(int limit) async {
    final List<Map<String, Object?>> rows = await _appDatabase.db.rawQuery(
      '''
      SELECT
        q.id AS id,
        q.text AS text,
        b.title AS bank_title,
        s.incorrect_attempts AS incorrect,
        s.total_attempts AS total
      FROM question_stats s
      JOIN questions q ON q.id = s.question_id
      JOIN banks b ON b.id = q.bank_id
      WHERE s.incorrect_attempts > 0
      ORDER BY s.incorrect_attempts DESC, s.total_attempts DESC, q.id ASC
      LIMIT ?
    ''',
      <Object?>[limit],
    );

    return rows
        .map(
          (Map<String, Object?> row) => WeakQuestion(
            questionId: row['id'] as int,
            questionText: (row['text'] as String?) ?? '',
            bankTitle: (row['bank_title'] as String?) ?? '',
            incorrectAttempts: (row['incorrect'] as int?) ?? 0,
            totalAttempts: (row['total'] as int?) ?? 0,
          ),
        )
        .toList(growable: false);
  }
}
