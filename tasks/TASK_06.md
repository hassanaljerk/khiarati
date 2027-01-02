# TASK_06 — Definitions question format

## Status
PENDING — not started.

## Specific problem and observed behavior
Definitions must show the term and ask the student to write its definition using the format "عرّف: X". Never reverse into asking for the term when the definition is expected.

## Root-cause investigation requirements
- Trace definitions prompt, parser, stored question text and answer-practice rendering.
- Reproduce reversal/generic wording; enforce term-focused prompt format and safe normalization for existing generated items.

## Expected implementation and acceptance criteria
- Add prompt/parser/widget regression tests.
- Preserve architecture, validation safeguards and database compatibility; no release/branch.

## Required regression tests
- Add/extend automated tests that fail before the fix and pass after it.
- Cover the exact reproduced scenario and edge cases described above.

## Verification requirements
- Run dart format, l10n sync generator, flutter analyze and full test suite via GitHub Actions on main (local Flutter unavailable).
- Record implementation details, test results, CI run and completion status in this file after verification.
