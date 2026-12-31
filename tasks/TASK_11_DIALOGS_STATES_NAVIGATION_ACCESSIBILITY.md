# TASK_11 — Dialogs, States, Navigation Consistency, and Accessibility

## Objective
Audit remaining interactive UI and standardize dialogs/menus, empty/loading/
error/interrupted states, context preservation, RTL/LTR, light/dark,
accessibility and responsive behavior.

## Relevant files / screens
- All modified screens plus `lib/core/widgets/dialogs.dart`,
  `empty_state.dart`, `app_button.dart`, `app_page.dart`
- `lib/l10n/app_en.arb`, `lib/l10n/app_ar.arb`
- tests: widget/theme/RTL/accessibility tests

## Required behavior
- Every important action visible in correct context, clear localized label,
  performs expected operation, navigates correctly, preserves context and
  handles failure without dead end or duplicate side effects.
- Use confirmation only for destructive/difficult-to-reverse operations; avoid
  unnecessary confirmations for harmless selections.
- Standardize new flows' loading/empty/error/interrupted states; no hardcoded
  interface strings (including Home error text); all new strings localized.
- Verify RTL/LTR, light/dark, text scaling/large labels, touch target sizes
  (>= ~44dp), no overflow at narrow widths, predictable back navigation and
  no duplicate entry points introduced.
- Preserve async race protections and incremental/resumable generation/study
  behavior; avoid stale state after navigation.

## Must not change
- Existing visual identity, Material 2, themes, font, route compatibility,
  data safety, existing correct confirmation patterns.

## Acceptance criteria
- Audit checklist complete for all touched flows; new/edited UI localized;
  states handled; RTL/LTR/light/dark/responsive tested; no dead ends/overflow.

## Required tests / verification
- Widget tests for AR/RTL & EN/LTR, light/dark theme, narrow surfaces,
  empty/loading/error/interrupted states, dialog/menu labels and destinations.
- Localization generator parity check (keys+placeholders).

## Dependencies
TASK_00 through TASK_10.
