# TASK_09 — Smart import move and fix

## Status
PENDING — not started.

## Specific problem and observed behavior
Move smart material import from Materials to the generation page as a choice between smart and normal generation, matching normal generation style/workflow with clear explanations. Reproduce and fix smart import failures; remove it with technical explanation only if it cannot be made reliable.

## Root-cause investigation requirements
- Locate all smart import entry points, UI and service/parser flow; reproduce failures.
- Move entry to GenerateQuestionsScreen alongside normal AI generation; remove Materials/Subject/JSON-hub duplicate smart import entry as appropriate while preserving normal/manual generation.

## Expected implementation and acceptance criteria
- Fix root causes (prompt/schema/traceability parsing/saving); add regression tests.
- Preserve architecture, validation safeguards and database compatibility; no release/branch.

## Required regression tests
- Add/extend automated tests that fail before the fix and pass after it.
- Cover the exact reproduced scenario and edge cases described above.

## Verification requirements
- Run dart format, l10n sync generator, flutter analyze and full test suite via GitHub Actions on main (local Flutter unavailable).
- Record implementation details, test results, CI run and completion status in this file after verification.
