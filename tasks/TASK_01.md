# TASK_01 — Invalid generation errors

## Status
PENDING — not started.

## Specific problem and observed behavior
AI generation intermittently reports invalid generation errors for English terminology (translationWriting) and True/False questions, although retrying may succeed.

## Root-cause investigation requirements
- Trace prompts, structured schemas, streaming parsers, AiGeneratedQuestionsParser validation, QuestionVerifier checks and fast/accurate/batch paths.
- Reproduce rejection of otherwise valid English terminology and True/False items with unit/integration tests; identify exact over-strict/incorrect validation or parser root causes.

## Expected implementation and acceptance criteria
- Fix root causes without weakening validation or accepting invalid questions; safe review/repair of malformed-ish model output is allowed only when the resulting item is genuinely valid.
- Add regression tests for the reproduced failures.
- Preserve architecture, validation safeguards and database compatibility; no release/branch.

## Required regression tests
- Add/extend automated tests that fail before the fix and pass after it.
- Cover the exact reproduced scenario and edge cases described above.

## Verification requirements
- Run dart format, l10n sync generator, flutter analyze and full test suite via GitHub Actions on main (local Flutter unavailable).
- Record implementation details, test results, CI run and completion status in this file after verification.
