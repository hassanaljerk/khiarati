# ERRORS.md — Khiarati Global Error Log

This is the permanent error-tracking document for all task execution. Every
problem, failure, defect, limitation, or blocked test must be recorded here
immediately, linked to its task number, and preserved for the consolidated
final error report.

## Logging Rules

- Assign a unique error ID (`E-001`, `E-002`, …).
- Link each error to its relevant task number.
- Describe the problem precisely and distinguish **confirmed defect** from
  **suspected issue** and **environmental limitation**.
- Record affected files/components, exact command or test, actual output where
  available, impact, severity, workaround, and current status.
- Never silently ignore or discard an error.
- Do not stop the whole project for every error; complete independent safe
  work, mark blocked requirements honestly, and preserve task order.
- Do not mark an incomplete task `COMPLETED` while unresolved acceptance
  criteria remain.
- Do not perform broad remediation outside the current task's scope; record
  issues for the dedicated resolution phase.

## Error Index

| ID | Task | Type | Severity | Status |
| --- | --- | --- | --- | --- |
| E-001 | TASK 01 | Environmental verification limitation | Medium | RESOLVED — verified by CI run 52449546499 |
| E-002 | TASK 02 | Environmental verification limitation | Medium | RESOLVED — CI run 52449546499 passed 493 tests |
| E-003 | TASK 02 | Confirmed defect — external MCQ prompt omitted shared global rules | Medium | RESOLVED — verified by CI run 52449546499 (493 tests) |
| E-004 | TASK 02 | Confirmed defect — MCQ parser accepted malformed options and missed required checks | High | RESOLVED — verified by CI run 52449546499 (493 tests) |
| E-005 | TASK 02 | Confirmed defect — MCQ response schema omitted explanation requirement and option-count constraints | Medium | RESOLVED — verified by CI run 52449546499 (493 tests) |
| E-006 | TASK 02 | Confirmed defect — source exhaustion/partial MCQ results could fail the operation | Medium | RESOLVED — verified by CI run 52449546499 (493 tests) |
| E-007 | TASK 01–02 | CI test failure on verification branch run 52448999286 | Medium | RESOLVED — rerun 52449546499 passed 493 tests |
| E-008 | TASK 06 | CI analyze lint failure in run 52451594821 | Low | RESOLVED — rerun 52451869680 passed 504 tests |
| E-009 | TASK 11 | CI analyze failure in run 52455567625 | Low | RESOLVED — rerun 52458378138 passed 520 tests |
| E-010 | TASK 11 | Page-processing unit test fixtures deduplicated across pages in run 52456327172 | Low | RESOLVED — rerun 52458378138 passed 520 tests |
| E-011 | TASK 15 | CI analyze unnecessary import in run 52461812220 | Low | RESOLVED — rerun 52467717477 passed 531 tests |
| E-012 | TASK 16 | CI widget test failed because page progress was not persisted (run 52478547370) | Medium | RESOLVED — run 52480576256 passed 531 tests |
| E-013 | TASK 11, 17 | Confirmed defect — PDF requests sent extractor text instead of the PDF file (D1); previously misclassified | High | RESOLVED — Phase 1 CI run 52529964290 green |
| E-014 | TASK 18 | Environmental limitation — no physical Android emulator/device verification | Low | OPEN / UNRESOLVED LIMITATION |
| E-015 | Generation v2 | Confirmed defect — page progress cache keyed by source prevented second generation (D2) | High | RESOLVED — Phase 1 CI run 52529964290 green |
| E-016 | Generation v2 | Confirmed defect — first page consumed the whole requested count (D3) | High | RESOLVED — Phase 1 CI run 52529964290 green |
| E-017 | Generation v2 | Confirmed defect — stopping marked a partial page completed (D4) | High | RESOLVED — Phase 1 CI run 52529964290 green |
| E-018 | Generation v2 | Confirmed defect — fatal API errors repeated per page and hidden (D5) | High | RESOLVED — Phase 1 CI run 52529964290 green |
| E-019 | Generation v2 | Confirmed defect — terminology source check skipped when source text was empty (D6) | Medium | RESOLVED — Phase 1 CI run 52529964290 green |
| E-020 | Generation v2 | Confirmed defect — synchronous progress sidecar blocked UI thread and never pruned (D7) | Medium | RESOLVED — Phase 1 CI run 52529964290 green |
| E-021 | Generation v2 | Documentation defect — misleading reports/benchmark interpretation (D8) | Medium | RESOLVED — documentation corrected in Phase 1 |
| E-022 | Generation v2 | Regression from D6 — native PDF Definitions/terminology rejected without source text or quotes | High | RESOLVED — CI run 52573696686 green |

---

## E-001 — Local Flutter/Android toolchain unavailable for TASK 01 verification

- **Related task:** TASK 01 — Centralized prompt-template library
- **Type:** Environmental limitation / verification gap (not a confirmed code defect)
- **Severity:** Medium
- **Affected files/components:** Prompt-library changes under
  `lib/domain/services/prompt_templates.dart`, `ai_prompt_engine.dart`,
  `question_prompt.dart`, `lecture_generation_prompt.dart`,
  `lib/features/prompts/prompt_screen.dart`, and related tests/localizations.
- **Exact evidence:**
  - Local environment tool check:
    ```text
    flutter=
    java=
    gradle=
    adb=
    ```
    (commands unavailable in Termux)
  - Local verification that did run:
    ```text
    dart format --output=none --set-exit-if-changed ...
    Formatted 220 files (0 changed)
    ```
  - Localization generator:
    ```text
    node tool/gen_l10n.mjs
    Generated app_localizations.dart with 1044 messages.
    ```
  - Pure Dart prompt verification scripts completed with:
    ```text
    PROMPT_CHECKS_OK
    ALL_PROMPTS_OK
    ```
- **Actual limitation:** `flutter analyze` and the full Flutter unit/widget/
  integration test suite could not be executed in the local Termux environment
  because Flutter and Android tooling are unavailable. CI was not triggered
  because the task restrictions prohibited pushing changes.
- **Impact:** The prompt-library implementation has local formatting,
  localization-generation, and pure-Dart prompt-builder verification, but
  Flutter analyzer/widget-test/CI verification remains unexecuted for the
  uncommitted TASK 01 changes.
- **Workaround applied:** Ran local `dart format`, `node tool/gen_l10n.mjs`,
  `node tool/verify_release.mjs`, `git diff --check`, and pure Dart prompt
  compatibility/smoke checks.
- **Resolution (2026-12-29):** GitHub Actions workflow `Verify Tests` run
  `52449546499` tested commit
  `de7ffe4448d35c07b531015a5e642618fd5c11ed` on the temporary verification
  branch. Formatting, localization sync, `flutter analyze`, and all 493 tests
  passed (`All tests passed!`). The previous local tooling limitation is
  resolved by the authorized GitHub verification environment.
- **Current status:** RESOLVED — CI run 52449546499 passed.

---

## E-002 — Local Flutter/Android toolchain unavailable for TASK 02 verification

- **Related task:** TASK 02 — Multiple Choice Question Generation (MCQ)
- **Type:** Environmental limitation / blocked verification (not a confirmed
  code defect)
- **Severity:** Medium
- **Affected files/components:** TASK 02 changes under
  `lib/domain/services/prompt_templates.dart`,
  `lib/domain/services/ai_generated_questions_parser.dart`,
  `lib/domain/entities/ai_generated_question.dart`,
  `lib/data/services/ai_generation_service.dart`,
  `test/unit/mcq_generation_test.dart`, and
  `test/integration/ai_generation_service_test.dart`.
- **Exact evidence:**
  ```text
  $ command -v flutter
  (no output)
  $ command -v java
  (no output)
  $ command -v gradle
  (no output)
  $ command -v adb
  (no output)
  $ dart --version
  Dart SDK version: 3.14.3 (stable) (Tue Dec 8 00:01:08 2026 -0800) on "android_arm64"
  ```
  - Local checks that did run:
    ```text
    $ dart analyze lib/domain/services/prompt_templates.dart \
        lib/domain/services/ai_generated_questions_parser.dart \
        lib/domain/entities/ai_generated_question.dart \
        lib/domain/services/question_prompt.dart \
        lib/domain/services/ai_prompt_engine.dart \
        lib/domain/services/import_parser.dart
    Analyzing prompt_templates.dart, ai_generated_questions_parser.dart, ai_generated_question.dart, question_prompt.dart, ai_prompt_engine.dart, import_parser.dart...
    No issues found!

    $ dart format --output=none --set-exit-if-changed \
        lib/app lib/core lib/data lib/domain lib/features lib/main.dart test
    Formatted 221 files (0 changed)

    $ dart --packages=.dart_tool/package_config.json \
        /data/data/com.termux/files/usr/tmp/opencode/mcq_smoke.dart
    MCQ_PURE_DART_CHECKS_OK

    $ node tool/gen_l10n.mjs
    Generated app_localizations.dart with 1044 messages.

    $ node tool/verify_release.mjs
    Version 1.0.3 (versionCode 3004) consistent.

    $ git diff --check
    (no output)
    ```
- **Actual limitation:** `flutter analyze`, focused Flutter tests
  (`test/unit/mcq_generation_test.dart`,
  `test/unit/ai_generated_questions_parser_test.dart`,
  `test/unit/prompt_templates_test.dart`,
  `test/integration/ai_generation_service_test.dart`), widget tests, and the
  full Flutter test suite could not be executed locally because Flutter is not
  installed in Termux. CI could not be used because TASK 02 explicitly prohibits
  commit/push. The new integration tests therefore remain written-but-unexecuted
  in this environment.
- **Impact:** TASK 02 is implemented and locally pure-Dart verified, but its
  acceptance criteria requiring Flutter analysis and Flutter test execution are
  not fully validated; TASK 02 is recorded as `BLOCKED` with this remaining
  requirement, and TASK 03 has not been started.
- **Workaround applied:** Ran `dart format`, pure-Dart `dart analyze` on the
  changed pure-Dart files, a pure-Dart MCQ/parser/prompt/KQ2 smoke harness,
  localization generation, release-version consistency verification, and
  `git diff --check`.
