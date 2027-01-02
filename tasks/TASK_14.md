# TASK_14 — Fix JSON export and saving

## Status
PENDING — not started.

## Specific problem and observed behavior
Fix "Export file as JSON" and "Save bank as JSON". Verify exported file exists at expected location, contains complete correct bank data, parses as JSON, re-imports without loss/duplication.

## Root-cause investigation requirements
- Inspect BankTransferService, JSON/workspace screens, file saving plugin/platform behavior and tests.
- Reproduce file-save failure root cause (Android file_selector getSaveLocation limitation) and implement reliable save path with verification.

## Expected implementation and acceptance criteria
- Add integration/widget/unit regression tests for export content, file creation/existence, JSON parse and re-import round-trip.
- Preserve architecture, validation safeguards and database compatibility; no release/branch.

## Required regression tests
- Add/extend automated tests that fail before the fix and pass after it.
- Cover the exact reproduced scenario and edge cases described above.

## Verification requirements
- Run dart format, l10n sync generator, flutter analyze and full test suite via GitHub Actions on main (local Flutter unavailable).
- Record implementation details, test results, CI run and completion status in this file after verification.
