# UI/UX Reorganization Task Status

Active task system for the 2026-12-30 application-wide UI, navigation and UX
reorganization. Detailed specifications live in `tasks/TASK_00_*.md` through
`tasks/TASK_12_*.md`. Existing historical phases in `TASKS.md` are preserved.

Legend: `PENDING`, `IN_PROGRESS`, `TESTING`, `BLOCKED`, `COMPLETED`.
Verification note: Flutter/Dart analyzer for Flutter imports and CI pushes are
unavailable in this session; tasks may be `IMPLEMENTATION_COMPLETE` locally
with CI verification pending authorization. `COMPLETED` requires verified
Flutter/CI evidence (or explicit documented environmental limitation accepted
by the owner).

| Task | Title | Status | Verification |
| --- | --- | --- | --- |
| TASK_00 | Repository Audit and Complete Screen Map | COMPLETED | Docs written and cross-checked against repository; baseline `3c7fa2a`; local Flutter unavailable (E-023) |
| TASK_01 | Home Screen Reorganization | TESTING — implementation complete, Flutter verification blocked | Widget tests updated/added; format + l10n generator pass locally; Flutter test/analyze unavailable (E-023) |
| TASK_02 | Subjects and Subject/Bank Hierarchy | TESTING — implementation complete, Flutter verification blocked | Tests added/updated; format/l10n pass; Flutter verification unavailable (E-023) |
| TASK_03 | Central Generation Entry and AI Flow | TESTING — implementation complete, Flutter verification blocked | AI flow order/context implemented; output-language source option added; prompt unit test added; Flutter verification unavailable (E-023) |
| TASK_04 | Source Association and Reuse | TESTING — implementation complete, Flutter verification blocked | Workspace canonical source list + generation picker preserved; tests updated; Flutter verification unavailable (E-023) |
| TASK_05 | Manual JSON Generation | TESTING — implementation complete, Flutter verification blocked | Type→prompt/JSON screen implemented with destination; widget test added; Flutter verification unavailable (E-023) |
| TASK_06 | Mistakes Notebook | TESTING — implementation complete, Flutter verification blocked | Active-mistake predicate/bar/filter implemented; unit+widget tests added; Flutter verification unavailable (E-023) |
| TASK_07 | Daily Due Review | TESTING — implementation complete, Flutter verification blocked | Dedicated screen added; Home navigation test added; Flutter verification unavailable (E-023) |
| TASK_08 | Statistics | TESTING — implementation complete, Flutter verification blocked | Today metrics added; study-time limitation documented (E-025); Flutter verification unavailable (E-023) |
| TASK_09 | Study Tools and Bank Study Screen | TESTING — implementation complete, Flutter verification blocked | Study Tools untouched; Bank Study regrouped; existing tests preserved; Flutter verification unavailable (E-023) |
| TASK_10 | Workspace, Assistant, Groups, Secondary Navigation | TESTING — implementation complete, Flutter verification blocked | Workspace tools/assistant/source/manager routing updated; test updated; Flutter verification unavailable (E-023) |
| TASK_11 | Dialogs, States, Navigation Consistency, Accessibility | TESTING — implementation complete, Flutter verification blocked | New strings localized; RTL/two-col/states tests updated; device checks unavailable (E-014/E-023) |
| TASK_12 | Full Regression, Integration, Final Verification | BLOCKED | Local format/l10n/pure-Dart checks done; Flutter analyze/tests/CI/device verification require authorized push or Flutter environment (E-023/E-014) |

## Independent review corrections (2026-12-31)

Confirmed review defects E-026–E-032 were fixed locally and regression tests
were added/updated:

- E-026: restored bank-type-aware routing (`bank_routing.dart`) and regression
  tests for all question types plus flashcards.
- E-027: made same-as-source rules content-type aware, strengthened
  English-terminology prompts/parser validation, normalized bank metadata
  language, and added language/source matrix tests.
- E-028: restored discoverable access to all unfinished banks and generation
  operations via `UnfinishedWorkScreen` and a compact Home card.
- E-029: fixed Workspace/subject source refresh invalidation, removed stale
  legacy source fallback, added source CRUD/filtering widget tests.
- E-030: enforced import destination/subject/type/resource-kind integrity,
  disabled non-MCQ manual import with an explicit notice, updated test subclass
  override (E-032), added import destination/type integration tests.
- E-031: replaced capped recent-exam count with exact scoped SQL count and
  added integration test.

All corrected tasks remain `TESTING`/`BLOCKED` for Flutter verification until
an authorized CI run or Flutter-capable environment is available (E-023);
physical-device limitations remain E-014.

## Verification evidence log

- Pre-existing CI evidence (before this task system, remote `main`):
  Verify Tests run `52733504782` (555 tests) and Build & Release run
  `52734180590` passed for commit `3c7fa2adac12991f52a8db4e6913a12219781753`.
- No push/commit was performed for this task system (safety rule: do not push
  without explicit authorization; leave uncommitted).
- Local Termux checks available: `node tool/gen_l10n.mjs`, `dart format`
  (hand-written trees only), pure Dart syntax parsing/tests where no Flutter
  imports exist. Flutter analyze/test/APK cannot run locally (E-023).
- Final local review checks (2026-12-31): generator sync OK (1119 messages),
  format check 246 files / 0 changed, pure-Dart domain analyze no issues,
  pure-Dart runtime prompt/parser/language/mistake assertions passed, l10n
  key check and `package:khiarati` import path check passed; `flutter` command
  is unavailable in Termux.
