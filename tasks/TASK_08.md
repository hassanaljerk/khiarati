# TASK_08 — Semantic AI grading

## Status
PENDING — not started.

## Specific problem and observed behavior
Definitions and open-ended questions must use AI semantic grading with correct/partial/wrong outcomes, Arabic feedback, retry message "تعذّر تقييم الإجابة، حاول مجدداً", partial added to mistakes notebook but not mastered, no partial-credit scoring, partial counts answered but not correct, inconclusive/unavailable changes no data; preserve deterministic normalization for English terms; verify no DB migration needed.

## Root-cause investigation requirements
- Inspect answer practice, AI service, learning repo, stats/mistakes notebook and schema.
- Reproduce exact-match grading and state gaps; implement semantic evaluator and outcome handling without schema migration.

## Expected implementation and acceptance criteria
- Ensure Arabic-only concise feedback, correct/partial/wrong display, retry on inconclusive/unavailable, and data-preservation rules.
- Add unit/widget/integration regression tests including partial mistakes/mastery/stats and inconclusive no-mutation.
- Preserve architecture, validation safeguards and database compatibility; no release/branch.

## Required regression tests
- Add/extend automated tests that fail before the fix and pass after it.
- Cover the exact reproduced scenario and edge cases described above.

## Verification requirements
- Run dart format, l10n sync generator, flutter analyze and full test suite via GitHub Actions on main (local Flutter unavailable).
- Record implementation details, test results, CI run and completion status in this file after verification.
