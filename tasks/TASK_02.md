# TASK_02 — Fewer available terms than requested

## Status
PENDING — not started.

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
