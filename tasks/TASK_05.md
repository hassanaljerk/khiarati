# TASK_05 — Background generation and recovery

## Status
PENDING — not started.

## Specific problem and observed behavior
Generation must continue when leaving the screen or backgrounding the app using an Android foreground service with progress notification, reusing persisted operation state; killed/force-stopped process must recover as paused with Resume/Cancel-and-save; never duplicate runs or saved questions; handle denied notifications, network loss, quota and service time limits; completion shows on return without database migration.

## Root-cause investigation requirements
- Inspect Android generation setup (configure_android.mjs, manifest), persisted operation repository and UI lifecycle.
- Verify whether a DB migration is needed; if so stop and document plan. Otherwise implement foreground service/notification bridge and stale-running-to-paused recovery.

## Expected implementation and acceptance criteria
- Justify any small maintained dependency/permissions; handle notification permission denial and service limits; guard against duplicate execution.
- Add regression tests for operation state recovery, duplicate-run guard, notification fallback and UI state; clearly mark physical-device verification pending.
- Preserve architecture, validation safeguards and database compatibility; no release/branch.

## Required regression tests
- Add/extend automated tests that fail before the fix and pass after it.
- Cover the exact reproduced scenario and edge cases described above.

## Verification requirements
- Run dart format, l10n sync generator, flutter analyze and full test suite via GitHub Actions on main (local Flutter unavailable).
- Record implementation details, test results, CI run and completion status in this file after verification.
