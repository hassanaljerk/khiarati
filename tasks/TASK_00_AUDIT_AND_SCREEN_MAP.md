# TASK_00 — Repository Audit and Complete Screen Map

## Objective
Audit the actual repository and produce a verified baseline, complete screen
and interaction inventory, navigation flow diagram and task system before
editing application screens.

## Relevant files / screens
- All `lib/features/**`, `lib/app/router.dart`, `lib/app/providers.dart`,
  `lib/data/repositories/**`, `lib/domain/**`, `lib/l10n/*.arb`, `test/**`.
- Existing `TASKS.md`, `ERRORS.md`, `FINAL_ERROR_REPORT.md`, `AGENTS.md`.
- Outputs: `docs/SCREEN_MAP.md`, `docs/NAVIGATION_AUDIT.md`,
  `docs/UX_DECISIONS.md`, `docs/TASK_STATUS.md`, `docs/DECISIONS.md`,
  `ERRORS.md`, `docs/FINAL_ERROR_REPORT.md`, `tasks/TASK_*.md`.

## Required behavior
- Record current branch/commit/clean state and baseline test/CI evidence.
- Inventory every real screen, dialog, bottom sheet, menu, special state,
  navigation action and in-screen operation from implementation, not filenames.
- Trace current navigation and document duplication/misplacement findings.
- Reconcile the new TASK_00–TASK_12 system with the historical 18-task system
  without deleting or renumbering historical tasks.
- Record environment limitations immediately in `ERRORS.md`.

## Must not change
- No screen implementation yet; no visual redesign; no database migration;
  no new dependencies; no commit/push/release/tag.

## Acceptance criteria
- `docs/SCREEN_MAP.md` includes Mermaid navigation diagram and states.
- `docs/NAVIGATION_AUDIT.md` lists verified duplicate/misplaced paths.
- `docs/UX_DECISIONS.md` defines approved target hierarchy and ambiguity
  resolution (including mistake percentage formula).
- All TASK_00–TASK_12 spec files exist and `docs/TASK_STATUS.md` exists.

## Required tests / verification
- Cross-check route table, entry points and screen files with shell searches.
- Run `node tool/gen_l10n.mjs` only after ARB edits (not needed for TASK_00).
- No Flutter verify available locally; document E-023.

## Dependencies
None (first task).
