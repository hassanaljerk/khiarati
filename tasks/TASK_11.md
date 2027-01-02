# TASK_11 — Prompt library cleanup

## Status
PENDING — not started.

## Specific problem and observed behavior
Remove unused and unnecessary options below the prompt library.

## Root-cause investigation requirements
- Inspect PromptScreen controls below prompt type list and dependencies/tests.
- Remove options that are unnecessary/unused while preserving prompt copy workflow.

## Expected implementation and acceptance criteria
- Add widget test asserting cleanup and retained copy actions.
- Preserve architecture, validation safeguards and database compatibility; no release/branch.

## Required regression tests
- Add/extend automated tests that fail before the fix and pass after it.
- Cover the exact reproduced scenario and edge cases described above.

## Verification requirements
- Run dart format, l10n sync generator, flutter analyze and full test suite via GitHub Actions on main (local Flutter unavailable).
- Record implementation details, test results, CI run and completion status in this file after verification.