- **Closure audit environment investigation (2026-12-29):**
  - Checked `command -v` for `flutter`, `dart`, `fvm`, `melos`, `act`, `gh`,
    `git`, `java`, `gradle`, `adb`, and `sdkmanager`. Only `dart`, `gh`, and
    `git` were present; `flutter`, `fvm`, `melos`, `act`, `java`, `gradle`,
    `adb`, and `sdkmanager` were absent.
  - Searched outside the current PATH in `/data/data/com.termux/files/home`,
    `/data/data/com.termux/files/usr`, and `/storage/emulated/0` (up to depth 8)
    for a `flutter` executable/directory or `flutter_tools.snapshot`; no Flutter
    SDK was found. `/opt`, `/usr/local`, and `/home` were not present in this
    environment.
  - Checked `pkg list-installed`; no Flutter, OpenJDK/Java, Gradle, or Android
    SDK package was installed. The available Dart SDK remains 3.14.3.
  - Inspected `.github/workflows/verify-tests.yml` and
    `.github/workflows/android-release.yml`. Both use `actions/checkout@v5` on
    a remote ref; `workflow_dispatch` can only verify the current remote commit
    (`origin/main` = `028a8fa506ee641fe1a8584dfd0d88cdd92f7c68`), not the
    uncommitted local TASK 01/TASK 02 changes. `gh` is authenticated and shows
    prior successful runs (`52235871677`, `52310183375`) for the old remote
    commit, but triggering them now would not verify the current working tree
    and commit/push is prohibited.
  - Additional pure-Dart closure checks passed:
    ```text
    $ dart --packages=.dart_tool/package_config.json \
        /data/data/com.termux/files/usr/tmp/opencode/mcq_smoke.dart
    MCQ_PURE_DART_CHECKS_OK
    $ dart --packages=.dart_tool/package_config.json \
        /data/data/com.termux/files/usr/tmp/opencode/task02_closure_checks.dart
    TASK02_CLOSURE_PURE_DART_CHECKS_OK
    $ dart format --output=none --set-exit-if-changed \
        lib/app lib/core lib/data lib/domain lib/features lib/main.dart test
    Formatted 221 files (0 changed)
    $ dart analyze lib/domain/services/prompt_templates.dart \
        lib/domain/services/ai_generated_questions_parser.dart \
        lib/domain/entities/ai_generated_question.dart \
        lib/domain/services/question_prompt.dart \
        lib/domain/services/ai_prompt_engine.dart \
        lib/domain/services/import_parser.dart
    No issues found!
    ```
- **Resolution (2026-12-29):** GitHub Actions workflow `Verify Tests` run
  `52449546499` tested commit
  `de7ffe4448d35c07b531015a5e642618fd5c11ed` on the temporary verification
  branch. Formatting, localization sync, `flutter analyze`, and all 493 tests
  passed (`All tests passed!`), including the focused MCQ tests and AI
  generation service integration tests. The blocker is resolved for TASK 02.
- **Current status:** RESOLVED — CI run 52449546499 passed.

---

## E-003 — External MCQ prompt omitted the shared global rules

- **Related task:** TASK 02 — Multiple Choice Question Generation (MCQ)
- **Type:** Confirmed defect (existing TASK 01 implementation gap)
- **Severity:** Medium
- **Affected files/components:** `lib/domain/services/prompt_templates.dart`
  (`PromptTemplateLibrary.defaultMcqPrompt` and
  `PromptTemplateLibrary.buildExternalPrompt`)
- **Description:** The internal MCQ prompt included
  `PromptTemplateLibrary.commonSystemPrompt`, but the external copy prompt used
  only `_mcqRoleIntro`, the specialized MCQ block, settings, contract and
  validation. Internal and external MCQ generation therefore did not share the
  same complete global rule set.
- **Evidence:** Code inspection of `buildExternalPrompt`: the `manualKq2`
  branch wrote `_mcqRoleIntro` instead of `commonSystemPrompt`; the default
  `defaultMcqPrompt` also omitted `commonSystemPrompt`. The new regression test
  `external MCQ prompt shares the same rules and remains KQ2-compatible` asserts
  both prompts contain `commonSystemPrompt`, `multipleChoiceInstructions` and
  `sharedValidationRules`.
- **Fix applied:** Added `commonSystemPrompt` to `defaultMcqPrompt` and to the
  external MCQ prompt path while preserving the legacy role intro, KQ2 contract
  and `QuestionPrompt.text` start/end compatibility.
- **Verification:** Pure Dart smoke harness `MCQ_PURE_DART_CHECKS_OK`; pure-Dart
  `dart analyze` reported no issues. Flutter tests remain blocked by E-002.
- **Resolution (2026-12-29):** Verified by GitHub Actions `Verify Tests` run `52449546499` on commit `de7ffe4448d35c07b531015a5e642618fd5c11ed` (493 tests passed), with subsequent task-cycle CI runs through `52482267318`.
- **Current status:** RESOLVED — verified by CI run 52449546499.

---

## E-004 — MCQ parser accepted malformed options and missed required checks

- **Related task:** TASK 02 — Multiple Choice Question Generation (MCQ)
- **Type:** Confirmed defect (existing parser validation gap)
- **Severity:** High
- **Affected files/components:**
  `lib/domain/services/ai_generated_questions_parser.dart`
- **Description:** The MCQ validation path used `_stringList`, which silently
  filtered non-string and blank option entries; a malformed five-entry list
  containing four valid strings could therefore pass as four options. It also
  did not reject case/whitespace/punctuation-normalized duplicate options,
  deterministically forbidden all/none options, multiple correct-answer fields,
  or a missing/blank MCQ explanation.
- **Evidence:** Code inspection of `_parseQuestion` and `_stringList` before
  TASK 02; the new tests in `test/unit/mcq_generation_test.dart` cover fewer/more
  than four options, empty/non-string options, zero/multiple correct answers,
  exact/normalized duplicate options, all/none options, character/word length
  imbalance, and missing/blank explanations.
- **Fix applied:** Added strict four-entry option parsing (no silent dropping),
  single-correct-answer checks including list/extra-field rejection, normalized
  duplicate detection via `QuestionDeduplicator.normalize`, deterministic
  all/none option rejection, and a required non-empty MCQ explanation check.
  Semantic distractor/source-grounding quality remains explicitly
  model-dependent rather than being falsely claimed as deterministic.
- **Verification:** Pure Dart smoke harness `MCQ_PURE_DART_CHECKS_OK`; pure-Dart
  `dart analyze` reported no issues. Flutter tests remain blocked by E-002.
- **Resolution (2026-12-29):** Verified by GitHub Actions `Verify Tests` run `52449546499` on commit `de7ffe4448d35c07b531015a5e642618fd5c11ed` (493 tests passed), with subsequent task-cycle CI runs through `52482267318`.
- **Current status:** RESOLVED — verified by CI run 52449546499.

---

## E-005 — MCQ response schema omitted explanation and option-count constraints

- **Related task:** TASK 02 — Multiple Choice Question Generation (MCQ)
- **Type:** Confirmed defect (schema/parser mismatch)
- **Severity:** Medium
- **Affected files/components:** `lib/domain/services/prompt_templates.dart`
  (`PromptTemplateLibrary.responseSchema`)
- **Description:** The MCQ structured-output schema had an `explanation`
  property but did not list it as required, and its `options` array had no
  `minItems`/`maxItems` constraints, while the prompt contract and parser require
  an explanation and exactly four options.
- **Evidence:** Code inspection before TASK 02; the new test
  `MCQ response schema requires four options and explanation` checks the schema.
- **Fix applied:** Added `explanation` to the MCQ required fields and
  `minItems: 4` / `maxItems: 4` to the MCQ options schema.
- **Verification:** Pure Dart smoke harness `MCQ_PURE_DART_CHECKS_OK`; pure-Dart
  `dart analyze` reported no issues. Flutter tests remain blocked by E-002.
- **Resolution (2026-12-29):** Verified by GitHub Actions `Verify Tests` run `52449546499` on commit `de7ffe4448d35c07b531015a5e642618fd5c11ed` (493 tests passed), with subsequent task-cycle CI runs through `52482267318`.
- **Current status:** RESOLVED — verified by CI run 52449546499.

---

## E-006 — Source exhaustion and partial MCQ results could fail the operation

- **Related task:** TASK 02 — Multiple Choice Question Generation (MCQ)
- **Type:** Confirmed defect (partial-result/source-exhaustion handling gap)
- **Severity:** Medium
- **Affected files/components:**
  `lib/domain/entities/ai_generated_question.dart`,
  `lib/domain/services/ai_generated_questions_parser.dart`,
  `lib/data/services/ai_generation_service.dart`
- **Description:** When the model returned an explicit empty `questions` array
  after earlier batches had already produced valid questions, or when the retry
  limit was reached after partial progress with only duplicates/invalid rows
  remaining, `AiGenerationService.run` could mark the operation failed instead
  of completing with the already-saved partial count and reporting the source
  limitation.
- **Evidence:** Code inspection of the `candidates.isEmpty` and `accepted.isEmpty`
  branches; new integration tests `insufficient source completes with partial
  results, not fabricated ones`, `within-batch MCQ duplicates are rejected
  before saving`, and `malformed MCQ responses fail safely without saving
  questions` were added to `test/integration/ai_generation_service_test.dart`.
- **Fix applied:** Added `AiBatchParseResult.sourceExhausted` for an explicit
  empty `questions` array; the service now stops on source exhaustion and
  completes with the real partial count, and preserves partial results when the
  retry limit is reached after some progress. This handling is restricted to
  non-flashcard MCQ generation so non-MCQ and flashcard generation keep their
  pre-TASK-02 behavior. Malformed responses with zero progress still fail safely
  as `invalidResponse`.
- **Verification:** Pure-Dart parser smoke checks confirmed
  `sourceExhausted`; the closure audit script
  `TASK02_CLOSURE_PURE_DART_CHECKS_OK` confirmed all six non-MCQ question types
  still parse valid rows and that MCQ strict checks remain active; pure-Dart
  `dart analyze` on the changed pure-Dart files reported no issues. The new
  integration tests are written but cannot be executed locally because
  Flutter/sqflite test tooling is unavailable (E-002).
- **Resolution (2026-12-29):** Verified by GitHub Actions `Verify Tests` run `52449546499` on commit `de7ffe4448d35c07b531015a5e642618fd5c11ed` (493 tests passed), with subsequent task-cycle CI runs through `52482267318`.
- **Current status:** RESOLVED — verified by CI run 52449546499.

---

## E-007 — CI verification run 52448999286 failed three tests

- **Related tasks:** TASK 01 and TASK 02
- **Type:** CI/test failure (confirmed defects in prompt library/tests)
- **Severity:** Medium
- **Tested commit:** `71f0fe56b207dc371d45ebb391247b3d48e49984`
- **Workflow run:** `52448999286` (`Verify Tests`, push on
  `verification/khiarati-full-task-cycle`)
- **Actual result:** Formatting, localization sync, and `flutter analyze`
  passed; `flutter test --reporter expanded` failed with 3 failing tests out of
  490 tests (`Some tests failed`).
- **Failing tests and evidence:**
  1. `test/unit/prompt_templates_test.dart` — `library exposes all eight
     specialized content types`: expected every specialized module to contain
     `MANDATORY RULES`; MCQ instructions began with `A. Understand the
     material` and lacked that heading.
  2. `test/unit/mcq_generation_test.dart` — `exactly one correct answer is
     required: zero and multiple fail`: test used `contains(...)` directly on a
     list of issue strings, comparing element equality rather than substring;
     actual issue list was `['Question 1 has no correct answer.']`.
  3. `test/widget/app_widgets_test.dart` — `the copy button copies the entire
     prompt`: the prompt screen became taller after TASK 01 added settings
     fields, so the copy button was off-screen at the default 800x600 test
     surface (`Offset(400.0, 1109.0)` outside root bounds) and the tap missed;
     clipboard remained null.
