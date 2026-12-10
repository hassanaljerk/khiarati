import 'bank_overview.dart';

/// Aggregate figures for the whole library. Every value is measured from stored
/// rows; nothing here is hardcoded or estimated.
class GlobalStatistics {
  const GlobalStatistics({
    required this.totalBanks,
    required this.totalQuestions,
    required this.masteredQuestions,
    required this.unmasteredQuestions,
    required this.unansweredQuestions,
    required this.totalAttempts,
    required this.correctAttempts,
    required this.incorrectAttempts,
  });

  const GlobalStatistics.empty()
      : totalBanks = 0,
        totalQuestions = 0,
        masteredQuestions = 0,
        unmasteredQuestions = 0,
        unansweredQuestions = 0,
        totalAttempts = 0,
        correctAttempts = 0,
        incorrectAttempts = 0;

  final int totalBanks;
  final int totalQuestions;
  final int masteredQuestions;
  final int unmasteredQuestions;
  final int unansweredQuestions;
  final int totalAttempts;
  final int correctAttempts;
  final int incorrectAttempts;

  int get remainingQuestions => unmasteredQuestions;

  /// Correct share of all attempts, 0..1.
  double get accuracy =>
      totalAttempts == 0 ? 0 : correctAttempts / totalAttempts;

  /// Mastered share of all questions, 0..1.
  double get masteryRate =>
      totalQuestions == 0 ? 0 : masteredQuestions / totalQuestions;
}

/// Attempts on one calendar day, for the recent-activity chart.
class DailyActivity {
  const DailyActivity({
    required this.date,
    required this.attempts,
    required this.correct,
  });

  final DateTime date;
  final int attempts;
  final int correct;

  int get incorrect => attempts - correct;
}

/// A question the student gets wrong most often. Used by Statistics →
/// "Questions requiring more practice".
class WeakQuestion {
  const WeakQuestion({
    required this.questionId,
    required this.questionText,
    required this.bankTitle,
    required this.incorrectAttempts,
    required this.totalAttempts,
  });

  final int questionId;
  final String questionText;
  final String bankTitle;
  final int incorrectAttempts;
  final int totalAttempts;

  double get accuracy => totalAttempts == 0
      ? 0
      : (totalAttempts - incorrectAttempts) / totalAttempts;
}

/// Everything the Statistics screen renders, gathered in one place.
class StatisticsSnapshot {
  const StatisticsSnapshot({
    required this.global,
    required this.banks,
    required this.recentActivity,
    required this.weakQuestions,
  });

  const StatisticsSnapshot.empty()
      : global = const GlobalStatistics.empty(),
        banks = const <BankOverview>[],
        recentActivity = const <DailyActivity>[],
        weakQuestions = const <WeakQuestion>[];

  final GlobalStatistics global;
  final List<BankOverview> banks;
  final List<DailyActivity> recentActivity;
  final List<WeakQuestion> weakQuestions;
}
