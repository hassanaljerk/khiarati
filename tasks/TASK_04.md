# TASK_04 — Back navigation after generation

## Status
PENDING — not started.

## Specific problem and observed behavior
After generation, pressing Back must return to Home, not earlier wizard steps.

## Root-cause investigation requirements
- Trace navigation stack from setup/wizard through GenerationProgressScreen and bank destination.
- Reproduce pushReplacement/back stack behavior; ensure completion clears wizard routes and Back reaches Home.

## Expected implementation and acceptance criteria
- Add widget/navigation regression test.
- Preserve architecture, validation safeguards and database compatibility; no release/branch.

## Required regression tests
- Add/extend automated tests that fail before the fix and pass after it.
- Cover the exact reproduced scenario and edge cases described above.

## Verification requirements
- Run dart format, l10n sync generator, flutter analyze and full test suite via GitHub Actions on main (local Flutter unavailable).
- Record implementation details, test results, CI run and completion status in this file after verification.