- **Fix applied:** Added the `MANDATORY RULES:` heading to the specialized MCQ
  instructions; changed the MCQ test assertions to search joined issue text;
  set the widget test surface size to `800x4500` before pumping the prompt
  screen (matching the existing prompt-display test).
- **Resolution (2026-12-29):** Rerun `52449546499` tested commit
  `de7ffe4448d35c07b531015a5e642618fd5c11ed`; formatting, localization sync,
  `flutter analyze`, and all 493 tests passed (`All tests passed!`).
- **Current status:** RESOLVED — rerun 52449546499 passed.

---

## E-008 — CI analyze lint failure in run 52451594821

- **Related task:** TASK 06
- **Type:** CI/analyze failure (test lint)
- **Severity:** Low
- **Tested commit:** `7c5729805f38864157c538d350393675b8f62266`
- **Workflow run:** `52451594821`
- **Actual result:** Formatting and localization checks passed; `flutter analyze`
  failed with `prefer_const_constructors` at
  `test/unit/study_tool_prompts_test.dart:450:54` for
  `final AiGenerationRequest terminologyRequest = AiGenerationRequest(...)`.
- **Fix applied:** Made the test request `const`.
- **Resolution (2026-12-29):** Rerun `52451869680` tested commit
  `42d237aabc36aa71a3f50113dba1840ccba0ffd3`; analyze and all 504 tests
  passed (`All tests passed!`).
- **Current status:** RESOLVED — rerun 52451869680 passed.

---

## E-009 — CI analyze failure in run 52455567625

- **Related task:** TASK 11
- **Type:** CI/analyze failure (compile error and lint)
- **Severity:** Low
- **Tested commit:** `03c43e72b4f89bfed08bf988566a86cb8cafb0dd`
- **Workflow run:** `52455567625`
- **Actual result:** Formatting and localization checks passed; `flutter analyze`
  failed with `undefined_class` for `AiFlashcard` in
  `lib/data/services/ai_generation_service.dart:484` (correct class:
  `AiGeneratedFlashcard`) and `prefer_const_declarations` for the PDF fixture in
  `test/unit/page_processing_test.dart:55`.
- **Fix applied:** Corrected the flashcard class name and made the PDF test
  fixture `const`.
- **Resolution (2026-12-29):** Rerun `52458378138` passed analyze and 520 tests; subsequent test-fixture fix also verified by the same successful run after commit `5994ee70da304bc2f565adb4f9b1715dece160e7`.
- **Current status:** RESOLVED — rerun 52458378138 passed.

---

## E-010 — Page-processing unit test fixtures deduplicated across pages in run 52456327172

- **Related task:** TASK 11
- **Type:** CI/test failure (test fixtures)
- **Severity:** Low
- **Tested commit:** `07bd034c63881031e90af7f28b26cc029fa609e5`
- **Workflow run:** `52456327172`
- **Actual result:** Analyze passed; four page-processing unit tests failed because
  fixture questions for different pages were lexically similar enough for
  `QuestionDeduplicator` to treat them as duplicates, so expected accepted counts
  were 1 instead of 2. Affected tests: processor independence, cancellation/resume,
  retryFailedOnly, literal terminology page scope.
- **Fix applied:** Used distinct per-page question/answer/objective fixtures and
  distinct literal terminology questions per page.
- **Resolution (2026-12-29):** Rerun `52458378138` passed analyze and 520 tests after fixture updates.
- **Current status:** RESOLVED — rerun 52458378138 passed.

---

## E-011 — CI analyze unnecessary import in run 52461812220

- **Related task:** TASK 15
- **Type:** CI/analyze lint failure
- **Severity:** Low
- **Tested commit:** `555d9820ad2e6f5b92f21939d3ad632b2df32b7b`
- **Workflow run:** `52461812220`
- **Actual result:** Formatting and localization checks passed; `flutter analyze`
  failed with `unnecessary_import` for `dart:async` in
  `test/unit/page_processing_test.dart:1`.
- **Fix applied:** Removed the redundant import.
- **Resolution (2026-12-29):** Rerun `52467717477` passed analyze and 531 tests after removing the redundant import.
- **Current status:** RESOLVED — rerun 52467717477 passed.

---

## E-012 — TASK 16 CI widget test missing page metrics in run 52478547370

- **Related task:** TASK 16
- **Type:** CI/test failure (progress persistence gap)
- **Severity:** Medium
- **Tested commit:** `5d2632a627c085ad4a612a88bd3ca76c489fbf26`
- **Workflow run:** `52478547370`
- **Actual result:** Analyze passed; widget test `progress screen shows real persisted counts, model and stages` failed because `Pages` metric was not shown: operation page progress fields were not persisted in SQLite and were lost on reload from `AiGenerationOperationRepository`.
- **Fix applied:** Added an additive file-backed sidecar (`ai_operation_progress.json`) in `AiGenerationOperationRepository` to persist and reload page progress fields without a schema migration.
- **Resolution (2026-12-29):** Added synchronous file-backed page-progress sidecar in `AiGenerationOperationRepository` (avoiding async file I/O in widget-test fake-async); canceled hanging run `52479144275`; rerun `52480576256` passed analyze and 531 tests.
- **Current status:** RESOLVED — run 52480576256 passed.

---

## E-013 — PDF requests sent extractor text instead of the PDF file (D1)

- **Related tasks:** TASK 11, TASK 17, Generation v2 Phase 1 (D1)
- **Type:** Confirmed code defect (high severity); **previously misclassified as an environmental/feature limitation**
- **Affected files/components:** `lib/data/services/ai_generation_service.dart` page path, `lib/domain/services/page_processing.dart` extractor.
- **Evidence / reproduction:** The Phase 1 red CI run `52517517233` failed the reproduction test because a PDF request contained only `text` and no `inlineData`/`fileData`; prompt contained extractor text (`Alpha source content`). The old hand-written extractor returns no text for ASCII85+Flate or TrueType-font PDFs and garbage for some LibreOffice exports; old extractor tests used simplified hand-written PDFs.
- **Impact:** Native PDFs were silently degraded or failed, and extractor text could be sent instead of the file.
- **Fix applied:** PDF generation now uses the native file path again: small PDFs are attached as `inlineData` (base64 PDF bytes) and large PDFs upload through the Files API and attach as `fileData/fileUri`; no extractor text appears in PDF requests. Form-feed text sources retain page-by-page processing.
- **Verification:** Phase 1 green CI run `52529964290` on commit `f65e41a4fdb9b580c901bdc1f0d65c34b3306d7f` passed formatting, analyze, and all tests, including inline PDF and large `fileUri` reproduction tests.
- **Current status:** RESOLVED — Phase 1 CI run `52529964290` green.

---

## E-014 — Physical Android emulator/device verification unavailable for TASK 18

- **Related task:** TASK 18
- **Type:** Environmental limitation (verification gap, not a code defect)
- **Severity:** Low
- **Affected files/components:** `lib/features/study_tools/study_tools_screen.dart`,
  `test/widget/study_tools_grid_test.dart`.
- **Evidence:** Flutter widget tests passed on GitHub Actions at 320×900 and
  430×900 logical surfaces in LTR and RTL; no Android emulator/device is
  available in the Termux environment or CI job for physical rendering checks.
- **Impact:** Narrow/wider phone layout, two-column count, order, RTL mirroring,
  non-truncation and callbacks are verified by widget tests and analyzer, but
  not on a physical Android device/emulator.
- **Current status:** OPEN / UNRESOLVED LIMITATION — state clearly in final
  verification report.

---

## E-015 — Page progress cache keyed by source prevented second generation (D2)

- **Related task:** Generation v2 Phase 1 (D2)
- **Type:** Confirmed code defect (high severity)
- **Affected files/components:** `lib/data/services/persisted_page_store.dart`, `lib/data/services/ai_generation_service.dart`.
- **Evidence / reproduction:** Red CI run `52517517233` failed both D2 reproduction tests: a second generation from the same source produced 0 questions (expected 2), and a second question type produced 0.
- **Fix applied:** Separated content cache (`pages_<owner>_<fingerprint>.json`, content only) from per-operation progress (`progress_<owner>_<operationId>.json`); operations start pending and resume only their own progress.
- **Verification:** D2 reproduction tests passed in green CI run `52529964290`; persisted store tests cover content/progress isolation.
- **Current status:** RESOLVED — Phase 1 CI run `52529964290` green.

---

## E-016 — First page consumed the whole requested count (D3)

- **Related task:** Generation v2 Phase 1 (D3)
- **Affected files/components:** `lib/domain/services/page_processing.dart`, `lib/data/services/ai_generation_service.dart`.
- **Type:** Confirmed code defect (high severity)
- **Evidence / reproduction:** Red CI run `52517517233` D3 test failed: prompts never contained later page text because page 1 consumed all 6 requested items.
- **Fix applied:** `PageByPageProcessor` allocates quotas across all usable remaining pages before generation and redistributes any shortfall to later pages; `generatePageWithQuota` respects the per-page quota.
- **Verification:** D3 test passed in green CI run `52529964290`; later pages received requests and saved questions were spread across pages.
- **Current status:** RESOLVED — Phase 1 CI run `52529964290` green.

---

## E-017 — Stopping marked a partial page as completed (D4)

- **Related task:** Generation v2 Phase 1 (D4)
- **Affected files/components:** `lib/domain/services/page_processing.dart`, `lib/data/services/ai_generation_service.dart`.
- **Type:** Confirmed code defect (high severity)
- **Evidence / reproduction:** Red CI run `52517517233` D4 test failed: expected `SourcePageStatus.pending`, actual `SourcePageStatus.completed` after cancellation during page generation.
- **Fix applied:** On stop, valid partial results are preserved/deduped but the page and remaining pages stay pending; resume revisits the page without duplicating accepted questions.
- **Verification:** D4 unit test and updated cancellation/resume test passed in green CI run `52529964290`.
- **Current status:** RESOLVED — Phase 1 CI run `52529964290` green.

---

## E-018 — Fatal API errors repeated per page and hidden (D5)

- **Related task:** Generation v2 Phase 1 (D5)
- **Affected files/components:** `lib/domain/services/page_processing.dart`, `lib/data/services/ai_generation_service.dart`.
- **Type:** Confirmed code defect (high severity)
- **Evidence / reproduction:** Red CI run `52517517233` D5 test expected `invalidKey` after 1 request; actual `pageProcessingIncomplete` after requests to every page.
- **Fix applied:** Processor supports fatal error propagation; service classifies authentication, quota, request and related fatal codes, stops immediately, preserves saved questions, and reports the real code. UI already maps those codes; page-processing failure maps through localized error.
- **Verification:** Authentication (`invalidKey`) and quota (`quota`) tests passed in green CI run `52529964290`, each with exactly one request.
- **Current status:** RESOLVED — Phase 1 CI run `52529964290` green.

