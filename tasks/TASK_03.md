# TASK_03 — Pause, resume and cancel-and-save

## Status
PENDING — not started.

## Specific problem and observed behavior
Device flow must support: pause stops sending new requests while in-flight requests may finish and save; then show Resume and Cancel-and-save; Resume continues only remaining count without regenerating saved questions; Cancel-and-save aborts requests, keeps saved questions and ends the operation; failures show Resume instead of Retry.

## Root-cause investigation requirements
- Inspect AiGenerationService run/pause/stop/cancel/resume and GenerationProgressScreen controls/l10n.
- Reproduce current semantics and fix cancellation of in-flight requests, duplicate regeneration and button labels/actions.

## Expected implementation and acceptance criteria
- Ensure Cancel-and-save works from paused state (and safely aborts active work) and keeps all saved questions.
- Add unit/integration/widget regression tests for pause, resume remaining count, cancel-and-save and failure action label.
- Preserve architecture, validation safeguards and database compatibility; no release/branch.

## Required regression tests
- Add/extend automated tests that fail before the fix and pass after it.
- Cover the exact reproduced scenario and edge cases described above.

## Verification requirements
- Run dart format, l10n sync generator, flutter analyze and full test suite via GitHub Actions on main (local Flutter unavailable).
- Record implementation details, test results, CI run and completion status in this file after verification.
