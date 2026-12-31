# TASK_06 — Mistakes Notebook

## Objective
Implement active unreviewed mistakes hierarchy and lifecycle: Subjects with
active mistakes → subject's banks with active mistakes → mistake review.

## Relevant files / screens
- New `lib/features/study_tools/mistakes_notebook_screen.dart` (subject list +
  subject banks screen/widget)
- `lib/features/study_tools/error_notebook_screen.dart`
- `lib/data/repositories/bank_repository.dart` (`overviews` add computed
  unreviewed count)
- `lib/domain/entities/bank_overview.dart`
- `lib/app/providers.dart` (`mistakeOverviewProvider` or equivalent)
- New pure helper e.g. `lib/domain/services/mistake_status.dart`
- `lib/l10n/app_en.arb`, `lib/l10n/app_ar.arb`
- tests: new unit/widget tests; update home/study tool tests

## Required behavior
- Active unreviewed mistake predicate: `QuestionStats.consecutiveIncorrect > 0`
  (existing `LearningEngine` sets positive on wrong, resets to 0 on correct).
  Historical `incorrectAttempts`/`attempts` remain untouched.
- Main Mistakes screen lists only subjects that currently have at least one
  bank with active unreviewed mistakes; no empty subjects; loading/error/empty
  states; tapping subject opens subject banks screen.
- Subject banks screen lists only that subject's banks with active mistakes;
  no other subject/no zero-mistake banks; tapping bank opens
  `ErrorNotebookScreen(bankId, bankTitle)` (active filter).
- Bank item shows name, green/red progress bar (green completed =
  `(total - unreviewed)/total`; red remaining = `unreviewed/total`), separate
  numeric mistake percentage `round(unreviewed / total * 100)%`, and
  unreviewed count. Do not display study-progress numeric percentage or
  percentage inside bar. Bar is visual only.
- `ErrorNotebookScreen` filters by active unreviewed (not historical); list
  updates/removes after correct review; bank/subject disappears when no active
  mistakes; underlying questions/banks/history preserved.
- Formula documented: active unreviewed mistakes ÷ total active questions.

## Must not change
- Database schema, learning engine rules/history tables, existing quiz flow,
  `StudyMode` semantics (except active notebook filter/display), bank or
  question deletion behavior.

## Acceptance criteria
- Subject/bank filtering correct and dynamic; distraction-free bar with
  green/red; mistake percentage separate; unreviewed count shown; resolution
  removes items; history preserved.

## Required tests / verification
- Unit tests for active mistake predicate/percentage math (including zero
  total, all mistakes, resolved).
- Widget tests: subject filtering, bank filtering by subject, bar/no progress
  percentage, navigation to review, auto-removal after correct answer.
- Repository overview query test with sqflite_common_ffi.

## Dependencies
TASK_00, TASK_01 (Home entry).