---

## E-019 — Terminology term check skipped without source text (D6)

- **Related task:** Generation v2 Phase 1 (D6)
- **Affected files/components:** `lib/domain/services/ai_generated_questions_parser.dart`, `lib/domain/entities/ai_generation_request.dart`.
- **Type:** Confirmed code defect (medium severity)
- **Evidence / reproduction:** Red CI run `52517517233` D6 test expected terminology rejection with empty `sourceText`; parser accepted the question.
- **Fix applied:** Added optional `sourceQuotes` to requests (Phase 3 knowledge-map hook) and fail-closed verification using source text and/or quotes; empty source+quotes rejects unverifiable terminology and definitions instead of skipping. Source-quote acceptance test added.
- **Verification:** D6 fail-closed and source-quote tests passed in green CI run `52529964290`.
- **Current status:** RESOLVED — Phase 1 CI run `52529964290` green.

---

## E-020 — Synchronous progress sidecar blocked UI thread and never pruned (D7)

- **Related task:** Generation v2 Phase 1 (D7)
- **Affected files/components:** `lib/data/repositories/ai_generation_operation_repository.dart`, `test/widget/ai_generation_widget_test.dart`.
- **Type:** Confirmed code defect (medium severity)
- **Evidence / reproduction:** Red CI run `52517517233` D7 test expected ≤50 entries; sidecar retained all 55; code inspection showed synchronous read/rewrite on every update.
- **Fix applied:** Asynchronous serialized write queue with atomic writes, 7-day retention and 50-entry cap pruning; widget test now overrides the repository with a static operation repository instead of forcing synchronous production behavior.
- **Verification:** D7 pruning test and widget tests passed in green CI run `52529964290`.
- **Current status:** RESOLVED — Phase 1 CI run `52529964290` green.

---

## E-021 — Misleading reports and benchmark interpretation (D8)

