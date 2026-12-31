# TASK_07 — Daily Due Review

## Objective
Provide a dedicated Daily Due Review destination from Home using the existing
review schedule, distinct from Mistakes Notebook.

## Relevant files / screens
- New `lib/features/study_tools/daily_review_screen.dart`
- `lib/domain/entities/daily_review.dart`
- `lib/app/providers.dart` (`dailyReviewProvider`)
- `lib/domain/services/spaced_repetition.dart`
- `lib/features/quiz/quiz_screen.dart`
- `lib/features/home/home_screen.dart`
- `lib/l10n/app_en.arb`, `lib/l10n/app_ar.arb`

## Required behavior
- Home Daily Due Review entry opens `DailyReviewScreen` (not a snackbar).
- Screen uses `dailyReviewProvider` (non-mastered due questions ordered by
  existing smart review/spaced repetition); shows loading, error+retry, empty
  state with explanation, due count and due question summary/list.
- Start review action opens existing `QuizScreen` with `presetQuestions`,
  `StudyMode.smartRetry`, `randomOrder: false`, preserving completion/refresh
  behavior; when empty, show clear empty state and no misleading crash.
- Distinct purpose from Mistakes (schedule due vs active unreviewed mistakes);
  no new SRS algorithm; no irrelevant generation tools.

## Must not change
- `SpacedRepetition`, `SmartReview`, `dailyReviewProvider`, quiz/learning
  engine storage rules; no schema change.

## Acceptance criteria
- Home opens dedicated screen; empty/loading/error states work; due content
  clear; review starts/completes; no overlap with Mistakes Notebook entry.

## Required tests / verification
- Widget tests: Home → DailyReviewScreen; loading/empty/error; due count;
  start review opens QuizScreen with preset questions; refresh after finish.
- Existing spaced repetition unit tests remain passing.

## Dependencies
TASK_00, TASK_01 (Home entry).
