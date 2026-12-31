import 'bank_overview.dart';
import 'progress_breakdown.dart';
import '../services/readiness_calculator.dart';

/// Aggregate figures for the whole library. Every value is measured from stored
/// rows; nothing here is hardcoded or estimated.
class GlobalStatistics {
  const GlobalStatistics({
    required this.totalBanks,
    required this.totalQuestions,
    required this.masteredQuestions,
    required this.initialMasteryQuestions,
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
        initialMasteryQuestions = 0,
        unmasteredQuestions = 0,
        unansweredQuestions = 0,
        totalAttempts = 0,
        correctAttempts = 0,
        incorrectAttempts = 0;

  final int totalBanks;
  final int totalQuestions;
  final int masteredQuestions;

  /// Questions answered correctly at least once (principle mastery),
  /// independent of full mastery.
  final int initialMasteryQuestions;

  final int unmasteredQuestions;
  final int unansweredQuestions;
  final int totalAttempts;
  final int correctAttempts;
  final int incorrectAttempts;

  int get remainingQuestions => unmasteredQuestions;

  /// Two independent mastery indicators and their arithmetic-average combined
  /// mastery score.
  ProgressBreakdown get progressBreakdown => ProgressBreakdown.fromCounts(
        total: totalQuestions,
        mastered: masteredQuestions,
        initialMastery: initialMasteryQuestions,
      );

  /// Correct share of all attempts, 0..1.
  double get accuracy =>
      totalAttempts == 0 ? 0 : correctAttempts / totalAttempts;

  /// Full mastery share of all questions, 0..1.
  double get masteryRate => progressBreakdown.fullMasteryFraction;

  /// Principle mastery share of all questions, 0..1.
  double get initialMasteryRate => progressBreakdown.principleMasteryFraction;

  /// Combined mastery, 0..1: arithmetic average of the two mastery rates.
  double get overallProgressRate => progressBreakdown.combinedMasteryFraction;

  /// Exam readiness from mastery, coverage and accuracy.
  ReadinessMetrics get readiness => const ReadinessCalculator().compute(
        totalQuestions: totalQuestions,
        masteredQuestions: masteredQuestions,
        attemptedQuestions: totalQuestions - unansweredQuestions,
        totalAttempts: totalAttempts,
        correctAttempts: correctAttempts,
      );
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

/// A topic (or lecture/subject group) where the student has made mistakes.
class WeakTopic {
  const WeakTopic({
    required this.topic,
    required this.bankId,
    required this.bankTitle,
    required this.questionIds,
    required this.totalQuestions,
    required this.masteredQuestions,
    required this.initialMasteryQuestions,
    required this.incorrectAttempts,
    required this.totalAttempts,
    required this.correctAttempts,
  });

  final String topic;
  final int bankId;
  final String bankTitle;
  final List<int> questionIds;
  final int totalQuestions;
  final int masteredQuestions;
  final int initialMasteryQuestions;
  final int incorrectAttempts;
  final int totalAttempts;
  final int correctAttempts;

  ProgressBreakdown get progressBreakdown => ProgressBreakdown.fromCounts(
        total: totalQuestions,
        mastered: masteredQuestions,
        initialMastery: initialMasteryQuestions,
      );

  double get accuracy =>
      totalAttempts == 0 ? 0 : correctAttempts / totalAttempts;
}

/// Aggregate performance for one grouped dimension (material or question
/// type), calculated from stored questions and attempt records.
class PerformanceBreakdown {
  const PerformanceBreakdown({
    required this.label,
    required this.totalQuestions,
    required this.attemptedQuestions,
    required this.masteredQuestions,
    required this.initialMasteryQuestions,
    required this.totalAttempts,
    required this.correctAttempts,
    required this.incorrectAttempts,
  });

  final String label;
  final int totalQuestions;
  final int attemptedQuestions;
  final int masteredQuestions;
  final int initialMasteryQuestions;
  final int totalAttempts;
  final int correctAttempts;
  final int incorrectAttempts;

  double get accuracy =>
      totalAttempts == 0 ? 0 : correctAttempts / totalAttempts;

  ProgressBreakdown get progressBreakdown => ProgressBreakdown.fromCounts(
        total: totalQuestions,
        mastered: masteredQuestions,
        initialMastery: initialMasteryQuestions,
      );

  double get progress => progressBreakdown.overallFraction;
}

/// Everything the Statistics screen renders, gathered in one place.
class StatisticsSnapshot {
  const StatisticsSnapshot({
    required this.global,
    required this.banks,
    required this.recentActivity,
    required this.weakQuestions,
    this.weakTopics = const <WeakTopic>[],
    this.subjectBreakdown = const <PerformanceBreakdown>[],
    this.questionTypeBreakdown = const <PerformanceBreakdown>[],
    this.completedExams = 0,
  });

  const StatisticsSnapshot.empty()
      : global = const GlobalStatistics.empty(),
        banks = const <BankOverview>[],
        recentActivity = const <DailyActivity>[],
        weakQuestions = const <WeakQuestion>[],
        weakTopics = const <WeakTopic>[],
        subjectBreakdown = const <PerformanceBreakdown>[],
        questionTypeBreakdown = const <PerformanceBreakdown>[],
        completedExams = 0;

  final GlobalStatistics global;
  final List<BankOverview> banks;
  final List<DailyActivity> recentActivity;
  final List<WeakQuestion> weakQuestions;
  final List<WeakTopic> weakTopics;
  final List<PerformanceBreakdown> subjectBreakdown;
  final List<PerformanceBreakdown> questionTypeBreakdown;

  /// Total number of completed timed exams in the selected scope (all exams,
  /// not capped by the recent-history display limit).
  final int completedExams;
}
