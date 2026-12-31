# TASK_01 — Home Screen Reorganization

## Objective
Turn Home into a concise navigation hub: overall progress at top, exactly four
primary entries in a balanced 2×2 grid, Last Activity below.

## Relevant files / screens
- `lib/features/home/home_screen.dart`
- `lib/core/widgets/segmented_progress_bar.dart`
- `lib/app/providers.dart` (`statisticsProvider`, `dailyReviewProvider`,
  `materialsProvider`, `incompleteAiOperationsProvider`)
- `lib/l10n/app_en.arb`, `lib/l10n/app_ar.arb`
- `test/widget/home_*` tests

## Required behavior
- Top: `LearningProgressSummary` from `StatisticsSnapshot.global.progressBreakdown`
  inside a card (real stored data; empty state shows 0 safely).
- Main grid: exactly four primary entries, 2 columns × 2 rows on phones:
  1. Study Tools → `StudyToolsScreen`
  2. Generate Questions → `GenerateQuestionsScreen` (central AI/Manual entry)
  3. Mistakes Notebook → new subject-first `MistakesNotebookScreen`
  4. Daily Due Review → new `DailyReviewScreen`
  Equal card styling, RTL/LTR consistent, no Import card.
- Bottom: `Last Activity` section showing the most recently updated bank
  (`snapshot.banks.first`) with tap → `BankStudyScreen` preserving bank id and
  resume behavior; show empty state when no activity. Preserve unfinished
  generation recovery as a compact row/card in this section when present.
- Remove detailed statistics, study-hour charts, old generic Questions card,
  Today card layout and the old separate Study Tools banner.
- Localize all strings; no hardcoded English error text.

## Must not change
- Visual identity (palette, fonts, radii, IBM Plex, Material 2, no M3).
- Existing statistics calculation, daily review schedule, bank/study logic.
- Existing routes and deep links; no data deletion.

## Acceptance criteria
- Exactly four primary entries in 2×2 grid on mobile; Study Tools included.
- Overall progress appears above grid; Last Activity below grid; no detailed
  stats and no Import/Questions primary entries on Home.
- Last Activity navigates to the bank study screen.

## Required tests / verification
- Widget tests for: exactly four entries and 2×2 layout; tap destinations for
  all four; progress widget present; Last Activity opens bank; no detailed
  stats; RTL/LTR; narrow 320dp no overflow; empty bank state.
- Update `test/widget/home_unfinished_banks_test.dart` to new structure.

## Dependencies
TASK_00; TASK_03 for `GenerateQuestionsScreen`; TASK_06 for
`MistakesNotebookScreen`; TASK_07 for `DailyReviewScreen`.
