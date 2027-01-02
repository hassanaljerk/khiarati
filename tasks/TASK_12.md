# TASK_12 — Notes and study tools organization

## Status
PENDING — not started.

## Specific problem and observed behavior
Organize My Notes and all study tools using the mistakes notebook structure: Subject -> Banks.

## Root-cause investigation requirements
- Inspect SubjectPicker, StudyToolsScreen, NotesScreen, mistakes notebook and providers.
- Implement reusable Subject -> Banks selection for all study tools and My Notes; preserve tool functionality and smart review.

## Expected implementation and acceptance criteria
- Add widget tests for subject list, bank drill-down and tool navigation.
- Preserve architecture, validation safeguards and database compatibility; no release/branch.

## Required regression tests
- Add/extend automated tests that fail before the fix and pass after it.
- Cover the exact reproduced scenario and edge cases described above.

## Verification requirements
- Run dart format, l10n sync generator, flutter analyze and full test suite via GitHub Actions on main (local Flutter unavailable).
- Record implementation details, test results, CI run and completion status in this file after verification.
