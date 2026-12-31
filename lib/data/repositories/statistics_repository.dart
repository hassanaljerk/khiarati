import '../database/app_database.dart';
import '../../domain/entities/bank_overview.dart';
import '../../domain/entities/statistics.dart';
import 'bank_repository.dart';

/// Computes every figure shown on the Progress screen from stored rows.
/// Passing [bankId] scopes every figure to one subject while preserving each
/// subject's independent records; null summarizes all subjects.
class StatisticsRepository {
  StatisticsRepository(this._appDatabase, this._banks);

  final AppDatabase _appDatabase;
  final BankRepository _banks;

  Future<StatisticsSnapshot> snapshot({
    DateTime? now,
    int recentDays = 7,
    int weakLimit = 8,
    int? bankId,
  }) async {
    final DateTime moment = now ?? DateTime.now();
    final List<BankOverview> allBanks = await _banks.overviews();
    final List<BankOverview> banks = bankId == null
        ? allBanks
        : allBanks.where((BankOverview b) => b.bankId == bankId).toList();

    final List<Map<String, Object?>> globalRows =
        await _appDatabase.db.rawQuery('''
      WITH fq AS (
        SELECT q.id AS id FROM questions q
        WHERE q.is_deleted = 0 AND (? IS NULL OR q.bank_id = ?)
      )
      SELECT
        (SELECT COUNT(*) FROM banks b
           WHERE ? IS NULL OR b.id = ?) AS banks,
        (SELECT COUNT(*) FROM fq) AS total,
        (SELECT COUNT(*) FROM question_stats s
           JOIN fq ON fq.id = s.question_id
           WHERE s.is_mastered = 1) AS mastered,
        (SELECT COUNT(*) FROM question_stats s
           JOIN fq ON fq.id = s.question_id
           WHERE s.correct_attempts > 0) AS initial_mastery,
        (SELECT COUNT(*) FROM question_stats s
           JOIN fq ON fq.id = s.question_id
           WHERE s.total_attempts > 0) AS attempted,
        (SELECT COALESCE(SUM(s.total_attempts), 0) FROM question_stats s
           JOIN fq ON fq.id = s.question_id) AS attempts,
        (SELECT COALESCE(SUM(s.correct_attempts), 0) FROM question_stats s
           JOIN fq ON fq.id = s.question_id) AS correct,
        (SELECT COALESCE(SUM(s.incorrect_attempts), 0) FROM question_stats s
           JOIN fq ON fq.id = s.question_id) AS incorrect
    ''', <Object?>[bankId, bankId, bankId, bankId]);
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
      bankId: bankId,
    );
    final List<WeakQuestion> weak = await _weakQuestions(
      weakLimit,
      bankId: bankId,
    );
    final List<WeakTopic> weakTopics = await _weakTopics(
      weakLimit,
      bankId: bankId,
    );
    final List<PerformanceBreakdown> subjectBreakdown =
        await _groupedBreakdown(byMaterial: true, bankId: bankId);
    final List<PerformanceBreakdown> questionTypeBreakdown =
        await _groupedBreakdown(byMaterial: false, bankId: bankId);
    final List<Map<String, Object?>> examRows = await _appDatabase.db.rawQuery(
      'SELECT COUNT(*) AS count FROM exams WHERE (? IS NULL OR bank_id = ?)',
      <Object?>[bankId, bankId],
    );
    final int completedExams =
        examRows.isEmpty ? 0 : (examRows.first['count'] as int?) ?? 0;

