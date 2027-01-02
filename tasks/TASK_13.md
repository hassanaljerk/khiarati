# TASK_13 — Remove study tools from bank page

## Status
PENDING — not started.

## Specific problem and observed behavior
Remove the study tools section (terms, etc.) from the bank page while keeping all study tools accessible from the dedicated study tools area.

## Root-cause investigation requirements
- Inspect BankStudyScreen `_SubjectTools` section and references/tests.
- Remove section only; keep dedicated StudyTools access intact.

## Expected implementation and acceptance criteria
- Add widget regression test and update affected tests.
- Preserve architecture, validation safeguards and database compatibility; no release/branch.

## Required regression tests
- Add/extend automated tests that fail before the fix and pass after it.
- Cover the exact reproduced scenario and edge cases described above.

## Verification requirements
- Run dart format, l10n sync generator, flutter analyze and full test suite via GitHub Actions on main (local Flutter unavailable).
- Record implementation details, test results, CI run and completion status in this file after verification.