- **Related task:** Generation v2 Phase 1 (D8)
- **Type:** Documentation defect (medium severity)
- **Affected files/components:** `ERRORS.md`, `FINAL_ERROR_REPORT.md`, `docs/generation-benchmarks.md`, `docs/generation-pipeline-audit.md`.
- **Correction applied:** Reclassified E-013 as code defect D1; documented simplified hand-written PDF extractor tests; marked TASK 17 benchmark as mocked scheduling only (not real Gemini performance; 10/20 acceptance was the script's mocked one-per-page behavior); corrected stale pending/blocked summary sections. E-014 remains open until owner tests on a real phone.
- **Current status:** RESOLVED — documentation corrected in Phase 1.

---

## E-022 — Regression from D6: native PDF Definitions and terminology rejected

- **Related task:** Generation v2 Phase 1 follow-up (D6 regression)
- **Type:** Confirmed code regression (high severity)
- **Affected files/components:** `lib/domain/services/ai_generated_questions_parser.dart`, `lib/data/services/ai_generation_service.dart`, `test/integration/generation_v2_phase1_test.dart`.
- **Evidence / reproduction:** Native PDF requests send `sourceKind: 'pdf'`, `sourceText: ''` and no `sourceQuotes`; D6 fail-closed validation rejected every Definitions and English terminology item. Failing service-level reproduction tests for both types ran in red CI `52572605194` (commit `6573b6890871eb1b746c6ff60ee8c2e222822fe3`), both failed with status `failed` instead of `completed`.
- **Fix applied:** Parser now skips the literal-source/term-source check only for native PDF requests with no extracted text or quotes (`sourceKind == 'pdf'` and empty verification sources), restoring previous behavior for that path; text sources remain strict/fail-closed, and quote validation still applies when `sourceQuotes` are present. Updated D6 unit test to use a text source for fail-closed coverage and added native-PDF acceptance unit test.
- **Verification:** Green CI `52573696686` on commit `6b74453ea202d4313334ce419895e3eb36d25eb8` passed formatting, analyze, and all tests including the new service-level PDF Definitions/terminology tests.
- **Phase 3 update:** The temporary native-PDF exemption was removed in Part B; PDF Definitions/terminology now validate against knowledge-map quotes and the updated service tests pass in Verify Tests run `52969545459`.
- **Current status:** RESOLVED — original fix CI run `52573696686` green; exemption superseded by Phase 3 knowledge-map quotes (green run `52969545459`).

---

## E-023 — Local Flutter verification and CI push unavailable for UI/UX reorganization

- **Related task:** TASK_00–TASK_12 (UI/UX reorganization)
- **Affected files/components:** verification environment (Termux on Android; no Flutter/Java/Gradle).
- **Type:** Environment limitation.
- **Evidence / reproduction:** `flutter` is not installed in Termux; only a standalone Dart SDK is available, which cannot resolve `package:flutter/*` imports. This prompt's safety rules forbid pushing changes without explicit authorization, so GitHub Actions cannot run for the local changes.
- **Impact:** Flutter analyze, widget/integration/unit test execution, formatting via Flutter's Dart SDK, localization sync CI, and APK build cannot be verified for these changes. Local `node tool/gen_l10n.mjs`, `dart format` (with project language version) and pure-Dart syntax checks remain available.
- **Attempted fix / next step:** Performed local generator/format validation; full verification requires committing/pushing to a CI-enabled ref with owner authorization, or running `flutter analyze` + `flutter test` on a Flutter-capable machine.
- **Resolution (Step 0):** The owner authorized Step 0 commit/push to `main`. GitHub Actions Verify Tests run `52955159901` passed formatting, localization sync, `flutter analyze` and all 591 tests on commit `147974713f168568a3b7d3dc1be70ecf6c30bd07`. Local Flutter/Java/Gradle remains unavailable in Termux; physical-device limitation remains E-014. Build & Release/APK was not run (not requested).
- **Current status:** RESOLVED for CI verification; local Termux Flutter/APK verification remains unavailable.

---

## E-024 — AI generation pre-save review step not separately introduced

- **Related task:** TASK_03 / TASK_12 (UI/UX reorganization).
- **Affected files/components:** `lib/features/question_banks/bank_study_screen.dart`, `lib/features/subjects/setup_screen.dart`, `lib/features/ai_generation/generation_progress_screen.dart`, `lib/data/services/ai_generation_service.dart`.
- **Type:** Unclear/partial requirement implementation gap.
- **Problem:** The approved target sequence mentions reviewing generated results before saving. The existing AI generation pipeline intentionally validates, rejects and incrementally saves each accepted batch transactionally (a durable product/safety guarantee preserved by this task). A separate pre-save review/edit screen for the AI path was not introduced because doing so would require changing the incremental save pipeline/architecture; validation/rejection still prevent invalid results from being saved, and the completed progress screen links to the saved bank. The existing lecture-generation review screen remains available for PDF lecture generation.
- **Impact:** Users cannot edit a batch before the AI pipeline saves it; this conflicts with the literal “review before saving” wording for that workflow.
- **Attempted fix / next step:** Preserve existing incremental safety; if product requires pre-save review, define whether generated batches become drafts (schema/operation change) without data loss, and implement with dedicated migration/tests.
- **Current status:** OPEN — pending product decision (not a verification blocker; all existing tests pass in CI run `52955159901`).

---

## E-025 — All-session study time/session totals are not stored

- **Related task:** TASK_08 (Statistics).
- **Affected files/components:** `lib/features/statistics/statistics_screen.dart`, `lib/data/repositories/statistics_repository.dart`, database schema.
- **Type:** Unclear requirement / data-model limitation.
- **Problem:** The database stores attempt timestamps and exam durations/history, but no per-study-session duration records for ordinary quizzes. The Statistics screen therefore shows real questions answered today, correct/incorrect today, completed exams and existing metrics, and explicitly notes that study time is recorded for timed exams only; it does not fabricate total/today/week study hours or ordinary-session counts.
- **Impact:** The literal list of study-time metrics cannot be populated accurately from current storage without a new data-capture feature/schema change (not approved here).
- **Current status:** OPEN — documented limitation, no fabricated data.

---

## E-026 — Workspace bank routing regression for answer-based types (P0)

- **Related task:** TASK_10 / TASK_12.
- **Type:** Confirmed regression.
- **Problem:** `WorkspaceScreen._openBank` was changed to route every question bank to `BankStudyScreen`, removing the previous direct `AnswerBankScreen` route for fill-blank, open-answer, terminology, definitions and understanding/analysis banks.
- **Fix applied:** Added `bank_routing.dart` (`isAnswerBasedBank`, `bankDestinationFor`) and restored routing: MCQ/True-False → `BankStudyScreen`; answer-based → `AnswerBankScreen`; flashcards → `FlashcardsScreen`. Applied consistently in Workspace, subject type bank lists, Home last activity and unfinished-work bank navigation.
- **Tests added:** `test/widget/bank_routing_test.dart` covers mapping and Workspace/KindBanks navigation for every question type and flashcard study/manage.
- **Verification:** Verified by green Verify Tests run `52955159901` on commit `147974713f168568a3b7d3dc1be70ecf6c30bd07` (591 tests passed, format/l10n/analyze green). **Status: CLOSED.**

---

## E-027 — Same-as-source prompt rules conflicted with terminology extraction (P0)

- **Related task:** TASK_03.
- **Type:** Confirmed defect / requirement conflict.
- **Problem:** The new general same-as-source rules ("preserve source language; do not translate") could conflict with English terminology extraction (which must return exact English terms from Arabic material), and did not explicitly forbid explanatory sentences, mixed Arabic/English answers or invented Arabic translations. `AiGenerationService` also stored `outputLanguage: 'source'` directly as bank metadata, which bank export/import validation does not accept (`ar`/`en`/`mixed` only).
- **Fix applied:** Made shared language rules content-type aware. Terminology prompts now explicitly distinguish same-as-source question wording from literal English `correct_answer` extraction, forbid translated/mixed/sentence/extra-phrase answers, preserve bilingual source wording, and apply to Arabic-only, English-only and bilingual sources. Non-terminology types keep preserve-source/no-invented-facts rules. Parser now rejects Arabic/mixed, sentence-like, or overly long terminology answers. Added `OutputLanguage` helper and normalized bank metadata language (`ar`/`en`/`mixed`; missing evidence such as native PDFs without extracted text stays `unknown`, never English) while keeping `source` in the generation prompt and instructing the model to follow the attached source language. Bank transfer accepts `unknown` additively. Explicit Arabic/English choices remain translation-capable.
- **Tests added:** expanded `test/unit/output_language_prompt_test.dart`, new `test/unit/output_language_test.dart`; existing prompt/parser tests preserved.
- **Verification:** Verified by green Verify Tests run `52955159901` on commit `147974713f168568a3b7d3dc1be70ecf6c30bd07` (591 tests passed, format/l10n/analyze green), including Arabic PDF source metadata/prompt tests. **Status: CLOSED.**

---

## E-028 — Home removed discoverable access to multiple unfinished banks (P1)

- **Related task:** TASK_01.
- **Type:** Confirmed regression / incomplete requirement.
- **Problem:** Simplified Home removed unfinished-bank listing and showed only the first incomplete AI generation operation, leaving no clear entry point to other unfinished banks.
- **Fix applied:** Added `UnfinishedWorkScreen` listing all incomplete AI operations and all incomplete banks (with resume via latest operation or correct bank destination). Home keeps the approved concise layout and exposes one compact `Unfinished work` card with counts when work exists. Last activity uses the bank-type-aware destination helper.
- **Tests updated/added:** `test/widget/home_unfinished_banks_test.dart` verifies multiple unfinished banks, unfinished generation resume, Last Activity navigation and narrow RTL layout.
- **Verification:** Verified by green Verify Tests run `52955159901` on commit `147974713f168568a3b7d3dc1be70ecf6c30bd07` (591 tests passed, format/l10n/analyze green). **Status: CLOSED.**

---

## E-029 — Workspace source refresh/legacy fallback inconsistency (P1)

- **Related task:** TASK_04 / TASK_10.
- **Type:** Confirmed defect.
- **Problem:** Workspace pull-to-refresh did not invalidate `sourcesProvider`, subject return paths did not refresh all caches, and Workspace overview/assistant source summaries fell back to legacy `materials.source_*` columns even after migrated source rows were deleted.
- **Fix applied:** Workspace refresh and subject return/refresh now invalidate source/material/bank/statistics caches; source add/rename/replace/delete refresh via canonical subject source providers; removed stale legacy-column fallback from Workspace display. Migration copy-forward remains unchanged.
- **Tests added:** `test/widget/source_management_test.dart` covers add, preview, rename, replace, delete, subject association, overview refresh and generation source filtering (text/PDF).
- **Verification:** Verified by green Verify Tests run `52955159901` on commit `147974713f168568a3b7d3dc1be70ecf6c30bd07` (591 tests passed, format/l10n/analyze green). **Status: CLOSED.**

---

## E-030 — ImportService could silently create/mix MCQ banks for other types (P1)

- **Related task:** TASK_05.
- **Type:** Confirmed defect / type-integrity risk.
- **Problem:** `ImportService.commit` defaulted missing `questionType` to `multipleChoice` when `materialId` was provided and accepted non-MCQ `questionType`/`resourceKind` values while always inserting MCQ question rows. Manual JSON flow allowed selecting non-MCQ prompts whose KQ2/legacy importer cannot validate/import them, and existing-bank imports could target non-MCQ/flashcard banks.
- **Fix applied:** ImportService now requires explicit `questionType` for material-scoped new banks, validates `resourceKind`, rejects non-MCQ/flashcard destinations and mismatched existing bank/material/type context, while preserving legacy KQ2/KHIARATI_MCQ_V1 new-bank behavior. Manual JSON workflow keeps real prompts for all types but shows a clear notice and disables validation/import for non-MCQ types; existing-bank type mismatch is explicitly checked. Bank Study only exposes KQ2 import for MCQ question banks and routes answer-bank empty state to AnswerBankScreen.
- **Tests added:** `test/integration/import_destination_type_test.dart` (all question types/rejections, material/existing/legacy destinations), non-MCQ manual widget test in `ia_reorganization_test.dart`; fixed `_DelayedImportService` override signature in `app_widgets_test.dart`.
- **Verification:** Verified by green Verify Tests run `52955159901` on commit `147974713f168568a3b7d3dc1be70ecf6c30bd07` (591 tests passed, format/l10n/analyze green). **Status: CLOSED.**

---

## E-031 — Statistics completed-exam count was capped by recent-history limit (P1)

- **Related task:** TASK_08.
- **Type:** Confirmed defect.
- **Problem:** `StatisticsScreen` displayed `scopedExams.length` for “Completed exams”, but `recentExams` is limited to 10, so the total was wrong beyond 10 exams.
- **Fix applied:** Added `completedExams` to `StatisticsSnapshot`, computed by `StatisticsRepository` with a scoped `COUNT(*) FROM exams` query; screen now displays the true count. `recentExams` remains limited to history display.
- **Tests added:** `test/integration/statistics_exams_test.dart` verifies 13 exams counted exactly and scoped per bank.
- **Verification:** Verified by green Verify Tests run `52955159901` on commit `147974713f168568a3b7d3dc1be70ecf6c30bd07` (591 tests passed, format/l10n/analyze green). **Status: CLOSED.**

---

## E-032 — Existing `ImportService` test subclass became incompatible (compile blocker)

- **Related task:** TASK_05 / TASK_12.
- **Type:** Test compile regression.
- **Problem:** Adding optional named parameters to `ImportService.commit` made `_DelayedImportService.commit` in `test/widget/app_widgets_test.dart` an invalid override.
- **Fix applied:** Updated the subclass signature to include `materialId`, `questionType`, `resourceKind` and imported `AiQuestionType`.
- **Verification:** Verified by green Verify Tests run `52955159901` on commit `147974713f168568a3b7d3dc1be70ecf6c30bd07` (591 tests passed, format/l10n/analyze green). **Status: CLOSED.**

---

## E-033 — CI run 52950068276 failed analyze on first Step 0 push

- **Related task:** Step 0 / TASK_12.
- **Type:** CI/analyzer failure.
- **Evidence:** Verify Tests run `52950068276` on commit `73ad12e` failed at `flutter analyze` with:
  - `prefer_const_constructors` in `lib/features/home/unfinished_work_screen.dart:311`
  - `invalid_null_aware_operator` in `lib/features/question_banks/bank_study_screen.dart:163`
  - `non_bool_operand` in `test/unit/output_language_prompt_test.dart:171`
- **Fix applied:** Made the `TextStyle` const, removed the unnecessary `?.` (Dart promotion), and replaced the erroneous matcher `||` expression with a single `contains('English-only or bilingual')` assertion. Re-run and final green status to be recorded after push.
- **Verification:** Final green Verify Tests run `52955159901` on commit `147974713f168568a3b7d3dc1be70ecf6c30bd07` (591 tests). **Status: RESOLVED.**

---

## E-034 — CI run 52950798135 failed four widget tests after analyzer fix

- **Related task:** Step 0 / TASK_12.
- **Type:** Test failures (widget-test synchronization / fake-async file I/O).
- **Evidence:** Verify Tests run `52950798135` on commit `5bd21a7` passed format/l10n/analyze but failed:
  - `source_management_test.dart`: tapped `Overview` while Workspace was still rebuilding after source invalidation (no widget found).
  - `bank_routing_test.dart` (Workspace loop): tapped next bank before the popped destination route had finished disappearing.
  - `bank_routing_test.dart` (subject type test): reused one test across two route stacks; flashcard bank tap ran before second tree/route settled.
  - `home_unfinished_banks_test.dart`: timed out 10 minutes after `AiGenerationOperationRepository.insert`, whose sidecar file persistence uses real I/O inside the fake-async widget test zone.
- **Fix applied:** Wait for Workspace tabs after source add; wait until destination route is gone before next bank; split answer/flashcard subject tests and assert capability controls; wrap operation sidecar insert in `tester.runAsync`.
- **Verification:** Final green Verify Tests run `52955159901` on commit `147974713f168568a3b7d3dc1be70ecf6c30bd07` (591 tests). **Status: RESOLVED.**

---

## E-035 — CI run 52953443888 failed four tests and exposed missing `resourceKind` mapping

- **Related task:** Step 0 / TASK_12.
- **Type:** Production defect plus widget-test timing failures.
- **Evidence:** Verify Tests run `52953443888` on commit `dd4da91` passed format/l10n/analyze but failed:
  - `BankRepository.overviews` selected `resource_kind` in SQL but did not pass it to `BankOverview`, so every bank appeared as `resourceKind: 'questions'`; flashcard collections disappeared from Workspace and Subjects → Flashcards (`bank_routing_test.dart` two failures).
  - `home_unfinished_banks_test`: asserted the unfinished-generation summary before its provider resolved.
  - `source_management_test`: opened the source menu while the save dialog/Workspace refresh was still settling after rename.
- **Fix applied:** Map `resource_kind` into `BankOverview`; wait for the unfinished summary provider; settle after source add/rename/replace/delete saves before opening menus.
- **Verification:** Final green Verify Tests run `52955159901` on commit `147974713f168568a3b7d3dc1be70ecf6c30bd07` (591 tests). **Status: RESOLVED.**

---

## E-036 — CI run 52954492101 failed Home unfinished-generation test

- **Related task:** Step 0 / TASK_12.
- **Type:** Widget-test fake-async I/O limitation.
- **Evidence:** Verify Tests run `52954492101` on commit `70263c3` passed format/l10n/analyze and all tests except `home_unfinished_banks_test.dart: unfinished generation remains resumable and last activity opens`. Home's real `incompleteAiOperationsProvider` calls `AiGenerationOperationRepository.incomplete()`, which reads `ai_operation_progress.json` via real `dart:io` futures that do not complete inside `testWidgets`' fake-async zone, so the provider stayed loading and operations count stayed 0.
- **Fix applied:** Inject a static in-memory `AiGenerationOperationRepository` override for the Home/UnfinishedWork widget test (known operations, no file sidecar I/O), keeping the production repository untouched. The database/repository persistence path is covered by non-widget service/integration tests.
- **Verification:** Final green Verify Tests run `52955159901` on commit `147974713f168568a3b7d3dc1be70ecf6c30bd07` (591 tests). **Status: RESOLVED.**

---

## E-037 — CI run 52963128127 failed new study-mode loop tests

- **Related task:** Part A / study modes.
- **Type:** Widget-test route-stack reset issue.
- **Evidence:** Verify Tests run `52963128127` on commit `84574c3` passed format/l10n/analyze; only `study_all_types_test.dart` loops failed: after the first mode opened `AnswerPracticeScreen`/`QuizScreen`, the next `pumpWidget` retained the pushed route stack, so the next mode tap left the previous screen's mode (`smartRetry`) in place.
- **Fix applied:** Reset the widget tree with `pumpWidget(const SizedBox.shrink())` before each loop iteration in `pumpBank`, clearing the navigator stack.
- **Verification:** Green Verify Tests run `52963676523` on commit `75097994f74694b00013d4fcf2192043dc636062`; signed test APK Build & Release run `52964091380` passed. **Status: RESOLVED.**

---

## E-038 — CI run 52969078639 failed analyze for Phase 3 commit

- **Related task:** Part B / Phase 3 knowledge map.
- **Type:** Analyzer lint/import issues.
- **Evidence:** Verify Tests run `52969078639` on commit `07dff01` passed format/l10n but failed analyze: `prefer_const_constructors` at `knowledge_map_service.dart:249` and unused `knowledge_map.dart` import in `knowledge_map_service_test.dart`.
- **Fix applied:** Added `const` to the exception and removed the unused test import.
- **Verification:** Green Verify Tests run `52969545459` on commit `f4f9e36841ebf4b8d3f3674666ce8d6a2a74882a`. **Status: RESOLVED.**

---

## E-039 — CI run 52971858281 failed analyze for Phase 4 commit

- **Related task:** Part C / Phase 4 streaming pipeline.
- **Type:** Analyzer lint/cleanup issues.
- **Evidence:** Verify Tests run `52971858281` on commit `aafe719` failed analyze with `prefer_is_empty` in `ai_generation_service.dart`, unused `_sseResponseFromText` in the new integration test, and `prefer_const_constructors` in `generation_allocator_test.dart`.
- **Fix applied:** Replaced the length check with `isEmpty`, removed the unused test helper, and made the blank page fixture const.
- **Verification:** Green Verify Tests run `52973061221` on commit `ead40774a184151baf44b1370ffa6941e1100ed0`. **Status: RESOLVED.**

---

## E-040 — CI run 52972315005 failed three Phase 4 integration tests

- **Related task:** Part C / Phase 4 streaming pipeline.
- **Type:** Test synchronization/assertion issues plus 429 retry failure under investigation.
- **Evidence:** Verify Tests run `52972315005` on commit `285b4d8` passed analyze and most tests; `streaming_generation_test.dart` failed: incremental test checked `onUpdate` before callback ran; broken-stream resume test incorrectly expected the second prompt's item subset to be disjoint from the first prompt (it should be disjoint from already-saved item ids); 429 test returned failed status.
- **Fix applied:** Wait for the onUpdate callback, compare remaining prompt item ids against persisted done ids, and include error code/detail in the 429 assertion for diagnosis. Pending CI re-run.
- **Verification:** Green Verify Tests run `52973061221` on commit `ead40774a184151baf44b1370ffa6941e1100ed0` (the 429 failure was caused by the concurrent plan-store write race fixed in Part D). **Status: RESOLVED.**

---

## E-041 — CI run 52977294380 failed analyze and exposed accepted-decision bug

- **Related task:** Part D / Phase 5 verification.
- **Type:** Analyzer cleanup plus logic bug in verification decision mapping.
- **Evidence:** Verify Tests run `52977294380` on commit `242d60a` failed analyze: nullable variable lint at `finalizeDrafts`, unused import in `verification_pipeline_test.dart`, and unused/invalid `const QuestionVerifier()` in `question_verifier_test.dart`. While fixing the lint, noticed `decisions[id] ?? 'verifierFailure'` converted an accepted `null` decision into `verifierFailure`; corrected to preserve `null` accepted decisions while defaulting missing keys to `verifierFailure`.
- **Fix applied:** Use `containsKey` to distinguish accepted `null` from missing entries; remove unused imports/variable.
- **Verification:** Final Phase 5 green Verify Tests run `52982412280` on commit `994b97acfb678c101406864618852790df0e4df3`. **Status: RESOLVED.**

---

## E-042 — CI run 52977620578 failed Phase 5 tests and exposed concurrent file-store race

- **Related task:** Part D / Phase 5 verification.
- **Type:** Concurrency bug in file-backed plan/draft stores plus test assertion issues.
- **Evidence:** Verify Tests run `52977620578` on commit `9813785` passed analyze; parallel/429 streaming tests failed because concurrent workers saved `GenerationPlanStore` through the same `.tmp` path (`PathNotFoundException` on rename), and verification tests/unit prompt test had assertion/diagnostic issues (`QuestionVerifier` prompt legitimately mentions that explanation is omitted; paused progress screen shows the stopped message).
- **Fix applied:** Serialized `GenerationPlanStore.save` and `GenerationDraftStore.save` through an internal write queue; removed the incorrect progress-screen assertion; fixed verifier prompt test to check that the candidate explanation text is absent; added operation error details to verification test assertions for diagnosis.
- **Verification:** Final Phase 5 green Verify Tests run `52982412280` on commit `994b97acfb678c101406864618852790df0e4df3`. **Status: RESOLVED.**

---

## E-043 — CI run 52978313588 failed Phase 5 tests due to unmodifiable draft list

- **Related task:** Part D / Phase 5 verification.
- **Type:** Runtime bug in draft list initialization.
- **Evidence:** Verify Tests run `52978313588` on commit `c241902` passed analyze and the parallel/429 streaming tests after the store queue fix; all accurate-mode verification tests failed with `Unsupported operation: Cannot add to an unmodifiable list` because `GenerationDraftStore.load` returned a const empty list that the service later mutated.
- **Fix applied:** Return a fresh mutable list from `GenerationDraftStore.load` and copy loaded drafts into a mutable list in the service.
- **Verification:** Final Phase 5 green Verify Tests run `52982412280` on commit `994b97acfb678c101406864618852790df0e4df3`. **Status: RESOLVED.**

---

## E-044 — CI run 52978911772 verification assertions failed after draft fix

- **Related task:** Part D / Phase 5 verification.
- **Type:** Regeneration dedupe bug plus diagnostic assertions.
- **Evidence:** Verify Tests run `52978911772` on commit `8e94805` passed analyze and streaming tests; accurate verification operations completed but accepted/rejected outcomes were wrong because the original failed draft candidate remained in the dedupe list and blocked its own regenerated replacement. Tests also needed detailed failure diagnostics for rejected reasons.
- **Fix applied:** Remove each failed draft's original dedupe record before regenerating once; added rejection-reason diagnostics to verification assertions.
- **Verification:** Final Phase 5 green Verify Tests run `52982412280` on commit `994b97acfb678c101406864618852790df0e4df3`. **Status: RESOLVED.**

---

## E-045 — CI run 52980516696 verifier mock matched the prompt title

- **Related task:** Part D / Phase 5 verification.
- **Type:** Test fixture bug.
- **Evidence:** Verify Tests run `52980516696` on commit `6240975` passed analyze and streaming tests; verification tests all recorded `verifierFailure` because the test mock's `QUESTION (\S+)` regex also matched the prompt title "QUESTION VERIFICATION", producing an unknown questionId. The verifier-failure test used HTTP 500, which the client legitimately retried (8 HTTP calls).
- **Fix applied:** Restrict the mock regex to item ids (`QUESTION (p\d+-i\d+)`) and use a non-retryable HTTP 400 for the simulated verifier failure.
- **Verification:** Final Phase 5 green Verify Tests run `52982412280` on commit `994b97acfb678c101406864618852790df0e4df3`. **Status: RESOLVED.**

---

## E-046 — CI run 52981211725 verifier failure fixture still retried

- **Related task:** Part D / Phase 5 verification.
- **Type:** Test fixture message classification issue.
- **Evidence:** Verify Tests run `52981211725` on commit `ae38ffc` passed all verification assertions except verifier-failure request count (expected 2, actual 8): the mock's 400 body text "verifier unavailable" matched the client's transient server error keyword and was retried.
- **Fix applied:** Change the mock failure message to "verifier rejected" so it is a non-retryable request error.
- **Verification:** Final Phase 5 green Verify Tests run `52982412280` on commit `994b97acfb678c101406864618852790df0e4df3`. **Status: RESOLVED.**

---

## Confirmed defects

- Historical TASK 02 items E-003–E-006 are resolved and verified by CI; see their entries above.
- Generation v2 Phase 1 confirmed defects E-013 and E-015–E-020 are resolved and verified by green CI run `52529964290`; E-021 is a corrected documentation defect.

## Suspected issues

*(none recorded yet)*

## Environmental limitations

- E-014 — no physical Android emulator/device verification for TASK 18; remains **OPEN** until the owner tests on the phone.
- E-023 — no local Flutter verification and no authorized push/CI for the UI/UX reorganization; remains **OPEN**.
- E-024/E-025 — documented requirement/data-model limitations in this task system; remain **OPEN** pending product decision.
- E-026–E-032 — independent review defects fixed locally; remain **OPEN** until Flutter tests/CI verification (E-023).

## Resolved errors

- E-001, E-002 — resolved by CI run `52449546499` (493 tests).
- E-003–E-006 — TASK 02 defects fixed and verified by CI run `52449546499`.
- E-007–E-012 — CI/test failures fixed and verified by later task-cycle runs through `52482267318`.
- E-013 — D1 PDF defect fixed; verified by Phase 1 CI run `52529964290`.
- E-015–E-020 — D2–D7 defects fixed; verified by Phase 1 CI run `52529964290`.
- E-021 — D8 documentation corrections applied in Phase 1.
- E-022 — D6 native PDF regression fixed and verified by CI run `52573696686`.

---

## E-047 — Initial implementation compile blockers in material import and bank resume

- **Severity:** High (compile failure before CI).
- **Related task:** TASK 05, TASK 13, TASK 15.
- **Description / evidence:** Local `dart analyze` reported `undefined_method: extractJsonObject` in `material_import.dart`; manual review found a missing `MaterialImportException` import in `material_import_screen.dart`, a removed `_openGroup` reference still present in `import_screen.dart`, and an unpromoted nullable `latestOperation` in `bank_study_screen.dart`. A dead `import` and `const` findings were also present.
- **Root cause:** New/refactored screens referenced helpers without importing their defining libraries and Dart flow analysis did not promote a nullable local through a derived boolean.
- **Files:** `lib/domain/services/material_import.dart`, `lib/features/import_questions/material_import_screen.dart`, `lib/features/import_questions/import_screen.dart`, `lib/features/question_banks/bank_study_screen.dart`.
- **Fix:** Imported the shared JSON extractor/service, restored an `_openGroup` compatibility delegate to direct post-import navigation, and null-checked/promoted `latestOperation` directly; removed unused imports.
- **Verification:** Analyzer passed on green Verify Tests run `53120701037` (commit `88752d5`). **Status: RESOLVED.**

---

## E-048 — CI run 53120379015 analyzer failures after initial push

- **Severity:** High (CI analyze failure).
- **Related task:** TASK 01, TASK 12, TASK 13, TASK 17.
- **Description / evidence:** Run `53120379015` failed at Analyze with 21 findings: `prefer_const_declarations` in `material_import.dart`, unnecessary import in `generation_progress_screen.dart`, unused `bank_overview.dart` import in `material_import_screen.dart`, non-const constructors in `json_management_test.dart`, and test compile errors in `new_tasks_regression_test.dart` (raw schema `Map<dynamic,dynamic>` casts, nonexistent `AiQuestionType.flashcards`, missing `AiBatchParseResult`/`AiFlashcardParseResult` import). Test fixtures also initially omitted the shared source text required for terminology/definitions validation.
- **Root cause:** Analyzer info is fatal in this repository; test fixtures assumed an enum member that does not exist (flashcards are parsed by `parseFlashcards`, not an `AiQuestionType`) and lacked entity import/type casts.
- **Fix:** Added missing imports/casts, separated flashcard parsing from the seven question-type fixtures, corrected const usage, and updated shared source fixture.
- **Verification:** Fixed in commit `eeda2d9`; analyze passed in run `53120550397` up to remaining const errors documented in E-049, and fully passed in `53120701037`. **Status: RESOLVED.**

---

## E-049 — CI run 53120550397 const-expression errors in new integration tests

- **Severity:** Medium (CI analyze failure).
- **Related task:** TASK 12, TASK 17.
- **Description / evidence:** Run `53120550397` Analyze failed with 6 findings: `Question` was marked `const` while receiving runtime bank ids (`const_with_non_constant_argument`) and nested const keywords became unnecessary in `json_management_test.dart`; one nested `const <QuestionOption>[]` was unnecessary in `new_tasks_regression_test.dart`.
- **Root cause:** Over-application of `prefer_const_constructors` to objects whose `bankId` is created at runtime.
- **Files:** `test/integration/json_management_test.dart`, `test/unit/new_tasks_regression_test.dart`.
- **Fix:** Reverted `Question` to non-const where bank ids are runtime values and removed redundant nested const keywords.
- **Verification:** Green Verify Tests run `53120701037` on commit `88752d5` passed format, localization sync, Analyze and all **647 tests**. **Status: RESOLVED.**

---

## Environmental and design limitations (OPEN / documented)

- **E-050 — Live Gemini prompt-quality and material import execution:** Not run because no real Gemini API key/environment is available in this workspace. Deterministic prompt/schema/parser tests and mocked generation tests are evidence only; live model behavior is not claimed.
- **E-051 — Physical Android device/file-picker verification:** File save/restore/share flows are implemented with `file_selector` and verified by unit/integration tests and Analyze, but not exercised on a physical device in this environment.
- **E-052 — Scanned/image-only PDF OCR:** Existing extraction is reused; pages with no extractable text fail explicitly with a reason rather than inventing content. No offline OCR dependency was added (project constraint).
- **E-053 — Source quote persistence after AI material import:** Page number is persisted as question topic, and source quote/uncertainty are shown in the import review before saving. The existing database schema has no column for a source quote or uncertainty flag and no migration was requested/approved, so the quote itself is not persisted after save.

---

## E-054 — Open-answer second verification accepted the original without established equivalence

- **Related task:** TASK 1 — Accurate open-answer second verification.
- **Severity:** High (answer-quality/correctness gate).
- **Description / evidence:** `QuestionVerifier.evaluateOpenAnswerSecondCheck` returned accepted (`null`) whenever `originalCorrect == true`, without requiring `equivalent == true` or `independentCorrect == true`. The second-check prompt also did not state the all-conditions pass rule, so a correct original answer could pass even when equivalence was not established and the two answers could differ in meaning.
- **Root cause:** Evaluator logic treated `originalCorrect` as a standalone shortcut and the prompt/response semantics did not match an explicit correctness-and-equivalence rule.
- **Files:** `lib/domain/services/question_verifier.dart`, `test/unit/open_answer_second_check_test.dart`, `test/integration/verification_pipeline_test.dart`.
- **Fix:** Acceptance now requires `sourceSupports && originalCorrect && independentCorrect && equivalent`; any missing condition rejects (`unsupported` when source support is false, otherwise `mismatch`). The prompt explicitly requires all four conditions, states that `equivalent=false` must fail even when the original is correct, and says neither answer may be replaced. The service still stores the original marked answer unchanged; MCQ and True/False paths are unchanged.
- **Regression tests:** Full 2^4 truth-table unit matrix; focused cases for original-correct-but-not-equivalent and other partial combinations; integration test proving the original answer is stored when all conditions hold; integration test proving rejection/regeneration when original is correct but equivalence is false; accurate DB-conflict accounting test. Existing MCQ/True/False verification tests remain passing.
- **Verification:** Full `Verify Tests` run `53200395585` on commit `39769be8788e6a83b47a6138c31aadb2f123d4fe` passed (702 tests); earlier focused run `53148206718` on `98d352d` also passed. **Status: RESOLVED.**

---

## E-055 — Same-name, same-size PDF replacement assumed content equality

- **Related task:** TASK 2 — Same-name, same-size PDF replacement.
- **Severity:** High (stale source text could be reused for a different PDF).
- **Description / evidence:** `AiGenerationScreen._readyPdfText` and `_saveGenerationSource` compared only filename and byte length (`saved.length == bytes.length` / `saved.length != bytes.length`) and also required the same filename before treating a stored PDF as unchanged. `SubjectSourceActions._replacePdfContent` cleared/rewrote identical content unnecessarily. A different PDF with the same filename/byte length could reuse old ready text, identical content under another filename missed the cache, and an in-flight old extraction could finalize over a source row that had since been replaced.
- **Root cause:** Content identity was inferred from metadata (filename + length) rather than actual bytes/fingerprint, and extraction finalization wrote the original source snapshot without re-validating the current source identity.
- **Files:** `lib/features/ai_generation/ai_generation_screen.dart`, `lib/features/subjects/subject_source_actions.dart`, `lib/data/services/source_text_extraction_service.dart`, `test/integration/source_text_extraction_test.dart`, `test/integration/material_import_stage_c_test.dart`.
- **Fix:** `SourceTextExtractionService.hasIdenticalContent` uses the shared SHA-256 PDF fingerprint. Ready-text lookup and generation-source deduplication now compare actual stored-file content with selected bytes only (no filename cutoff): identical content reuses the existing source/cache, while different content is saved as a new source copy and never reuses stale ready text. Explicit replacement with identical bytes keeps the existing source record/text/cache and triggers cache-safe extraction; different bytes clear old text and store the new PDF. Extraction `_finalize` now validates file bytes with chunked comparison and performs a conditional `UPDATE sources SET text=?, updated_at=? WHERE id=? AND file_path=?` in one transaction (original path), touches the material only when a row changed, and on zero rows treats the operation as stale (no complete cache entry, no Ready state, error/cancel result) instead of overwriting the replacement.
- **Regression tests:** Same-length different-content fingerprints differ; identical content preserves ready text/cache; identical content under a different filename reuses valid cache without AI calls; same-name/same-size replacement invalidates ready text; stale in-flight extraction cannot overwrite a replaced source row; material import extraction for a same-length different PDF rejects stale ready text.
- **Verification:** Full `Verify Tests` run `53249473434` on commit `5d3a06e57e7cb689841096bedc8bb188000a116b` passed (719 tests), including CI desktop benchmark tests. **Status: RESOLVED.**

---

## E-056 — Saved questions and operation accounting could diverge on interruption

- **Related task:** TASK 3 — Atomic question persistence and operation accounting.
- **Severity:** High (saved question without matching operation count/state after crash).
- **Description / evidence:** `_saveSingleGeneratedQuestion` committed the question in one transaction and callers updated `generatedCount` in memory and called `AiGenerationOperationRepository.update` afterwards. `_saveBatch` likewise committed all question rows and callers updated operation counters separately. An interruption between those writes could leave a saved question with stale operation generated count; resume could then desynchronize slots/progress/dedupe. Flashcards also had separate card and operation writes.
- **Root cause:** Question persistence and authoritative operation row persistence used separate transactions/awaits.
- **Files:** `lib/data/repositories/ai_generation_operation_repository.dart`, `lib/data/repositories/question_repository.dart`, `lib/data/services/ai_generation_service.dart`, `test/integration/generation_persistence_accounting_test.dart`.
- **Fix:** Added transaction-aware `AiGenerationOperationRepository.updateInTransaction` and sidecar-only `persistPageProgress`; added `QuestionRepository.insertForGeneration`. `_saveSingleGeneratedQuestion` now updates the operation row with the next operation state inside the **same SQLite transaction** as the question insert (and `_saveBatch` / `_saveFlashcardBatch` do likewise for batch/card rows). Sidecar progress is supplementary and is persisted separately after the authoritative commit. Callers still update in-memory progress/onUpdate and resume behavior/slot reservation is preserved.
- **Regression tests:** SQLite trigger failure-boundary tests force operation accounting update failure during both Fast and Batch saves: question insertion and operation update roll back together, zero questions remain and operation count stays zero; after removing the failure and resuming, the question saves once and completes without duplicates. Existing interruption/resume/persistence tests pass.
- **Verification:** Full `Verify Tests` run `53249473434` on commit `5d3a06e57e7cb689841096bedc8bb188000a116b` passed (719 tests), including CI desktop benchmark tests. **Status: RESOLVED.**

---

## E-057 — PDF fingerprint used 32-bit FNV-1a

- **Related task:** TASK 4 — Reliable PDF fingerprint.
- **Severity:** High (collision/stale-cache risk).
- **Description / evidence:** `SourceTextExtractionService.fingerprintFor` used 32-bit FNV-1a (`0x811c9dc5`/`0x01000193`) with only 8 hex characters. `SourcePageExtractor`, `KnowledgeMapService` and cache path hash helpers had separate FNV-1a implementations. Same-length/different PDFs could collide and old cached/ready fingerprints could be treated as current after upgrade.
- **Root cause:** A weak 32-bit non-cryptographic hash was used as the source identity across extraction/caches.
- **Files:** `lib/domain/services/content_fingerprint.dart` (shared SHA-256 via `crypto`), `pubspec.yaml`, `pubspec.lock`, `lib/domain/services/file_content_comparator.dart`, `lib/domain/services/question_deduplicator.dart`, `lib/data/services/material_import_service.dart`, `lib/data/services/source_text_extraction_service.dart`, `lib/domain/services/page_processing.dart`, `lib/data/services/source_text_store.dart`, `lib/data/services/knowledge_map_service.dart`, `lib/data/services/knowledge_map_store.dart`, `test/unit/content_fingerprint_test.dart`, `test/integration/source_text_extraction_test.dart`, `test/unit/question_deduplicator_test.dart`, `test/integration/material_import_stage_c_test.dart`.
- **Fix:** Declared the already-resolved `crypto` package as a direct dependency and replaced the handwritten SHA-256 with `package:crypto` (standard test vectors pass byte-for-byte). Saved-file hashing uses the package chunked API and runs large files in a chunked worker isolate without a full-file allocation. All PDF/source fingerprints use the same `pdf:<byteLength>:<64-hex-sha256>` (and `text:<utf8Length>:<sha256>`) mechanism across source-text extraction, page extraction caching, knowledge-map caching, persisted-page caching and replacement detection; cache path hashes use SHA-256. Remaining FNV-1a production uses were migrated to the shared SHA-256 implementation: question dedupe fingerprints (`QuestionDeduplicator.fingerprint`) and material-import external-ID content hashes. No FNV-1a implementation remains in `lib/` or `test/` (the legacy compatibility test uses a fixed precomputed old fingerprint fixture). Legacy fingerprints no longer match, so old stored `sources.text` and old cache entries fail closed as cache misses and are safely re-extracted. No schema/migration change and no dependency added.
- **Regression tests:** SHA-256 standard vectors; deterministic PDF/text fingerprints; same-length different content differs; question dedupe fingerprint exact SHA-256 pair and content separation; material-import external IDs deterministic identical content and different for changed content with 64-hex SHA suffix; legacy FNV stored text is rejected/re-extracted; old ready text is rejected for a different same-size PDF. Existing extraction/cache/knowledge-map/page-store tests pass.
- **Verification:** Full `Verify Tests` run `53249473434` on commit `5d3a06e57e7cb689841096bedc8bb188000a116b` passed (719 tests), including CI desktop benchmark tests. **Status: RESOLVED.**

---

## E-058 — Valid JSON with incomplete page coverage failed instead of splitting

- **Related task:** TASK 5 — Incomplete PDF extraction range recovery.
- **Severity:** High (extraction failed unnecessarily or could lose recovery opportunity).
- **Description / evidence:** `SourceTextExtractionService` retried smaller ranges only for provider `incomplete` (`MAX_TOKENS`/`CONTINUATION`) errors. A syntactically valid JSON response with missing, empty or duplicate pages made `SourceTextParser.parse` report `isValid == false`, and the service immediately threw `sourceTextFailed` without splitting. In addition, the parser branch `if (row is! Map)` added an issue but did not set `retryableCoverage = true`, and parsed pages overlapping already-collected cached pages could overwrite cached page identity.
- **Root cause:** Coverage validation and retryable range splitting were not connected; parser results did not distinguish page-coverage issues from fatal structural/totalPages changes; malformed non-object rows were incorrectly classified as non-retryable.
- **Files:** `lib/domain/services/source_text_prompt.dart`, `lib/data/services/source_text_extraction_service.dart`, `test/integration/source_text_extraction_test.dart`, `test/unit/source_text_document_test.dart`.
- **Fix:** `SourceTextRangeResult` exposes `retryableCoverage` for malformed non-object rows, missing, duplicate, out-of-range, non-integer/invalid, unusable-page or empty-page coverage issues. The extractor halves the affected range when coverage is incomplete (including `MAX_TOKENS` as before), keeps exact collected page identity/order, saves only valid ranges, rejects overlap with already-collected cached pages by splitting instead of overwriting, and stops with `sourceTextIncomplete` when a single-page range still has incomplete coverage. `totalPages changed`, invalid totals, non-array pages and malformed JSON remain fatal without pointless splitting; halving is finite (width decreases to 1), and existing cancellation/progress/resume cache behavior is preserved.
- **Regression tests:** Isolated malformed non-object page entry where all expected pages are present proves `retryableCoverage == true`; integration recovery of malformed page entries through smaller ranges; overlap-preservation test for cached page 3; missing/duplicate valid JSON recovery; truncated-range splitting; incomplete single-page failure with exact `sourceTextIncomplete`; parser coverage flags; existing resume/concurrent/invalid-JSON tests pass.
- **Verification:** Full `Verify Tests` run `53249473434` on commit `5d3a06e57e7cb689841096bedc8bb188000a116b` passed (719 tests), including CI desktop benchmark tests. **Status: RESOLVED.**

---

## E-059 — Database dedupe conflicts were swallowed and counted as saved progress

- **Related task:** TASK 6 — Dedupe conflicts and generation counters.
- **Severity:** High (false generated counts, consumed slots, missed top-up).
- **Description / evidence:** `_saveSingleGeneratedQuestion` and `_saveBatch` caught `DatabaseException` for dedupe-index conflicts and returned success/void. Callers then incremented `streamGenerated`/`pageGenerated`/`generated`, consumed ledger slots, marked target reached and updated operation counts even though the database had inserted no row. `_saveBatch` callers added all saved candidates and page processing counted ignored duplicates toward requested progress. A DB conflict could therefore produce false progress, premature completion and missed top-up attempts.
- **Root cause:** The persistence API had no explicit result for “ignored duplicate” versus “actual insertion”, and callers unconditionally accounted every attempted save.
- **Files:** `lib/data/repositories/question_repository.dart`, `lib/data/services/ai_generation_service.dart`, `lib/domain/services/page_processing.dart`, `test/integration/generation_persistence_accounting_test.dart`, `test/unit/page_processing_test.dart`, `test/integration/verification_pipeline_test.dart`.
- **Fix:** Added explicit `QuestionInsertResult` and `QuestionRepository.insertForGeneration` (actual insert vs ignored dedupe conflict). `_saveSingleGeneratedQuestion` returns that result and updates operation row only on real insert. Fast mode treats a DB duplicate as rejected: releases its reservation/slot, does not increment generated count, records the duplicate for dedupe and allows the scheduler to top up the remaining requested count. Accurate mode marks the item duplicate/rejected without incrementing generated; legacy batch counts only actual inserted rows and duplicates separately; flashcard/batch operation accounting updates only actual saved rows. `PageByPageProcessor` accepts an optional persisted-count callback so ignored duplicates do not count toward requested progress and later pages can still top up. Maximum requested count remains enforced.
- **Regression tests:** Repository explicit insert/duplicate policy with concurrent duplicate attempts; Fast DB dedupe conflict releases slot, tops up with unique question, and reports generated=1/rejected=1 with only two rows stored; Batch DB dedupe conflict tops up and reports accurate generated/rejected counts; Accurate DB dedupe conflict does not count saved progress and stores only the seeded duplicate; page-processor persisted-count test. Existing concurrency/ledger/streaming/accurate/resume tests pass.
- **Verification:** Full `Verify Tests` run `53249473434` on commit `5d3a06e57e7cb689841096bedc8bb188000a116b` passed (719 tests), including CI desktop benchmark tests. **Status: RESOLVED.**


---

## E-060 — PDF extraction finalization could write a stale source snapshot after replacement

- **Related task:** Targeted follow-up — PDF finalization race.
- **Severity:** High (stale extraction could overwrite a replaced source row/path).
- **Description / evidence:** PDF add/replace entry points write new content to new timestamped paths (verified in `AiGenerationScreen._saveGenerationSource`, `SubjectSourceActions.addPdfSourceToSubject`, `SubjectSourceActions._replacePdfContent`, and generation operation source copying). However `_finalize` previously read a current source row, checked fields/file content, then wrote a whole `SubjectSource` snapshot via `updateSource`; a race between the read/check and write could still update a row replaced in between, and the source row write was not conditional on the original path. Complete cache/Ready state was also written before finalization in the complete-range loop.
- **Root cause:** Finalization did not use a conditional transactional update keyed by the original `file_path`, and complete cache/Ready state could be persisted before stale-write detection.
- **Files:** `lib/data/repositories/bank_repository.dart`, `lib/data/services/source_text_extraction_service.dart`, `test/integration/source_text_extraction_test.dart`.
- **Fix:** Added `BankRepository.updateSourceTextIfPath(id, expectedFilePath, text)` which runs one SQLite transaction with `WHERE id = ? AND file_path = ?`, writes only `text` and `updated_at`, and touches the material only when one row changed. `_finalize` now validates the original file with chunked comparison, invokes a nullable `@visibleForTesting beforeFinalizeWrite` hook between the initial source-row read and final write (no production behavior change), performs the conditional update, and on zero affected rows throws a stale/cancel result without complete cache save, Ready emission, or ready return. Complete cache saving/Ready emission now occurs only after the conditional update succeeds. A deterministic hook test replaces the source inside the hook and proves different path, unchanged replacement row/path/text/timestamps/material, zero-row update behavior, no complete cache entry and no Ready state.
- **Regression tests:** Hook race test above plus direct conditional-update test (wrong path returns 0 and leaves source/material unchanged; matching path returns 1 and writes only text/updated_at); existing stale in-flight and normal extraction tests pass.
- **Verification:** Full `Verify Tests` run `53249473434` on commit `5d3a06e57e7cb689841096bedc8bb188000a116b` passed (719 tests). **Status: RESOLVED.**

---

## E-061 — PDF content equality used full-file reads and both sides SHA-256

- **Related task:** Targeted follow-up — SHA-256 and file comparison performance.
- **Severity:** Medium (UI jank/memory on large PDFs; hashing retained handwritten implementation).
- **Description / evidence:** Baseline `hasIdenticalContent` hashed both saved and in-memory PDF byte arrays using the handwritten SHA-256; callers read the full saved PDF into memory before comparing. `_finalize` also read the whole saved file and hashed it. On large files (up to 100 MiB) this caused extra full-file allocations and CPU work on the UI isolate despite equality being a plain byte comparison.
- **Root cause:** Plain equality was implemented as two full SHA-256 fingerprints after a full saved-file read, and SHA-256 was handwritten instead of using the available `crypto` package's chunked API.
- **Files:** `pubspec.yaml`, `pubspec.lock`, `lib/domain/services/content_fingerprint.dart`, `lib/domain/services/file_content_comparator.dart` (new), `lib/data/services/source_text_extraction_service.dart`, `lib/data/services/material_import_service.dart`, `lib/features/ai_generation/ai_generation_screen.dart`, `lib/features/subjects/subject_source_actions.dart`, `test/unit/content_fingerprint_test.dart`, `test/unit/pdf_content_comparison_test.dart` (new), `test/integration/source_text_extraction_test.dart`, `test/benchmark/pdf_identity_benchmark_test.dart` (new).
- **Fix:** Declared `crypto: ^3.0.8` as a direct dependency (no other dependency added); `ContentFingerprint.sha256Hex`/fingerprint formats now use `package:crypto` byte-for-byte identically; `sha256FileHex`/`forPdfFile` use the package chunked conversion over file chunks (files >=1 MiB hashed in a worker isolate; file stat before/after rejects changed files; no full-file allocation). Plain equality now uses `FileContentComparator.equalsFileBytes` via `SourceTextExtractionService.hasIdenticalContent(savedFilePath, inMemoryBytes)`: file length checked first, then 64 KiB chunks compared against matching byte ranges with early stop at first difference; no hashing, no full saved-file load, no temp file. All callers updated to path+bytes; material-import ready check hashes saved files via chunked API when source text exists; visible UI/generation pipeline behavior preserved.
- **Regression tests:** Different length returns false without any chunk read; same-length different bytes false; identical true over all chunks; early stop at first differing chunk (only first chunk read); file hash matches in-memory SHA-256/fingerprint formats for small and isolate-sized files; changed file hash changes; missing file/directory throws; existing cache reuse/invalidation and SHA-256 vector tests pass. CI desktop benchmark tests measure small/medium/large/max sizes before/after on Ubuntu Actions.
- **Verification:** Full `Verify Tests` run `53249473434` on commit `5d3a06e57e7cb689841096bedc8bb188000a116b` passed (719 tests), including benchmark tests. **Status: RESOLVED.**
