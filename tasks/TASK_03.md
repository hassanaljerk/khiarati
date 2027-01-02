# TASK_03 — Pause, resume and cancel-and-save

## Status
IN_PROGRESS — implementation and local formatting complete; awaiting CI verification.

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

## Implementation notes
- Root causes: pause (`requestStop`) was passed as stream cancellation, so in-flight HTTP requests were aborted and late rows discarded instead of allowed to finish/save; the legacy batch path consumed the stop flag before saving the current response; UI labels used Stop/Continue/Cancel generation and failure showed Retry/resume.
- Changes: pause now stops scheduling new requests but lets in-flight fast/accurate/legacy requests finish and save valid rows; cancel requests still abort streams; resume uses persisted saved count/slot ledger to generate only the remaining count; completion wins if in-flight rows reach the requested count; `cancel` aborts active work if called while running; cancel-and-save keeps saved rows and ends as cancelled. Arabic UI labels now use "إيقاف مؤقت", "متابعة", "إلغاء وحفظ"; failure action uses "متابعة"/Resume. Updated ARB and regenerated localizations.
- Regression tests: updated/added fast pause/resume integration test, legacy batch in-flight pause/resume test, paused/failure widget tests (Arabic labels, cancel-and-save).
