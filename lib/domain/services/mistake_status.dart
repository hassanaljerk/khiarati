import '../entities/question_stats.dart';

/// Pure helpers for the active Mistakes Notebook.
///
/// The notebook is not a historical archive. A question is an active
/// unreviewed mistake while its current incorrect streak is positive:
/// answering wrong increments [QuestionStats.consecutiveIncorrect], and any
/// later correct answer resets it to zero. Cumulative attempt counters are
/// never changed by these helpers.
class MistakeStatus {
  const MistakeStatus._();

  static bool isUnreviewed(QuestionStats? stats) =>
      stats != null && stats.consecutiveIncorrect > 0;

  /// Active unreviewed mistakes as a rounded percentage of active questions in
  /// the bank. This is the notebook's separate "mistake percentage"; it is not
  /// the study-progress percentage shown elsewhere.
  static int mistakePercent({required int unreviewed, required int total}) {
    if (total <= 0 || unreviewed <= 0) return 0;
    final int clamped = unreviewed > total ? total : unreviewed;
    return ((clamped / total) * 100).round().clamp(0, 100).toInt();
  }

  /// Completed share used by the green/red visual bar: green represents
  /// resolved questions, red represents active unreviewed mistakes.
  static double completedFraction({
    required int unreviewed,
    required int total,
  }) {
    if (total <= 0) return 0;
    final int clamped = unreviewed.clamp(0, total);
    return ((total - clamped) / total).clamp(0.0, 1.0).toDouble();
  }
}
