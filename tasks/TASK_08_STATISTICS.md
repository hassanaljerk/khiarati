# TASK_08 — Statistics

## Objective
Keep detailed statistics exclusively in the dedicated Statistics destination,
organize into understandable sections, and reuse real stored calculations.

## Relevant files / screens
- `lib/features/statistics/statistics_screen.dart`
- `lib/features/subjects/subject_stats_screen.dart`
- `lib/data/repositories/statistics_repository.dart`
- `lib/domain/entities/statistics.dart`
- `lib/l10n/app_en.arb`, `lib/l10n/app_ar.arb`
- `test/widget/statistics_and_session_lifecycle_test.dart`

## Required behavior
- Home contains only overall progress; Statistics tab retains all detailed
  metrics and scope picker (All subjects / one subject).
- Organize into sections: Today, Overall summary, Performance by subject/type,
  Recent activity/trends, Study history. Preserve all existing metrics
  (questions, mastered, attempts, correct/incorrect, accuracy, breakdowns,
  activity, trends, exam history).
- Add only metrics grounded in storage: questions answered today from
  `attempts.attempted_at`; total questions answered already exists; accuracy;
  exam session count/history exists. Do not fabricate total/today/week study
  time because no persisted all-session duration store exists; document this
  limitation and show existing exam time/history if applicable.
- Preserve progress by subject and question type calculations from repository;
  do not calculate from incomplete/unrelated data.
- Fix empty-state retry/action bugs and ensure loading/error states localized;
  keep scope selection and deep links to subject stats/workspace compatible.

## Must not change
- Existing statistics SQL correctness/history tables; no schema migration; no
  fabricated demo values; no moving detailed stats back to Home.

## Acceptance criteria
- Statistics remains separate destination, organized sections, real values,
  scope filtering; no detailed statistics on Home; unavailable study-time
  metrics explicitly documented rather than invented.

## Required tests / verification
- Widget tests for sections, scope filtering, empty/loading/error states,
  today's answered count; preserve existing statistics/session lifecycle tests.
- Repository unit/integration tests for any added SQL metrics.

## Dependencies
TASK_00, TASK_01.
