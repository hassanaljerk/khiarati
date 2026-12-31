# UI/UX Reorganization Task Status

Active task system for the 2026-12-30 application-wide UI, navigation and UX
reorganization. Detailed specifications live in `tasks/TASK_00_*.md` through
`tasks/TASK_12_*.md`. Existing historical phases in `TASKS.md` are preserved.

Legend: `PENDING`, `IN_PROGRESS`, `TESTING`, `BLOCKED`, `COMPLETED`.
`COMPLETED` requires verified CI evidence (or an explicitly documented
environmental limitation accepted by the owner). Step 0's authorized push was
verified by Verify Tests run `52955159901` on commit
`147974713f168568a3b7d3dc1be70ecf6c30bd07`: format, generated-l10n sync,
`flutter analyze`, and all 591 tests passed.

| Task | Title | Status | Verification |
| --- | --- | --- | --- |
| TASK_00 | Repository Audit and Complete Screen Map | COMPLETED | Docs written and cross-checked against repository; baseline `3c7fa2a` |
| TASK_01 | Home Screen Reorganization | COMPLETED | CI green run `52955159901`; widget tests cover 2×2 Home, unfinished-work card, Last Activity, Arabic RTL at 320dp |
| TASK_02 | Subjects and Subject/Bank Hierarchy | COMPLETED | CI green run `52955159901`; all 8 question types and flashcard collection routing/CRUD tests pass |
| TASK_03 | Central Generation Entry and AI Flow | COMPLETED | CI green run `52955159901`; AI/manual flow tests pass; E-024 pre-save review limitation documented |
| TASK_04 | Source Association and Reuse | COMPLETED | CI green run `52955159901`; Workspace source add/preview/rename/replace/delete and subject filtering tests pass |
| TASK_05 | Manual JSON Generation | COMPLETED | CI green run `52955159901`; type→prompt→JSON workflow and explicit non-MCQ import guard tests pass |
| TASK_06 | Mistakes Notebook | COMPLETED | CI green run `52955159901`; active-mistake predicate/bar/filter integration and widget tests pass |
| TASK_07 | Daily Due Review | COMPLETED | CI green run `52955159901`; dedicated due-review screen and Home navigation tests pass |
| TASK_08 | Statistics | COMPLETED | CI green run `52955159901`; Today metrics and exact completed-exam count tests pass; E-025 limitation documented |
| TASK_09 | Study Tools and Bank Study Screen | COMPLETED | CI green run `52955159901`; Study Tools grid and regrouped Bank Study tests pass |
| TASK_10 | Workspace, Assistant, Groups, Secondary Navigation | COMPLETED | CI green run `52955159901`; bank routing, source management, tools/assistant/group tests pass |
| TASK_11 | Dialogs, States, Navigation Consistency, Accessibility | COMPLETED | CI green run `52955159901`; localized strings, RTL/LTR and narrow-layout widget tests pass; physical-device visual check remains E-014 |
| TASK_12 | Full Regression, Integration, Final Verification | COMPLETED | CI green run `52955159901` (591 tests, format/l10n/analyze); physical-device check remains E-014; Build & Release/APK not requested |

## Independent review corrections (2026-12-31)

Confirmed review defects E-026–E-032 were fixed, regression tests added, and
verified by green Verify Tests run `52955159901` on commit
`147974713f168568a3b7d3dc1be70ecf6c30bd07`:

- E-026: restored bank-type-aware routing (`bank_routing.dart`) and regression
  tests for all question types plus flashcards.
- E-027: made same-as-source rules content-type aware, strengthened
  English-terminology prompts/parser validation, normalized bank metadata
  language (`unknown` for missing evidence such as PDFs, never English), and
  added language/source matrix tests including an Arabic PDF source.
- E-028: restored discoverable access to all unfinished banks and generation
  operations via `UnfinishedWorkScreen` and a compact Home card.
- E-029: fixed Workspace/subject source refresh invalidation, removed stale
  legacy source fallback, added source CRUD/filtering widget tests.
- E-030: enforced import destination/subject/type/resource-kind integrity,
  disabled non-MCQ manual import with an explicit notice, updated test subclass
  override (E-032), added import destination/type integration tests.
- E-031: replaced capped recent-exam count with exact scoped SQL count and
  added integration test.

Step 0 CI follow-ups:
- E-033–E-036 fixed analyzer and widget-test issues; E-035 also fixed missing
  `BankOverview.resourceKind` mapping uncovered by the routing tests.
- Physical-device limitations remain E-014; product/data-model limitations
  remain E-024 (no editable pre-save AI review) and E-025 (no stored general
  study-session hours).

## Verification evidence log

- Pre-existing CI evidence (before this task system, remote `main`):
  Verify Tests run `52733504782` (555 tests) and Build & Release run
  `52734180590` passed for commit `3c7fa2adac12991f52a8db4e6913a12219781753`.
- Step 0 verified implementation commit:
  `147974713f168568a3b7d3dc1be70ecf6c30bd07`; Verify Tests run `52955159901`
  passed format, l10n sync, analyze and all 591 tests.
- Earlier Step 0 failed runs retained for traceability: `52950068276` (analyze,
  E-033), `52950798135` (widget tests, E-034), `52953443888` (resourceKind
  mapping and widget timing, E-035), `52954492101` (fake-async sidecar I/O,
  E-036).
- Local Termux checks available before CI: `node tool/gen_l10n.mjs`,
  `dart format` (hand-written trees only), pure-Dart syntax/domain checks.
  Flutter analyze/test/APK cannot run locally in Termux (environment fact);
  physical-device visual verification remains unavailable (E-014).


## Generation Pipeline Phases 3–6 (2026-12-31)

| Part | Scope | Status | Verified commit / run |
| --- | --- | --- | --- |
| Step 0 | Local UI/UX work closure and required language/manual/routing corrections | COMPLETED | `1479747` / Verify `52955159901`; docs `9db9485` / `52956069556` |
| Part A | Study modes all types, overall progress bars, terminology period terms | COMPLETED | `7509799` / Verify `52963676523`; signed test APK `52964091380` |
| Part B | Phase 3 knowledge map, PDF file extraction, cache, quotes | COMPLETED | `f4f9e36` / Verify `52969545459` |
| Part C | Phase 4 persisted allocation, streaming generation, parallel/429/resume | COMPLETED | `ead4077` / Verify `52973061221` |
| Part D | Phase 5 verification, drafts, Accurate/Fast modes | COMPLETED | `994b97a` / Verify `52982412280` |
| Part E | Phase 6 mode selector, metrics/rejected count, 30-question export, docs | COMPLETED | `030107a` / Verify `52983778076` |
| Part F | Final signed test APK from latest main | COMPLETED | Build & Release `52985595266` on `9bb8690`; artifact `khiarati-v1.0.3`; report updated |

Physical-device verification remains E-014. Code-execution calculation
verification is not enabled (structured-output compatibility not confirmed in
official docs). Live Gemini API performance was not measured with mocks.
