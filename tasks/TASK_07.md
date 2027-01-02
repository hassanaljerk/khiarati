# TASK_07 — English terms format

## Status
PENDING — not started.

## Specific problem and observed behavior
English terminology questions must show the Arabic translation or meaning and ask the student to type the English term.

## Root-cause investigation requirements
- Trace translationWriting prompt/schema, parser validation and practice screen question/input direction.
- Reproduce incorrect reversal or missing Arabic cue; ensure question displays Arabic meaning/translation and asks for English term.

## Expected implementation and acceptance criteria
- Preserve strict literal English term validation; add regression tests.
- Preserve architecture, validation safeguards and database compatibility; no release/branch.

## Required regression tests
- Add/extend automated tests that fail before the fix and pass after it.
- Cover the exact reproduced scenario and edge cases described above.

## Verification requirements
- Run dart format, l10n sync generator, flutter analyze and full test suite via GitHub Actions on main (local Flutter unavailable).
- Record implementation details, test results, CI run and completion status in this file after verification.
