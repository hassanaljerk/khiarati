# TASK_10 — Home button placement

## Status
PENDING — not started.

## Specific problem and observed behavior
Move the Home button to the left side.

## Root-cause investigation requirements
- Inspect AppHeader/AppHomeButton and RTL/LTR layout.
- Implement physical left placement consistently; update/replace tests.

## Expected implementation and acceptance criteria
- Add widget regression test for both locales.
- Preserve architecture, validation safeguards and database compatibility; no release/branch.

## Required regression tests
- Add/extend automated tests that fail before the fix and pass after it.
- Cover the exact reproduced scenario and edge cases described above.

## Verification requirements
- Run dart format, l10n sync generator, flutter analyze and full test suite via GitHub Actions on main (local Flutter unavailable).
- Record implementation details, test results, CI run and completion status in this file after verification.