    return StatisticsSnapshot(
      global: global,
      banks: banks,
      recentActivity: activity,
      weakQuestions: weak,
      weakTopics: weakTopics,
      subjectBreakdown: subjectBreakdown,
      questionTypeBreakdown: questionTypeBreakdown,
      completedExams: completedExams,
    );
  }

  /// Aggregate figures for one subject (material) across all of its banks.
  Future<GlobalStatistics> materialTotals(int materialId) async {
    final List<Map<String, Object?>> rows = await _appDatabase.db.rawQuery('''
      WITH fq AS (
        SELECT q.id AS id
        FROM questions q
        JOIN banks b ON b.id = q.bank_id
        WHERE q.is_deleted = 0 AND b.material_id = ?
      )
      SELECT
        (SELECT COUNT(*) FROM banks WHERE material_id = ?) AS banks,
        (SELECT COUNT(*) FROM fq) AS total,
        (SELECT COUNT(*) FROM question_stats s
           JOIN fq ON fq.id = s.question_id
           WHERE s.is_mastered = 1) AS mastered,
        (SELECT COUNT(*) FROM question_stats s
           JOIN fq ON fq.id = s.question_id
           WHERE s.correct_attempts > 0) AS initial_mastery,
        (SELECT COUNT(*) FROM question_stats s
           JOIN fq ON fq.id = s.question_id
           WHERE s.total_attempts > 0) AS attempted,
        (SELECT COALESCE(SUM(s.total_attempts), 0) FROM question_stats s
           JOIN fq ON fq.id = s.question_id) AS attempts,
        (SELECT COALESCE(SUM(s.correct_attempts), 0) FROM question_stats s
           JOIN fq ON fq.id = s.question_id) AS correct,
        (SELECT COALESCE(SUM(s.incorrect_attempts), 0) FROM question_stats s
           JOIN fq ON fq.id = s.question_id) AS incorrect
    ''', <Object?>[materialId, materialId]);
    final Map<String, Object?> g =
        rows.isEmpty ? const <String, Object?>{} : rows.first;
    final int total = (g['total'] as int?) ?? 0;
    final int mastered = (g['mastered'] as int?) ?? 0;
    final int attempted = (g['attempted'] as int?) ?? 0;
    return GlobalStatistics(
      totalBanks: (g['banks'] as int?) ?? 0,
      totalQuestions: total,
      masteredQuestions: mastered,
      initialMasteryQuestions: (g['initial_mastery'] as int?) ?? 0,
      unmasteredQuestions: (total - mastered).clamp(0, total),
      unansweredQuestions: (total - attempted).clamp(0, total),
      totalAttempts: (g['attempts'] as int?) ?? 0,
      correctAttempts: (g['correct'] as int?) ?? 0,
      incorrectAttempts: (g['incorrect'] as int?) ?? 0,
    );
  }

  Future<List<PerformanceBreakdown>> _groupedBreakdown({
    required bool byMaterial,
    int? bankId,
  }) async {
    final String keyExpr = byMaterial ? 'b.material_id' : 'b.question_type';
    final String labelExpr = byMaterial
        ? "COALESCE(NULLIF(TRIM(m.title), ''), b.title)"
        : 'b.question_type';
    final List<Map<String, Object?>> rows = await _appDatabase.db.rawQuery(
      '''
      SELECT
        $labelExpr AS label,
        COUNT(DISTINCT q.id) AS total,
        COUNT(DISTINCT CASE WHEN s.total_attempts > 0 THEN q.id END)
            AS attempted,
        COALESCE(SUM(CASE WHEN s.is_mastered = 1 THEN 1 ELSE 0 END), 0)
            AS mastered,
        COALESCE(SUM(CASE WHEN s.correct_attempts > 0 THEN 1 ELSE 0 END), 0)
            AS initial_mastery,
        COALESCE(SUM(s.total_attempts), 0) AS attempts,
        COALESCE(SUM(s.correct_attempts), 0) AS correct,
        COALESCE(SUM(s.incorrect_attempts), 0) AS incorrect
      FROM questions q
      JOIN banks b ON b.id = q.bank_id
      LEFT JOIN materials m ON m.id = b.material_id
      LEFT JOIN question_stats s ON s.question_id = q.id
      WHERE q.is_deleted = 0 AND (? IS NULL OR b.id = ?)
      GROUP BY $keyExpr, $labelExpr
      ORDER BY total DESC, label ASC
    ''',
      <Object?>[bankId, bankId],
    );
    return rows
        .map(
          (Map<String, Object?> row) => PerformanceBreakdown(
            label: (row['label'] as String?) ?? '',
            totalQuestions: (row['total'] as int?) ?? 0,
            attemptedQuestions: (row['attempted'] as int?) ?? 0,
            masteredQuestions: (row['mastered'] as int?) ?? 0,
            initialMasteryQuestions: (row['initial_mastery'] as int?) ?? 0,
            totalAttempts: (row['attempts'] as int?) ?? 0,
            correctAttempts: (row['correct'] as int?) ?? 0,
            incorrectAttempts: (row['incorrect'] as int?) ?? 0,
          ),
        )
        .toList(growable: false);
  }

  Future<List<DailyActivity>> _recentActivity(
    DateTime now,
    int recentDays, {
    int? bankId,
  }) async {
    final DateTime startOfToday = DateTime(now.year, now.month, now.day);
    final DateTime firstDay = startOfToday.subtract(
      Duration(days: recentDays - 1),
    );

    final List<Map<String, Object?>> rows = await _appDatabase.db.rawQuery(
      '''
      SELECT a.attempted_at AS attempted_at, a.is_correct AS is_correct
      FROM attempts a
      JOIN questions q ON q.id = a.question_id AND q.is_deleted = 0
      WHERE a.attempted_at >= ? AND (? IS NULL OR q.bank_id = ?)
    ''',
      <Object?>[firstDay.millisecondsSinceEpoch, bankId, bankId],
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

  Future<List<WeakTopic>> _weakTopics(int limit, {int? bankId}) async {
    final List<Map<String, Object?>> rows = await _appDatabase.db.rawQuery(
      '''
      SELECT
        COALESCE(NULLIF(TRIM(q.topic), ''), l.title, b.title) AS topic,
        b.id AS bank_id,
        b.title AS bank_title,
        GROUP_CONCAT(q.id) AS ids,
        COUNT(*) AS total,
        SUM(CASE WHEN s.is_mastered = 1 THEN 1 ELSE 0 END) AS mastered,
        SUM(CASE WHEN s.correct_attempts > 0
                 THEN 1 ELSE 0 END) AS initial_mastery,
        COALESCE(SUM(s.incorrect_attempts), 0) AS incorrect,
        COALESCE(SUM(s.total_attempts), 0) AS attempts,
        COALESCE(SUM(s.correct_attempts), 0) AS correct
      FROM questions q
      JOIN banks b ON b.id = q.bank_id
      LEFT JOIN lectures l ON l.id = q.lecture_id
      LEFT JOIN question_stats s ON s.question_id = q.id
      WHERE q.is_deleted = 0 AND (? IS NULL OR q.bank_id = ?)
      GROUP BY COALESCE(NULLIF(TRIM(q.topic), ''), l.title, b.title),
               b.id, b.title
      HAVING COALESCE(SUM(s.incorrect_attempts), 0) > 0
      ORDER BY incorrect DESC, attempts DESC, topic ASC
      LIMIT ?
    ''',
      <Object?>[bankId, bankId, limit],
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

  Future<List<WeakQuestion>> _weakQuestions(int limit, {int? bankId}) async {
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
      WHERE q.is_deleted = 0 AND s.incorrect_attempts > 0
        AND (? IS NULL OR q.bank_id = ?)
      ORDER BY s.incorrect_attempts DESC, s.total_attempts DESC, q.id ASC
      LIMIT ?
    ''',
      <Object?>[bankId, bankId, limit],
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
