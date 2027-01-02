# TASK_02 — Fewer available terms than requested

## Status
COMPLETED — CI Verify Tests run 53360746321 passed (format, l10n sync, analyze, full tests).

## Specific problem and observed behavior
When the source supports fewer terms than requested (for example 10), generation must save all valid terms found and finish successfully with a short explanatory note instead of failing.

## Root-cause investigation requirements
- Trace allocator/exhaustion handling across fast, accurate and legacy/page paths.
- Reproduce source exhaustion for terminology and other types; ensure every valid item is saved and completion succeeds.

## Expected implementation and acceptance criteria
- Show a concise explanatory note that fewer items were available; never fabricate fillers.
- Add regression tests for partial success and saved-count accuracy.
- Preserve architecture, validation safeguards and database compatibility; no release/branch.

## Required regression tests
- Add/extend automated tests that fail before the fix and pass after it.
- Cover the exact reproduced scenario and edge cases described above.

## Verification requirements
- Run dart format, l10n sync generator, flutter analyze and full test suite via GitHub Actions on main (local Flutter unavailable).
- Record implementation details, test results, CI run and completion status in this file after verification.

## Implementation notes
- Root cause: the legacy/batch generation loop special-cased explicit source exhaustion (`questions: []`) and partial success only for multiple-choice; English terminology and other non-MCQ types kept retrying until they failed with `invalidResponse`/`duplicatesOnly` even when valid items had already been saved. The page path also discarded already valid page candidates if a later batch was malformed.
- Fix: explicit source exhaustion now ends successfully for every content type with all valid saved items and the existing partial-results note; malformed/duplicate-only follow-up batches preserve previously saved valid items; page-level valid candidates are preserved when a later page batch is malformed.
- Regression tests added in `test/integration/ai_generation_service_test.dart` (batch terminology partial) and `test/integration/streaming_generation_test.dart` (fast terminology partial), verifying saved count, no fabricated fillers and the explanatory note.

- Verification: GitHub Actions Verify Tests run 53360746321 passed on commit 05cf2f1. Physical-device verification is still pending; behavior is covered by unit/integration service tests and widget tests.
