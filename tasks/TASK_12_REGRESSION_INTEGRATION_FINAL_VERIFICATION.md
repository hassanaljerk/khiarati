# TASK_12 — Full Regression, Integration, and Final Verification

## Objective
Run all applicable checks, verify full navigation map and functional/data
preservation, consolidate errors and produce final implementation report.

## Relevant files / screens
- Entire repository; `docs/TASK_STATUS.md`, `docs/DECISIONS.md`,
  `docs/UX_DECISIONS.md`, `ERRORS.md`, `docs/FINAL_ERROR_REPORT.md`, `TASKS.md`
- Tests across `test/unit`, `test/integration`, `test/widget`
- CI workflows if authorization later allows push

## Required behavior
- Verify required navigation paths: Home→Subjects; Subject→Type; Type→correct
  subject/type banks; Bank→study; Mistakes→Subjects→banks→review;
  Generate→AI→Subject→Type→Sources→Settings→Results→Save;
  Generate→Manual→Type→Prompt/JSON→Validation/import; Home→Daily Review;
  Home→Study Tools; Home→Last Activity→Resume bank.
- Verify filtering: subject bank lists never mix subjects; type lists never
  mix types; Mistakes subjects/banks only active; sources only selected
  subject; empty states show contextual actions.
- Verify UI: Study Tools exactly 2 mobile columns; RTL/LTR; light/dark; no
  narrow overflow; wide behavior; loading/empty/error; labels/destinations.
- Run formatting on hand-written trees only (never l10n generated file),
  localization sync, and applicable Flutter analyze/tests via authorized CI.
  If unavailable, document exact limitations and do not claim pass.
- Verify no data/schema regression, no feature lost, visual identity preserved,
  no release/deployment/tag/push unauthorized.
- Consolidate all errors/limitations in `docs/FINAL_ERROR_REPORT.md` and
  provide report sections A–G.

## Must not change
- Do not weaken tests or bypass checks; do not modify production behavior just
  to make tests pass; do not alter database/history destructively.

## Acceptance criteria
- All tasks status accurate; tests added/updated; errors consolidated;
  report includes baseline, screen map stats, task results, functional
  preservation, errors/limitations, verification evidence, git status.
- Any unverified item clearly marked pending with E-ID/CI requirement.

## Required tests / verification
- Full `dart format --output=none --set-exit-if-changed` on hand-written trees
  (when Dart SDK available), `node tool/gen_l10n.mjs` sync check,
  `flutter analyze`, `flutter test` in CI if authorized.
- Manual code-level verification against acceptance checklist 1–24.
- Git status check confirming no unauthorized commit/push/release.

## Dependencies
TASK_00–TASK_11.
