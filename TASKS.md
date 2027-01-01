# TASKS.md — Khiarati Task Collection & Management

## Comprehensive Problem Investigation, Resolution and Verification (2026-12-31)

This section is the active ordered work tracker for the 17-task comprehensive
project. Each task lists objective, investigation, expected behavior,
implementation requirements, testing requirements and current status. Work is
done directly on `main`; no branches, tags, releases, APK builds or deployments.
The permanent defect log is `ERRORS.md` (new defects start at E-047). Required
reports live at the repository root: `PROMPT_TEST_REPORT.md`,
`GENERATION_PROBLEMS_REPORT.md`, `UI_UX_DEFECTS_REPORT.md`,
`IMPORT_EXPORT_BACKUP_REPORT.md` and `FINAL_REPORT.md`.

Execution rules: investigate before editing; fix the actual cause; never weaken
validation; preserve history/data; localize every user string in both ARBs;
run/record deterministic tests and CI `Verify Tests`; never claim live Gemini
quality verification without real API execution. Excluded subjects (not
investigated): generation speed/50 qpm target, thinking-token analysis, camera.

### TASK 01 — Complete JSON Prompt System Investigation and Testing
- **Objective:** Inventory and test every embedded JSON prompt template.
- **Investigation:** Enumerate `PromptTemplateLibrary` content types, internal and external builders, extraction prompt, verifier prompt, knowledge-map prompt, lecture prompt and example builder; inspect parser/validator contracts and existing fixtures/tests.
- **Expected behavior:** Each prompt identifies its question type, emits the documented JSON contract, preserves language/source, enforces required fields/types/counts, MCQ 4 options + one exact answer, distractors, true/false, fill-blank, open answer, terminology literal English extraction, definitions, understanding-analysis, flashcards, duplicates, page traceability and malformed-output reporting.
- **Implementation:** Fix prompt/parser/validator defects at the actual layer; add dedicated material-extraction prompt for TASK 13.
- **Testing:** Deterministic fixture tests (Arabic, English, mixed, malformed, missing fields, bad answers, incomplete/truncated responses) for every prompt/type plus parser→importer round trips; clearly mark live Gemini tests as blocked when no API key/environment is available. Record results in `PROMPT_TEST_REPORT.md`.
- **Status:** COMPLETED — green Verify Tests run `53120701037` (commit `88752d5`)

### TASK 02 — Prompt Library Interface
- **Objective:** Replace the large visible prompt text with a compact prompt-type library.
- **Investigation:** Inspect `features/prompts/prompt_screen.dart` and its widget tests.
- **Expected behavior:** Prompt type names are listed; each type has its own adjacent copy button that copies the complete prompt for that type/settings; complete prompt text is not rendered as a large visible block; existing RTL/theme/typography preserved.
- **Implementation:** Build a list of all prompt types with per-type copy actions, keep settings controls compact, remove large `_CodeBlock` prompt display; use localized strings.
- **Testing:** Widget tests for all 8 types: every copy button copies the exact complete prompt for that type; no large prompt body is displayed; Arabic RTL intact.
- **Status:** COMPLETED — green Verify Tests run `53120701037` (commit `88752d5`)

### TASK 03 — Home Button on Pages Without Bottom Navigation
- **Objective:** Every non-shell screen without a bottom navigation bar gets a consistent top-left Home button.
- **Investigation:** Audit every `AppPage`/`Scaffold` screen and shell pages; identify direct-Scaffold screens and navigation behavior.
- **Expected behavior:** Home button appears at upper-left/top on pushed screens, uses one icon/interaction, works in RTL without breaking layout, does not appear on bottom-nav tab screens, and returns to Home without data loss or broken history.
- **Implementation:** Add shared `AppHomeButton`/`AppPage` support and explicit handling for remaining direct Scaffold screens; disable on shell tabs and onboarding where inappropriate; localize tooltip.
- **Testing:** Widget tests confirm presence/absence and navigation to Home; existing navigation tests remain green.
- **Status:** COMPLETED — green Verify Tests run `53120701037` (commit `88752d5`)

### TASK 04 — Manual Generation Stop, Continue and Cancel
- **Objective:** Make manual generation interruption explicit and non-destructive.
- **Investigation:** Inspect `GenerationProgressScreen`, `AiGenerationService.requestStop/pause/resume`, operation statuses, cleanup and existing tests.
- **Expected behavior:** Stop halts gracefully and preserves all saved questions; paused UI shows clear Continue and Cancel choices; Continue resumes optionally; Cancel permanently stops remaining work without deleting saved questions; no auto-decision countdown; works during in-flight requests, between batches and after partial generation.
- **Implementation:** Add cancel operation state/handling in service/repository/UI without deleting bank/questions/history; tests for each phase and DB integrity.
- **Testing:** Service/unit/integration/widget tests for stop timing, continue, cancel, persistence and no data loss; existing generation tests updated.
- **Status:** COMPLETED — green Verify Tests run `53120701037` (commit `88752d5`)

### TASK 05 — Open Existing Banks Directly
- **Objective:** Opening a bank from Materials/subject screens always opens the actual bank, not generation progress/completion.
- **Investigation:** Audit `KindBanksScreen._openBank`, `WorkspaceScreen._openBank`, `MaterialBanksScreen`, `bankDestinationFor`, `UnfinishedWorkScreen` and tests; reproduce incomplete-bank routing.
- **Expected behavior:** Existing questions/count visible immediately; Start Studying available for all question types; optional continuation of incomplete generation only; no unnecessary completion screen when reopening a bank.
- **Implementation:** Route directly to `bankDestinationFor`; expose optional resume entry inside the bank for incomplete operations while retaining direct study.
- **Testing:** Widget/integration tests for complete, partial and cancelled banks across MCQ/True-False/answer-based/flashcard types.
- **Status:** COMPLETED — green Verify Tests run `53120701037` (commit `88752d5`)

### TASK 06 — Incorrect Options Inside Question Banks
- **Objective:** Remove unrelated generation/flashcard/support options from bank study screens.
- **Investigation:** Inspect `BankStudyScreen` sections (`Review & learning support`, subject tools, manage actions) and `AnswerBankScreen`; classify study vs generation controls.
- **Expected behavior:** Bank surface focuses on studying existing content; flashcard creation/generation and unrelated AI generation controls are not shown inside unrelated banks; appropriate study tools remain reachable without misleading headings.
- **Implementation:** Remove flashcard/generation entries from bank screen, adjust section labels/localization and place creation/generation actions in correct generation/flashcard interfaces.
- **Testing:** Widget tests verify bank screens show study actions, no generation/flashcard-creation tiles, and all bank types still open/practice.
- **Status:** COMPLETED — green Verify Tests run `53120701037` (commit `88752d5`)

### TASK 07 — Explanations for All Question Types
- **Objective:** Every supported type has non-AI source/stored explanation and AI explanation.
- **Investigation:** Audit `Question`, `ExplanationCard`, `AiExplainButton`, `AiEducationalPrompts`, quiz/results/browse/answer practice/true-false/terms/flashcard/definition/terminology/analysis screens and stored fields.
- **Expected behavior:** MCQ, True/False, Fill-in-Blank, Open Answer, English Terminology, Definitions, Understanding/Analysis and Flashcards show explanation when available without AI and offer AI explanation grounded in the correct question/answer; works Arabic/English; never silently overwrites stored data.
- **Implementation:** Generalize AI explanation prompt/widget for all question/flashcard types including answer/options/term/explanation context; add non-AI explanation fallbacks where source data exists; add buttons/cards across screens.
- **Testing:** Unit prompt tests + widget/integration tests for every type verifying displayed explanation and AI action wiring.
- **Status:** COMPLETED — green Verify Tests run `53120701037` (commit `88752d5`)

### TASK 08 — Flashcard Generation Button Placement
- **Objective:** Put flashcard creation/generation only in appropriate flashcard interfaces.
- **Investigation:** Audit all routes/buttons referencing flashcards and generation (`FlashcardsScreen`, `FlashcardManagerScreen`, `WorkspaceScreen`, `KindBanksScreen`, `BankStudyScreen`, generation wizard).
- **Expected behavior:** Existing flashcards are studied/managed from flashcard screens; new flashcard generation is launched from flashcard/workspace generation interfaces; no random/duplicate buttons in unrelated banks.
- **Implementation:** Move/remove controls accordingly, ensure navigation and localization.
- **Testing:** Widget tests for flashcard screens/actions and absence from unrelated banks.
- **Status:** COMPLETED — green Verify Tests run `53120701037` (commit `88752d5`)

### TASK 09 — Import Button Position and Navigation
- **Objective:** Put a clear Import Questions action at the top of the material details screen.
- **Investigation:** Inspect `WorkspaceScreen`, `SubjectViewScreen`, source/material details screens and their scroll layouts/tests.
- **Expected behavior:** Import action visible before long details without scrolling, clear label, recognizable, opens dedicated import screen, preserves screen structure.
- **Implementation:** Add localized top-positioned button/action and navigation; avoid duplicate/confusing labels.
- **Testing:** Widget test verifies button appears in initial viewport/top order and navigates to dedicated screen.
- **Status:** COMPLETED — green Verify Tests run `53120701037` (commit `88752d5`)

### TASK 10 — Direct Navigation After Import and AI Generation
- **Objective:** Successful manual import and AI generation lead directly to relevant bank/study screen without intermediate completion screens.
- **Investigation:** Inspect `ImportScreen` post-commit report, `GenerationProgressScreen` completion actions, subject setup/generation flow and navigation tests.
- **Expected behavior:** Import opens relevant bank/study screen directly; AI generation completion opens relevant study screen directly; partial/cancelled data preserved and resumable if applicable.
- **Implementation:** Navigate/replace with bank destination after commit/completion, preserving snackbar/report info if needed; keep partially generated data.
- **Testing:** Widget/integration tests for import destination (MCQ, group, answer-based) and AI generation completion/partial/cancel navigation.
- **Status:** COMPLETED — green Verify Tests run `53120701037` (commit `88752d5`)

### TASK 11 — Material Export as an Actual File
- **Objective:** Export material content/metadata as a real openable file with Unicode/Arabic.
- **Investigation:** Inspect `WorkspaceScreen._export` (currently clipboard-only), repositories/entities, available formats/dependencies and existing backup/bank export patterns.
- **Expected behavior:** Creates valid JSON (or supported format) file preserving material title, sources, banks/questions/options/answers/explanations/metadata and Arabic/Unicode; saves via platform picker with error handling; can be opened/re-read; no false success on clipboard-only.
- **Implementation:** Extract pure material export builder, add file-save action with failure feedback; keep optional clipboard copy separately if desired; check storage/permission failure path.
- **Testing:** Unit test export JSON round-trip/Unicode; widget test action; file write/read temp test; document plugin/device limitation.
- **Status:** COMPLETED — green Verify Tests run `53120701037` (commit `88752d5`)

### TASK 12 — Export AI-Generated Questions as JSON
- **Objective:** Export generated questions, by type, as reusable JSON importable back into Khiarati.
- **Investigation:** Inspect `BankTransferService` (`KHIARATI_BANK_V1`), `ReviewSampleExporter`, KQ2 import limitations for non-MCQ, generation progress UI and providers.
- **Expected behavior:** Clearly named export action in AI generation interface; user can choose generated bank/type; file preserves questions/answers/options/explanations/metadata; KQ2 for MCQ/legacy compatibility and existing portable bank format for other types; round-trips without loss; re-import works.
- **Implementation:** Add reusable export builder/file action and UI on generation progress/bank interface; ensure available question type selection and localized labels; reuse existing import pipeline.
- **Testing:** Unit round-trip tests for KQ2 and all-type portable export, including Arabic/Unicode and metadata; widget test export actions.
- **Status:** COMPLETED — green Verify Tests run `53120701037` (commit `88752d5`)

### TASK 13 — AI-Assisted Material and PDF Import
- **Objective:** Implement dedicated AI-assisted import workflow from existing material/PDF.
- **Investigation:** Inspect `AiService` (native PDF), `AiGenerationService`, knowledge-map page processing, `ImportService`, `ImportPreview`, source storage and UI generation flow; investigate OCR for scanned PDFs given available dependencies/native Gemini.
- **Expected behavior:** Select material/PDF → Import Using AI → process pages → AI extracts/generates question data per dedicated prompt → validate strict schema/answers/source traceability → flag uncertain answers for review → save into compatible bank; handle failed pages/incomplete runs; support page-by-page processing.
- **Implementation:** Add dedicated extraction prompt + parser with uncertainty flags/source page; add service using existing AI architecture and ImportService save; add dedicated screen/action accessible from material import flow; fail pages explicitly; no invented answers.
- **Testing:** Unit prompt/schema/parser tests (valid, uncertain, invented/mismatched answer, malformed, Arabic/English/mixed, page failure); integration with mocked AI response and DB save; widget test workflow states; document OCR/scanned-PDF behavior and live API limitation.
- **Status:** COMPLETED WITH DOCUMENTED LIMITATIONS — green Verify Tests run `53120701037` (commit `88752d5`)

### TASK 14 — File-Based Backup and Restore
- **Objective:** Complete file-based full backup/restore using existing architecture.
- **Investigation:** Inspect `BackupService`, `JsonManagementScreen` backup/restore dialogs, file picker support, schema/version validation and tests.
- **Expected behavior:** Export complete backup file; restore by selecting existing backup file (not only pasting); preserve all supported data; validate integrity/version; reject incompatible/corrupt atomically; clear labeled actions; no destructive tests on real data.
- **Implementation:** Add file picker in restore flow (and keep paste option if useful), improve error messaging; ensure atomic/additive behavior remains.
- **Testing:** Existing backup integration tests plus widget test for restore file/paste flow; temp-file backup read/write round trip; document device picker limitation.
- **Status:** COMPLETED — green Verify Tests run `53120701037` (commit `88752d5`)

### TASK 15 — Clear Import Questions from Material Interface
- **Objective:** Provide clear named action "Import Questions from Material" opening dedicated material import screen.
- **Investigation:** Audit current import entry points (`JsonManagementScreen`, `ImportScreen`, material/workspace screens, prompts) for discoverability.
- **Expected behavior:** Clearly labeled action immediately explains function; opens dedicated screen to choose material and perform import; intuitive AI and manual JSON paths.
- **Implementation:** Add new localized entry/action and dedicated screen combining material selection, source/AI import (TASK 13) and existing JSON import option; preserve existing dedicated JSON tools.
- **Testing:** Widget tests verify label/location/navigation and both paths.
- **Status:** COMPLETED — green Verify Tests run `53120701037` (commit `88752d5`)

### TASK 16 — Keyboard Opening Behavior
- **Objective:** Stop keyboard opening automatically when entering screens.
- **Investigation:** Audit all `autofocus`, `FocusNode`, focus requests and controllers across features/dialogs/forms/search.
- **Expected behavior:** Keyboard opens only after user taps input; all text entry still works; dialogs/search/forms/navigation no unexpected autofocus.
- **Implementation:** Remove automatic focus/autofocus from screen/dialog fields or gate behind explicit user action; verify focus traversal.
- **Testing:** Widget tests assert no field owns focus/keyboard request after screen entry; existing input tests still pass.
- **Status:** COMPLETED — green Verify Tests run `53120701037` (commit `88752d5`)

### TASK 17 — Complete Integration and Regression Testing
- **Objective:** Verify all tasks with unit/widget/integration tests and CI.
- **Investigation:** Build regression matrix from all tasks; identify blocked/live-Gemini/physical-device cases.
- **Expected behavior:** All applicable tests pass in GitHub Actions `Verify Tests`; reports updated with evidence; unresolved items honestly documented.
- **Implementation:** Add missing regression tests, run `dart format` (hand-written trees), `node tool/gen_l10n.mjs`, commit/push, monitor CI, fix failures.
- **Testing:** Full CI test suite; record run IDs and pass/fail/blocked classification.
- **Status:** COMPLETED — green Verify Tests run `53120701037` (commit `88752d5`)

### Required Documentation Status
- `TASKS.md` — created (this section).
- `ERRORS.md` — maintained; new E-047+ entries as defects are confirmed.
- `PROMPT_TEST_REPORT.md` — pending completion of TASK 01/13.
- `GENERATION_PROBLEMS_REPORT.md` — pending.
- `UI_UX_DEFECTS_REPORT.md` — pending.
- `IMPORT_EXPORT_BACKUP_REPORT.md` — pending.
- `FINAL_REPORT.md` — pending.

## Generation Pipeline Phases 3–6 and Study Fixes (2026-12-31)

Ordered work for this cycle: Step 0 (UI/UX closure) → Part A study fixes →
Part B Phase 3 knowledge map → Part C Phase 4 allocation/streaming → Part D
Phase 5 verification/drafts → Part E Phase 6 measurement/cleanup → Part F final
signed test APK. All code changes are on `main`; no branches, tags, releases
or force-push. Details, commit hashes, Verify Tests run IDs and APK run IDs are
in `docs/agent-report.md`, `docs/ai-generation.md` and `ERRORS.md`.

Status: Step 0, Parts A–E completed and verified (latest Part E Verify Tests run
`52983778076` on `030107a`); Part F final signed test APK built successfully
in Build & Release run `52985595266` on `9bb8690` (artifact
`khiarati-v1.0.3`, signed with the same release key, package
`com.aljerk.khiarati`, version `1.0.3+3004`). Existing UI
reorganization and Mistakes Notebook were preserved (Mistakes Notebook already
matched the requested subject→bank + ratio-bar design and was not redesigned).


## UI/UX Reorganization Task System — TASK_00–TASK_12 (2026-12-30)

This is a new active task system for the application-wide UI, navigation and UX
reorganization prompt. It runs alongside (not over) the historical 18-task
collection below; existing task numbers are preserved unchanged. Detailed
specifications live in `tasks/TASK_00_AUDIT_AND_SCREEN_MAP.md` through
`tasks/TASK_12_REGRESSION_INTEGRATION_FINAL_VERIFICATION.md`, with status in
`docs/TASK_STATUS.md`, decisions in `docs/DECISIONS.md` and
`docs/UX_DECISIONS.md`, audit in `docs/SCREEN_MAP.md` and
`docs/NAVIGATION_AUDIT.md`, and errors in `ERRORS.md` /
`docs/FINAL_ERROR_REPORT.md`.

Execution rules for this task system:
- Audit first; complete docs/task system before UI edits.
- No branch creation, force-push, merge, tag, release or deployment without
  explicit owner authorization. Step 0 authorized committing/pushing these
  local changes directly to `main`; all other pushes require explicit
  phase-by-phase authorization.
- Preserve visual identity, Material 2 (`useMaterial3: false`), localization,
  database schema/history and all existing features.
- Finish and verify each task in order; never hide failures or claim Flutter
  verification that could not run (E-023).

Step 0 closure verification: Verify Tests run `52955159901` passed format,
generated-l10n sync, `flutter analyze` and all 591 tests on commit
`147974713f168568a3b7d3dc1be70ecf6c30bd07`. Details in
`docs/agent-report.md`; E-026–E-032 are closed; E-033–E-036 arose and were
resolved during Step 0 CI runs.

| Task | Title | Current status |
| --- | --- | --- |
| TASK_00 | Repository Audit and Complete Screen Map | COMPLETED — docs created/cross-checked |
| TASK_01 | Home Screen Reorganization | COMPLETED — CI verified (run 52955159901); E-014 physical-device check remains |
| TASK_02 | Subjects and Consistent Subject/Bank Hierarchy | COMPLETED — CI verified (run 52955159901) |
| TASK_03 | Central Generation Entry and AI Generation Flow | COMPLETED — CI verified (run 52955159901); E-024 product limitation documented |
| TASK_04 | Source Association and Reuse | COMPLETED — CI verified (run 52955159901) |
| TASK_05 | Manual JSON Generation | COMPLETED — CI verified (run 52955159901); typed non-MCQ import proposal awaits owner decision |
| TASK_06 | Mistakes Notebook | COMPLETED — CI verified (run 52955159901) |
| TASK_07 | Daily Due Review | COMPLETED — CI verified (run 52955159901) |
| TASK_08 | Statistics | COMPLETED — CI verified (run 52955159901); E-025 data-model limitation documented |
| TASK_09 | Study Tools and Bank Study Screen | COMPLETED — CI verified (run 52955159901); E-014 physical-device check remains |
| TASK_10 | Workspace, Assistant, Groups, and Secondary Navigation | COMPLETED — CI verified (run 52955159901) |
| TASK_11 | Dialogs, States, Navigation Consistency, and Accessibility | COMPLETED — CI verified (run 52955159901); E-014 physical-device check remains |
| TASK_12 | Full Regression, Integration, and Final Verification | COMPLETED — CI verified (run 52955159901, 591 tests); E-014 remains |

## Collection Rules — Phase 1

- This section is the active task-management record for the incoming original task prompts.
- Each separate task-prompt message is one independent task.
- Task numbers are assigned in the exact order received.
- Each received prompt must be recorded verbatim, including its original title and complete instructions.
- Do not execute, analyze, implement, test, or modify application functionality during collection.
- Do not invent, merge, split, rewrite, omit, rename, or reorder tasks.
- Received prompts are marked `COLLECTED`; unreceived slots remain `PENDING`.
- No task may be marked `COMPLETED` during collection.
- Execution must not begin until all prompts are collected, verified, and the owner gives explicit authorization.
- Preserve all existing project work and uncommitted changes. Do not commit, push, merge, publish, deploy, or release without explicit authorization.

## Documentation Audit Note

- All 18 independent task prompts (`TASK 01`–`TASK 18`) are recorded verbatim in received order inside the fenced `Original prompt` blocks below.
- The owner confirmed the count is 18 tasks.
- TASK 01 was executed before this collection cycle and must not be executed again; its verification limitation is preserved as E-001 in `ERRORS.md`.
- No separate ChatGPT-adjusted execution prompt texts were present in the available project record at audit time. They are not fabricated here; each slot records that fact explicitly, and any separately supplied adjusted prompt must be stored in its own field without modifying the original prompt.

## Status Tracking

Allowed statuses: `PENDING`, `COLLECTED`, `IN_PROGRESS`, `TESTING`, `BLOCKED`, `COMPLETED`.

| Task | Title | Status |
| --- | --- | --- |
| TASK 01 | CRITICAL ADDITION — CREATE, EMBED AND INTEGRATE ALL PROMPT TEMPLATES | COMPLETED — verified by CI run 52449546499 |
| TASK 02 | MULTIPLE CHOICE QUESTION GENERATION (MCQ) | COMPLETED — CI run 52449546499 passed 493 tests |
| TASK 03 | TRUE / FALSE QUESTION GENERATION | COMPLETED — CI run 52450236395 passed 496 tests |
| TASK 04 | FILL IN THE BLANK GENERATION | COMPLETED — CI run 52450707192 passed 499 tests |
| TASK 05 | OPEN-ENDED QUESTIONS AND ANSWERS | COMPLETED — CI run 52451120854 passed 501 tests |
| TASK 06 | ENGLISH TERMINOLOGY EXTRACTION | COMPLETED — CI run 52451869680 passed 504 tests |
| TASK 07 | DEFINITIONS GENERATION | COMPLETED — CI run 52452348802 passed 506 tests |
| TASK 08 | UNDERSTANDING AND ANALYSIS GENERATION | COMPLETED — CI run 52452927401 passed 508 tests |
| TASK 09 | FLASHCARD GENERATION | COMPLETED — CI run 52453383623 passed 510 tests |
| TASK 10 | GLOBAL GENERATION RULES | COMPLETED — CI run 52453950370 passed 512 tests |
| TASK 11 | PAGE-BY-PAGE SOURCE PROCESSING — MANDATORY | COMPLETED — CI run 52458378138 passed 520 tests |
| TASK 12 | FINAL INTEGRATION AND VERIFICATION | COMPLETED — CI run 52459100064 passed 522 tests |
| TASK 13 | TASK 01 — COMPREHENSIVE GENERATION PIPELINE AUDIT AND BASELINE | COMPLETED — CI run 52459577798 passed 522 tests |
| TASK 14 | TASK 02 — AUTOMATIC SOURCE PREPROCESSING AND PERSISTENT PAGE STORAGE | COMPLETED — CI run 52460987028 passed 529 tests |
| TASK 15 | TASK 03 — AI GENERATION ENGINE PERFORMANCE OPTIMIZATION | COMPLETED — CI run 52467717477 passed 531 tests |
| TASK 16 | TASK 04 — GENERATION RELIABILITY, VALIDATION, RECOVERY AND PROGRESSIVE RESULTS | COMPLETED — CI run 52480576256 passed 531 tests |
| TASK 17 | TASK 05 — FINAL PERFORMANCE BENCHMARKS AND QUALITY VERIFICATION | COMPLETED — CI run 52481332662 passed 531 tests |
| TASK 18 | RESPONSIVE TWO-COLUMN STUDY TOOLS GRID (RTL PRESERVATION) | COMPLETED — CI run 52482267318 passed 534 tests |

## Task Slots

### TASK 01

- **Status:** COMPLETED — verified by CI run 52449546499
- **Original title:** CRITICAL ADDITION — CREATE, EMBED AND INTEGRATE ALL PROMPT TEMPLATES
- **Adjusted execution prompt:** Not separately supplied in the available project record; see original prompt and execution-cycle instructions. Do not fabricate adjusted text.
- **Execution record:** Previously executed before this collection cycle; do not execute again. Outstanding verification limitation: E-001 in `ERRORS.md`.
- **Original prompt:**

```text
CRITICAL ADDITION — CREATE, EMBED AND INTEGRATE ALL PROMPT TEMPLATES

You are responsible for authoring the actual AI prompts yourself.

Do NOT ask the user to provide prompt texts.
Do NOT leave placeholder prompts, generic instructions or TODO comments.
Do NOT merely describe the prompts in documentation.

1. Inspect the existing application

Before making changes:

- Inspect the existing project architecture.
- Identify all supported content types and their actual JSON schemas.
- Locate the Gemini generation service and external prompt-copying implementation.
- Identify the existing document extraction and page-processing pipeline.
- Preserve the existing application architecture and UI wherever possible.

Do not assume that all content types share one JSON schema. Use the actual schemas and parsers supported by the application.

2. Author the complete prompt library

Create complete, production-ready, specialized prompt templates for:

1. Multiple Choice Questions.
2. True / False.
3. Fill in the Blank.
4. Open-ended Questions and Answers.
5. English Terminology Extraction.
6. Definitions.
7. Understanding and Analysis.
8. Flashcards.

Write the actual instructions, rules, constraints, validation requirements and examples required for each type.

3. Store prompts inside the application

Implement a maintainable internal prompt-template system.

The templates must:

- Be part of the application source code.
- Be available during normal application execution.
- Work without external hosting or manually supplied prompt files.
- Support dynamic injection of user settings and source content.

4. One source of truth

Internal Gemini generation and external prompt copying MUST use the same underlying prompt templates.

Avoid duplicated prompt definitions.

Create shared global instructions and specialized type-specific modules where appropriate.

5. Integrate with Gemini

The internal Gemini generation service must automatically select the correct specialized template based on the selected content type.

The actual specialized instructions must be included in the generation request.

Do not leave the prompt library disconnected from the generation service.

6. Integrate external prompt copying

The copy-prompt feature must build its final prompt dynamically using the same template system.

Include:

- Selected content type.
- Requested question count.
- Selected language.
- Difficulty.
- Other applicable user settings.
- Source content requirements.
- Exact JSON output contract.

7. Mandatory specialized requirements

English Terminology:

- Extract only English terminology literally present in the original Arabic source.
- Never translate Arabic words into English.
- Never invent English terms.
- Preserve exact spelling and complete multi-word terminology.
- Verify every term against the original source text.

Multiple Choice:

- Exactly four options.
- Exactly one correct answer.
- Homogeneous options in category, grammatical structure and approximate length.
- Plausible and challenging distractors.
- No duplicate or semantically equivalent options.
- Do not reveal the correct answer through wording or formatting.
- Ground answers and explanations in the source.

Every other content type must have its own appropriate specialized requirements.

8. Scope control

Do not redesign unrelated screens or remove existing functionality.

Do not change unrelated database structures or services.

Make only the changes necessary to implement the requested integrated prompt system.

Do not merge, publish, push or release changes unless explicitly authorized.

Implement the system, not just documentation about it.
```

### TASK 02

- **Status:** COMPLETED — CI run 52449546499 passed 493 tests
- **Original title:** TASK 02 — MULTIPLE CHOICE QUESTION GENERATION (MCQ)
- **Adjusted execution prompt:** Not separately supplied in the available project record; see original prompt and execution-cycle instructions. Do not fabricate adjusted text.
- **Execution record:** Audited existing MCQ prompt/parser/schema/service; fixed confirmed gaps E-003–E-006 in `prompt_templates.dart`, `ai_generated_questions_parser.dart`, `ai_generated_question.dart`, `ai_generation_service.dart`, docs, and added focused unit/integration tests. Local pure-Dart checks passed (`MCQ_PURE_DART_CHECKS_OK`, `TASK02_CLOSURE_PURE_DART_CHECKS_OK`). GitHub Actions `Verify Tests` run `52449546499` on commit `de7ffe4448d35c07b531015a5e642618fd5c11ed` passed formatting, localization sync, `flutter analyze`, and all 493 tests (`All tests passed!`). TASK 02 is COMPLETED.
- **Original prompt:**

```text
TASK 02 — MULTIPLE CHOICE QUESTION GENERATION (MCQ)

Audit, Complete, Validate, and Test Existing Implementation

The previous TASK 01 implemented a centralized prompt-template library covering all eight content types.

Its implementation report explicitly claims that MCQ specialization is already implemented, including:

- Exactly four options.
- Exactly one correct answer.
- Homogeneous and comparable options.
- Plausible distractors.
- Prevention of answer leakage.
- Source-grounded answers and explanations.
- Existing strict option-length balance rules.

Therefore, this task is NOT a fresh implementation.

Your responsibility is to audit the existing MCQ implementation against the complete requirements below, identify actual gaps, fix only confirmed defects, and add comprehensive regression tests.

Do not duplicate existing functionality or introduce a second MCQ prompt definition.

1. Preserve Existing Architecture

Inspect and reuse:

- "lib/domain/services/prompt_templates.dart"
- "lib/domain/services/ai_prompt_engine.dart"
- "lib/domain/services/question_prompt.dart"
- "lib/domain/services/lecture_generation_prompt.dart"
- "lib/domain/entities/ai_question_type.dart"
- "lib/domain/entities/ai_generation_request.dart"
- Existing MCQ parsers, validators, entities, and generation services.
- Existing internal Gemini generation flow.
- Existing external PromptScreen flow.

Maintain PromptTemplateLibrary as the single source of truth.

Do not break:

- Existing "QuestionPrompt.text" compatibility.
- Existing KQ2 MCQ import contract.
- Existing stored question records.
- Existing generation and practice screens.
- Existing localization and public APIs.

2. MCQ Generation Requirements

Verify that both internal generation and external prompt copying enforce all the following rules.

Source grounding

- Generate questions exclusively from the supplied source.
- Do not use unsupported external knowledge.
- Every correct answer must be directly supported by the source.
- Every explanation must be supported by the source.
- Do not invent missing information.
- Return fewer questions rather than fabricate questions when the source cannot support the requested count.

Exact option structure

Every question must contain:

- Exactly four options.
- Exactly one correct answer.
- One unambiguously correct answer.
- No missing, empty, or malformed options.

Option quality

Options must be:

- Scientifically and conceptually homogeneous.
- Grammatically comparable.
- Similar in approximate length and detail.
- Consistent in category and level of specificity.

Distractors must be plausible and relevant.

Reject:

- Humorous or absurd distractors.
- Obviously incorrect or unrelated options.
- Duplicate options.
- Semantically equivalent options.
- Overlapping options that could both reasonably be correct.
- Options that reveal the answer through wording or formatting.

The correct answer must not be noticeably longer, more detailed, or stylistically different from the distractors.

Difficulty and output settings

Respect:

- Requested question count.
- Selected difficulty.
- Requested output language.
- Lecture or exercise title.
- Source content and source requirements.
- Batch number and batch size.
- Previously tested questions and duplicate prevention.

3. Internal Gemini Generation

Audit the complete internal flow:

"AiGenerationService → AiPromptEngine → PromptTemplateLibrary"

Verify that:

1. Selecting MCQ always selects the specialized MCQ template.
2. All required generation parameters reach the prompt builder.
3. The actual MCQ Gemini response schema matches the existing parser.
4. Exactly four options and one correct answer are validated after generation.
5. Invalid or ambiguous questions are rejected or safely handled.
6. Partial valid results are preserved when appropriate.
7. Insufficient source material does not cause fabricated questions.
8. Batch generation does not introduce duplicates.

Do not assume prompt instructions alone guarantee valid model output. Inspect the actual post-generation validation path.

If a validation gap exists, implement the smallest compatible correction and add regression tests.

4. External Prompt Copying

Audit PromptScreen and the external MCQ prompt builder.

Verify that:

- MCQ is selected correctly.
- The generated prompt includes all mandatory MCQ rules.
- Source content is handled correctly.
- Question count, language, difficulty, and title are respected.
- The output contract matches the actual MCQ parser schema.
- The default MCQ prompt preserves the existing KQ2 compatibility contract.
- Copying works through the existing interface.

Internal and external generation must share the same MCQ production rules.

Do not create a separate independent set of MCQ instructions.

5. JSON Schema and Parser Compatibility

Inspect the actual parser and its expected JSON structure.

Verify:

- Required fields.
- Option representation.
- Correct-answer representation.
- Explanation fields.
- Field types.
- Nullability and optional fields.
- Existing KQ2 import compatibility.

Do not invent a new schema or replace the existing one without a demonstrated technical necessity.

Test actual valid and invalid JSON examples against the real parser.

6. Required Regression Tests

Extend the existing prompt-template tests or add focused MCQ tests.

At minimum, test:

1. Exactly four options are required.
2. Fewer than four options are rejected.
3. More than four options are rejected.
4. Exactly one correct answer is required.
5. Zero correct answers are rejected.
6. Multiple correct answers are rejected.
7. Empty options are rejected.
8. Exact duplicate options are rejected.
9. Semantically equivalent or overlapping options are checked.
10. Ambiguous questions are rejected where deterministically detectable.
11. Correct-answer length imbalance is detected using existing strict rules.
12. Unsupported answers and explanations fail source-grounding validation where verifiable.
13. Valid MCQ JSON passes the real parser.
14. Invalid MCQ JSON fails safely.
15. Internal MCQ prompt includes all mandatory rules.
16. External MCQ prompt includes the same mandatory rules.
17. Legacy "QuestionPrompt.text" remains compatible.
18. KQ2 import compatibility remains intact.
19. Batch duplicate prevention works.
20. Insufficient source material does not cause fabricated questions.

Do not implement unreliable semantic validation using simplistic string matching and claim it guarantees semantic correctness.

Clearly distinguish deterministic automated checks from model-dependent semantic quality checks.

7. Verification

Determine whether Flutter tooling is available.

If available, execute:

- "flutter analyze"
- Focused MCQ tests.
- "flutter test" for the full suite when practical.
- Existing prompt-template and generation widget tests.
- Formatting checks.
- "git diff --check".

If Flutter tooling is unavailable, execute every relevant Dart-level verification possible and explicitly document the limitation.

Never report unexecuted tests as passed.

8. Scope and Restrictions

- Do not reimplement the centralized prompt library.
- Do not duplicate the MCQ template.
- Do not modify unrelated content types.
- Do not modify database schemas or migrations.
- Do not weaken existing validation to make tests pass.
- Do not delete existing compatibility code.
- Preserve all current uncommitted changes.
- Do not commit, push, merge, publish, deploy, or release anything.
- Do not independently choose TASK 03 or start another task.

9. Final Report

Provide:

1. Existing MCQ implementation discovered.
2. Requirements already satisfied.
3. Confirmed gaps.
4. Changes made and their justification.
5. Internal generation verification.
6. External prompt verification.
7. JSON schema and parser compatibility results.
8. Regression test results.
9. Flutter analysis and test results.
10. Exact files changed.
11. Remaining limitations.
12. Git branch, HEAD commit, and working-tree status.

Clearly distinguish previously existing implementation from changes introduced by TASK 02.

Stop after completing TASK 02 and provide the report.
```

### TASK 03

- **Status:** COMPLETED — CI run 52450236395 passed 496 tests
- **Original title:** TASK 03 — TRUE / FALSE QUESTION GENERATION
- **Adjusted execution prompt:** Not separately supplied in the available project record; see original prompt and execution-cycle instructions. Do not fabricate adjusted text.
- **Execution record:** Enhanced True/False specialized prompt rules; added required non-empty explanation validation; added focused schema/truth/explanation/duplicate/source-grounding prompt tests. GitHub Actions run `52450236395` passed formatting, analyze, and 496 tests.
- **Original prompt:**

```text
TASK 03
TRUE / FALSE QUESTION GENERATION

Implement the True/False prompt for both internal generation and external copying. Create clear, self-contained statements that can be judged using the supplied source alone. Each statement should test one meaningful concept. Avoid ambiguity, vague qualifiers, double negatives, and trick wording. False statements must be plausible, and their explanations must identify and correct the false part using the source. Avoid duplicates. Balance true and false items where possible without distorting facts. Respect count, language, difficulty, and source. Use the existing parser's exact JSON schema. Return fewer valid items rather than invent. Add schema, truth-value, explanation, duplication, and source-grounding tests.
```

### TASK 04

- **Status:** COMPLETED — CI run 52450707192 passed 499 tests
- **Original title:** TASK 04 — FILL IN THE BLANK GENERATION
- **Adjusted execution prompt:** Not separately supplied in the available project record; see original prompt and execution-cycle instructions. Do not fabricate adjusted text.
- **Execution record:** Enhanced Fill-in-the-Blank prompt rules; added exactly-one-blank parser validation; added schema/blank/answer/duplicate/source tests. GitHub Actions run `52450707192` passed formatting, analyze, and 499 tests.
- **Original prompt:**

```text
TASK 04
FILL IN THE BLANK GENERATION

Implement the Fill-in-the-Blank prompt for internal generation and external copying. Create meaningful source-grounded sentences with one clearly identifiable missing word, phrase, value, or concept. The context must make the expected answer fair and unambiguous. Avoid blanks with many equally valid answers unless the existing model supports accepted alternatives. Preserve terminology, symbols, units, and spelling. Do not require information absent from the source. Include the answer and explanation where supported. Use the actual existing JSON schema, not an assumed MCQ/KQ2 schema. Respect source, count, language, and difficulty. Return fewer items if necessary. Test schema, blank placement, answer validity, ambiguity, duplicates, and source support.
```

### TASK 05

- **Status:** COMPLETED — CI run 52451120854 passed 501 tests
- **Original title:** TASK 05 — OPEN-ENDED QUESTIONS AND ANSWERS
- **Adjusted execution prompt:** Not separately supplied in the available project record; see original prompt and execution-cycle instructions. Do not fabricate adjusted text.
- **Execution record:** Enhanced Open-ended Q&A prompt rules; added schema/completeness/empty/duplicate/source tests. GitHub Actions run `52451120854` passed formatting, analyze, and 501 tests.
- **Original prompt:**

```text
TASK 05
OPEN-ENDED QUESTIONS AND ANSWERS

Implement the open-ended Q&A prompt for internal generation and external copying. Generate focused questions requiring meaningful written answers. Answers must directly address the question, include essential source-supported points, and avoid outside facts or invented examples. Avoid vague, excessively broad, compound, or repetitive questions. Match answer depth to difficulty and available source content. Use the exact existing Q&A JSON schema. Respect count, language, difficulty, and source settings. Return fewer questions if the source is insufficient. Test schema, completeness constraints, empty content, duplicates, and source grounding.
```

### TASK 06

- **Status:** COMPLETED — CI run 52451869680 passed 504 tests
- **Original title:** TASK 06 — ENGLISH TERMINOLOGY EXTRACTION
- **Adjusted execution prompt:** Not separately supplied in the available project record; see original prompt and execution-cycle instructions. Do not fabricate adjusted text.
- **Execution record:** Enhanced literal terminology prompt rules; added deterministic literal-substring/English-term/accepted-answer validation; updated legacy test fixtures to terminology extraction semantics; added prompt/schema/translation/invented/misspelled/duplicate tests. GitHub Actions run `52451869680` passed formatting, analyze, and 504 tests.
- **Original prompt:**

```text
TASK 06
ENGLISH TERMINOLOGY EXTRACTION

Implement English terminology extraction as literal extraction, NOT translation. Extract only English words or multi-word terms that literally occur in the supplied Arabic source. Never translate Arabic terms into English, use general knowledge, or invent terminology. Preserve exact spelling, capitalization, and multi-word boundaries, such as Cell Membrane. Questions and explanations may be Arabic, while the answer must be the exact original English term. Every term must pass a literal substring check against the original source text. Preserve page number and source reference where available. Extract only from the current page during page-by-page processing. If there are insufficient terms, return fewer items and report that fact. Use the actual existing JSON schema. Add tests rejecting translated, invented, misspelled, or non-literal terms.
```

### TASK 07

- **Status:** COMPLETED — CI run 52452348802 passed 506 tests
- **Original title:** TASK 07 — DEFINITIONS GENERATION
- **Adjusted execution prompt:** Not separately supplied in the available project record; see original prompt and execution-cycle instructions. Do not fabricate adjusted text.
- **Execution record:** Enhanced Definitions prompt rules; added required term and source-presence validation; schema requires term; added prompt/schema/term/source/duplicate tests. GitHub Actions run `52452348802` passed formatting, analyze, and 506 tests.
- **Original prompt:**

```text
TASK 07
DEFINITIONS GENERATION

Implement the Definitions prompt for both generation paths. Select meaningful concepts actually present in the source and define them accurately according to the source. Do not add definitions from general knowledge when the source does not support them. Avoid circular definitions, merging distinct concepts, unsupported synonyms, and duplicated entries. Preserve technical distinctions and terminology. Respect count, language, difficulty, and source. Use the exact existing definitions parser schema. Return fewer definitions rather than invent. Test schema, source presence, definition completeness, duplicates, and unsupported claims.
```

### TASK 08

- **Status:** COMPLETED — CI run 52452927401 passed 508 tests
- **Original title:** TASK 08 — UNDERSTANDING AND ANALYSIS GENERATION
- **Adjusted execution prompt:** Not separately supplied in the available project record; see original prompt and execution-cycle instructions. Do not fabricate adjusted text.
- **Execution record:** Enhanced Understanding and Analysis prompt rules; added required explanation validation and schema requirement; added prompt/schema/answer/explanation/duplicate tests. GitHub Actions run `52452927401` passed formatting, analyze, and 508 tests.
- **Original prompt:**

```text
TASK 08
UNDERSTANDING AND ANALYSIS GENERATION

Implement the Understanding & Analysis prompt for internal and external generation. Create questions testing comprehension, relationships, reasoning, comparison, and interpretation of ideas supported by the source. Questions must require understanding, not merely copying a sentence. Answers must be derivable from the source; do not introduce outside facts or speculative causal relationships. Ask one focused analytical task at a time. Provide clear model answers. Match reasoning complexity to the selected difficulty. Avoid duplicates and superficial rewordings. Use the actual existing JSON schema. Respect source, count, language, and difficulty. Return fewer valid questions when necessary. Test schema, source traceability, answer presence, duplicates, and unsupported claims.
```

### TASK 09

- **Status:** COMPLETED — CI run 52453383623 passed 510 tests
- **Original title:** TASK 09 — FLASHCARD GENERATION
- **Adjusted execution prompt:** Not separately supplied in the available project record; see original prompt and execution-cycle instructions. Do not fabricate adjusted text.
- **Execution record:** Enhanced Flashcards prompt rules; added required learning_objective validation; added prompt/schema/front-back/duplicate tests. GitHub Actions run `52453383623` passed formatting, analyze, and 510 tests.
- **Original prompt:**

```text
TASK 09
FLASHCARD GENERATION

Implement the Flashcards prompt for both internal generation and external copying. Each card must test one clearly defined fact, term, relationship, or concept. The front must provide a focused question or cue; the back must provide a concise, correct, source-grounded answer. Avoid broad cards testing many facts, trivial clues, duplicate cards, and outside information. Preserve terminology, values, symbols, and distinctions. Respect count, language, difficulty, and source. Use the exact existing flashcard JSON schema. Return fewer cards rather than invent. Test schema, front/back completeness, duplicates, and source support.
```

### TASK 10

- **Status:** COMPLETED — CI run 52453950370 passed 512 tests
- **Original title:** TASK 10 — GLOBAL GENERATION RULES
- **Adjusted execution prompt:** Not separately supplied in the available project record; see original prompt and execution-cycle instructions. Do not fabricate adjusted text.
- **Execution record:** Added shared global rules (source/page traceability, deterministic vs semantic validation), extracted shared settings/source builder used by internal and external prompts, added all-eight-tools regression tests. GitHub Actions run `52453950370` passed formatting, analyze, and 512 tests.
- **Original prompt:**

```text
TASK 10
GLOBAL GENERATION RULES

Create one shared global ruleset for all eight Study Tools. Use only the selected source as factual authority. Never invent or supplement facts from general knowledge. Respect user-selected type, count, language, difficulty, and supported metadata. Use each type's actual existing JSON schema. Produce valid machine-readable JSON in the required format, validate before saving, and reject malformed or incomplete records. Avoid ambiguity, repetition, superficial paraphrases, and answer-revealing clues. Preserve source/page traceability. Internal generation and copied external prompts must use the same authoritative templates and settings builder. Apply deterministic validation wherever possible and semantic review where code alone cannot prove quality. Report insufficient source material honestly.
```

### TASK 11

- **Status:** COMPLETED — CI run 52458378138 passed 520 tests
- **Original title:** TASK 11 — PAGE-BY-PAGE SOURCE PROCESSING — MANDATORY
- **Adjusted execution prompt:** Not separately supplied in the available project record; see original prompt and execution-cycle instructions. Do not fabricate adjusted text.
- **Execution record:** Added `SourcePageExtractor`/`PageByPageProcessor` with text form-feed and best-effort PDF page extraction, OCR-failure recording, independent page generation, blank-page skipping, cancellation/resume/retryFailedOnly, cross-page duplicate filtering, page attribution, and `AiGenerationService` page-by-page orchestration for multi-page/PDF sources. Added unit and service integration tests. GitHub Actions run `52458378138` passed formatting, analyze, and 520 tests.
- **Original prompt:**

```text
TASK 11
PAGE-BY-PAGE SOURCE PROCESSING — MANDATORY

Implement actual page-by-page processing in application code, not just prompt instructions. Detect document page count and use the existing PDF/OCR extraction pipeline. Extract and retain each page separately with its page number and source identity. Starting at page one, process each page independently: extract, assess usefulness, generate using only that page, validate schema and source support, check duplicates, persist results and status, then proceed. Record blank or irrelevant pages as skipped with a reason. Do not silently skip pages or mix later-page content into the current page. English terminology must be checked against the current page's original text. Bounded batching is allowed only if page boundaries and independent validation/attribution are preserved. Track total/current/completed/skipped/failed pages and generated items. Persist completed work, support cancellation, resume, and retry only failed pages. Merge results after processing all pages and check cross-page duplicates. Never report completion while pages remain unprocessed. Add tests for boundaries, page attribution, OCR failures, retries, resume, duplicates, and literal term matching.
```

### TASK 12

- **Status:** COMPLETED — CI run 52459100064 passed 522 tests
- **Original title:** TASK 12 — FINAL INTEGRATION AND VERIFICATION
- **Adjusted execution prompt:** Not separately supplied in the available project record; see original prompt and execution-cycle instructions. Do not fabricate adjusted text.
- **Execution record:** Added final integration tests verifying all eight prompt/schema/parser mappings, shared templates/settings/source injection, page attribution end-to-end, and absence of placeholders; inspected final diff. GitHub Actions run `52459100064` passed formatting, analyze, and 522 tests.
- **Original prompt:**

```text
TASK 12
FINAL INTEGRATION AND VERIFICATION

Integrate all eight templates, global rules, page-by-page processing, and the existing Study Tools UI. Verify each tool uses its correct template. Internal generation and external copy must share the same template source and settings. Copied prompts must include the selected type, source context, count, language, difficulty, and supported settings. Verify each output schema against its actual parser. Confirm page orchestration is implemented in code and page references are preserved. Preserve existing UI, navigation, data, and unrelated features. Run Flutter analysis and relevant unit/widget/integration/parser/template/generation tests. Inspect the final diff for TODOs, placeholders, fake outputs, dead controls, and unrelated changes. Report exact files, mappings, schemas, page behavior, actual tests, and limitations. Do not commit, push, merge, or publish.
```

### TASK 13

- **Status:** COMPLETED — CI run 52459577798 passed 522 tests
- **Original title:** TASK 13 — TASK 01 — COMPREHENSIVE GENERATION PIPELINE AUDIT AND BASELINE
- **Adjusted execution prompt:** Not separately supplied in the available project record; see original prompt and execution-cycle instructions. Do not fabricate adjusted text.
- **Execution record:** Audit-only call-flow/map, baseline availability, evidence-based bottlenecks and prioritized TASK 14–17 plan recorded in `docs/generation-pipeline-audit.md`; no source/schema/DB/prompt/UI changes. GitHub Actions run `52459577798` passed formatting, analyze, and 522 tests.
- **Original prompt:**

```text
TASK 13
TASK 01 — COMPREHENSIVE GENERATION PIPELINE AUDIT AND BASELINE

AUDIT ONLY — make no implementation changes. Inspect the actual pipeline from source selection and extraction through Gemini requests, parsing, validation, persistence, progress, retry, and recovery. Measure end-to-end time, extraction time, per-page time, request count and duration, token usage where available, batch sizes, concurrency, validation time, time to first result, retry rate, failures, and memory/database costs where measurable. Identify repeated extraction, duplicated prompt construction, unnecessary requests, serial bottlenecks, poor batching, blocking UI, and missing persistence/resume. Do not invent metrics. Provide exact files/symbols and a call-flow map, reproducible baseline results or unavailable metrics, evidence-based bottlenecks, risks/quotas, and a prioritized plan for TASK 02–05. Run only safe audit checks. Do not change source, schemas, database, prompts, UI, or configuration. Do not commit/push/merge/publish.
```

### TASK 14

- **Status:** COMPLETED — CI run 52460987028 passed 529 tests
- **Original title:** TASK 14 — TASK 02 — AUTOMATIC SOURCE PREPROCESSING AND PERSISTENT PAGE STORAGE
- **Adjusted execution prompt:** Not separately supplied in the available project record; see original prompt and execution-cycle instructions. Do not fabricate adjusted text.
- **Execution record:** Added file-backed `PersistedPageStore` keyed by owner, source fingerprint and extraction version; reused persisted page content in `AiGenerationService`; persisted per-page states/errors/references; duplicate-job guard; safe reprocessing on changed source/version; unit tests for new/unchanged/changed sources, owner isolation, failures/resume, corruption. No DB migration needed; existing data untouched. GitHub Actions run `52460987028` passed formatting, analyze, and 529 tests.
- **Original prompt:**

```text
TASK 14
TASK 02 — AUTOMATIC SOURCE PREPROCESSING AND PERSISTENT PAGE STORAGE

Implement automatic source preprocessing based on the verified audit. When a document is added, detect pages and extract/store each page separately using existing extraction/OCR capabilities. Track stable source fingerprint, page count, extraction version, timestamps, and per-page states. Make processing idempotent and prevent duplicate jobs. Reprocess safely when source content or extraction version changes. Support partial failure, resume, and targeted retry. Preserve ownership and existing data. Avoid unnecessary full-document memory copies. Add migrations only when necessary and follow project conventions; never destructively reset production data. Connect generation to persisted page content so extraction is reused. Test new/unchanged/changed sources, duplicate jobs, failures, retries, resume, ordering, ownership, and migrations. Report exact files and actual results. No commit/push/merge/publish.
```

### TASK 15

- **Status:** COMPLETED — CI run 52467717477 passed 531 tests
- **Original title:** TASK 15 — TASK 03 — AI GENERATION ENGINE PERFORMANCE OPTIMIZATION
- **Adjusted execution prompt:** Not separately supplied in the available project record; see original prompt and execution-cycle instructions. Do not fabricate adjusted text.
- **Execution record:** Added bounded configurable page concurrency (1–3) in `PageByPageProcessor` and `AiGenerationService`, deterministic cache key covering source/page/template/settings/model, persisted page reuse, shared templates, and concurrency/order/quality/cache tests. GitHub Actions run `52467717477` passed formatting, analyze, and 535 tests.
- **Original prompt:**

```text
TASK 15
TASK 03 — AI GENERATION ENGINE PERFORMANCE OPTIMIZATION

Optimize the real generation engine using audit evidence and persisted page data. Reuse preprocessed page content and shared prompt templates. Avoid repeated extraction and redundant prompt construction. Use intelligent bounded batches while preserving page boundaries. Introduce conservative configurable concurrency only when safe, initially around 2–3 requests if supported by actual Gemini quotas and device/network constraints. Respect rate limits, memory, and request-size limits. Reduce unnecessary payload/token usage without removing essential source context, quality rules, or schemas. Cache only safe deterministic intermediate results with keys covering source fingerprint, page, template version, settings, and model configuration. Prevent duplicate outputs across batches. Preserve cancellation and recovery. Never trade correctness, MCQ quality, terminology literalness, or schema validity for speed. Benchmark equivalent runs against TASK 01 and report actual improvements, request counts, timing, retries, and token metrics where available. Add concurrency, batching, caching, rate-limit, and quality regression tests. No commit/push/merge/publish.
```

### TASK 16

- **Status:** COMPLETED — CI run 52480576256 passed 531 tests
- **Original title:** TASK 16 — TASK 04 — GENERATION RELIABILITY, VALIDATION, RECOVERY AND PROGRESSIVE RESULTS
- **Adjusted execution prompt:** Not separately supplied in the available project record; see original prompt and execution-cycle instructions. Do not fabricate adjusted text.
- **Execution record:** Added truthful page progress fields to operations and progress UI, persisted sidecar without schema migration, localized page metrics, and added integration/widget assertions. Existing deterministic validation/retry/recovery/cancellation/duplicate tests retained. GitHub Actions run `52480576256` passed formatting, analyze, and 531 tests.
- **Original prompt:**

```text
TASK 16
TASK 04 — GENERATION RELIABILITY, VALIDATION, RECOVERY AND PROGRESSIVE RESULTS

Improve reliability without weakening content rules. Add deterministic validation for JSON/schema, required fields, types, option counts, answer references, non-empty text, duplicates, and literal English-term source matching. Add semantic checks where practical for ambiguity, source support, MCQ single-answer quality, and plausible distractors; do not claim simple string checks prove semantic quality. Use bounded retries/backoff for transient network/rate-limit errors; do not endlessly retry permanent content/schema failures. Retry only failed pages/batches where possible. Persist accepted results progressively and make cancellation/resume safe. Prevent duplicate jobs and writes. Preserve completed results if later work fails. Show truthful progress: total/current/completed/skipped/failed pages, completed batches, generated/accepted questions, and current state. Do not fake progress. Keep UI responsive and preserve navigation/design. Test malformed JSON, invalid schemas, rate limits, timeouts, retries, cancellation, resume, partial persistence, duplicates, progress accuracy, and UI transitions. Report exact files and actual results. No commit/push/merge/publish.
```

### TASK 17

- **Status:** COMPLETED — CI run 52481332662 passed 531 tests
- **Original title:** TASK 17 — TASK 05 — FINAL PERFORMANCE BENCHMARKS AND QUALITY VERIFICATION
- **Adjusted execution prompt:** Not separately supplied in the available project record; see original prompt and execution-cycle instructions. Do not fabricate adjusted text.
- **Execution record:** Added reproducible benchmark tool and `docs/generation-benchmarks.md` with serial/concurrent metrics, extraction/parse/prompt timings, token proxy, quality/compatibility verification summary, and unavailable live/device limitations. GitHub Actions run `52481332662` passed formatting, analyze, and 531 tests.
- **Original prompt:**

```text
TASK 17
TASK 05 — FINAL PERFORMANCE BENCHMARKS AND QUALITY VERIFICATION

Perform end-to-end verification of TASK 02–04. Make only narrow fixes for defects introduced by those tasks. Run reproducible before/after benchmarks on equivalent sources/settings and varied document sizes. Report total duration, time to first accepted result, extraction time, request count, batch sizes, concurrency, parsing/validation time, retries/failures, accepted versus requested count, and token/cost proxies where available. Verify all eight content types, MCQ four-option/one-answer rules, literal English term extraction, page boundaries and attribution, duplicate handling, schemas, persistence, resume/recovery, and existing data preservation. Run Flutter analysis, relevant unit/widget/integration/generation/migration tests. State what was not physically tested. Provide a before/after metrics table, exact files, actual outcomes, limitations, and evidence-based readiness assessment. No commit/push/merge/publish.
```

### TASK 18

- **Status:** COMPLETED — CI run 52482267318 passed 534 tests
- **Original title:** TASK 18 — TASK 18 — RESPONSIVE TWO-COLUMN STUDY TOOLS GRID (RTL PRESERVATION)
- **Adjusted execution prompt:** Not separately supplied in the available project record; see original prompt and execution-cycle instructions. Do not fabricate adjusted text.
- **Execution record:** Replaced responsive fallback/single-column and truncated labels with an always-two-column grid using equal-height row pairs, adaptive compact spacing/padding, full wrapping labels, preserved original tool order/actions/design, stable keys, and focused widget tests for column count/order/RTL/sizing/non-truncation/callbacks. GitHub Actions run `52482267318` passed formatting, analyze, and 534 tests. Physical emulator/device verification remains unavailable (E-014).
- **Original prompt:**

```text
TASK 18
TASK 18 — RESPONSIVE TWO-COLUMN STUDY TOOLS GRID (RTL PRESERVATION)

Modify the actual existing Study Tools screen in Khiarati. Replace its vertically stacked single-column cards with an exactly two-column mobile grid. First inspect the real screen, widget tree, card widgets, scrolling, navigation callbacks, theme, spacing, and RTL behavior. Use the smallest safe GridView/SliverGrid or equivalent implementation. Preserve existing app bar/header and natural vertical scrolling; do not add horizontal scrolling. Keep all tools in their original order with their original navigation/actions. Preserve background, card colors, icons, icon backgrounds, rounded corners, typography, hierarchy, and design language. Center content appropriately. Prevent overflow, clipping, and unwanted truncation without deleting or arbitrarily shortening labels. Use balanced padding and comfortable touch targets on narrow Android screens. Adapt to narrow and wider phone widths while retaining two columns on mobile. Do not create a duplicate screen or modify business logic or unrelated features. Run flutter analyze and relevant tests; add focused widget tests for column count, order, RTL, sizing, and callbacks. Verify narrow/wider emulator/device sizes if available; state clearly if physical verification was unavailable. Report exact files and actual results. Complete TASK 18 only. Do not commit, push, merge, or publish.
```

---

## Historical Project Tracker (preserved)

# TASKS.md — Khiarati work tracker

`[x]` implemented **and verified** (CI green for the change) · `[ ]` not started
or not yet verified (a note says which) · A task is only ticked after its tests
pass in CI. There is no local Flutter SDK, so verification happens in GitHub
Actions.

Last updated: 2026-12-27.

---

## Phase 0 — Environment & foundation

- [x] Inspect the Termux environment (no Flutter/Dart/Java; git, node, gh).
- [x] Create the independent project at `khiarati/` with the documented layout.
- [x] `pubspec.yaml`, `analysis_options.yaml`, `.gitignore`, `LICENSE`.
- [x] Write `AGENTS.md`, `TASKS.md`, `README.md`, `docs/json-protocol.md`.
- [x] Verify the full pipeline builds in CI for the first time.
  CI run `48630393705` (Flutter 3.50.2): analyze clean, all tests pass, release
  APK built and uploaded as artifact `khiarati-v0.1.0` (17.9 MB).

## Phase 1 — Branding

- [x] Original logo/brand generator (`tool/gen_branding.mjs`, dependency-free PNG).
- [x] App logo, launcher icons (legacy PNGs + adaptive XML), foreground/background layers.
- [x] Bundled fonts (Almarai, OFL) for Arabic + Latin.
- [x] Theme + colour system seeded from the brand teal with an amber accent.

## Phase 2 — Domain core (pure, tested)

- [x] Entities: bank, question/option, stats, attempt, settings, statistics, study plan.
- [x] `LearningEngine` (mastery, streaks, history preservation).
- [x] `QuestionSelector` (all five modes + ordering).
- [x] `ImportParser` / import models for `KHIARATI_MCQ_V1`.
- [x] Unit tests: learning engine, selector, parser.

## Phase 3 — Data layer

- [x] SQLite schema v1 with foreign keys, indexes and cascade rules.
- [x] `AppDatabase` with forward-only migration hook.
- [x] Repositories: banks, questions, learning (transactional), statistics, settings.
- [x] `ImportService` (transactional commit, duplicate policy, history preservation).
- [x] `BackupService` (validated export/restore, `KHIARATI_BACKUP_V1`).
- [x] Integration tests against real SQLite (`sqflite_common_ffi`).

## Phase 4 — Interface

- [x] App shell with bottom navigation (Home, Banks, Statistics, Settings).
- [x] Home dashboard (progress, counters, recent banks).
- [x] Banks list: search, sort, create, rename, delete.
- [x] Bank study screen: per-mode counts, import-into-bank.
- [x] Quiz screen: options, feedback, explanation, results, retry missed.
- [x] Import screen: paste/validate/preview/commit with a full localised report.
- [x] Statistics screen: metrics, 7-day chart, per-bank progress, weak questions.
- [x] Settings: language, theme, mastery threshold, default mode, order,
  backup/restore, reset, about.
- [x] Widget tests (EN/LTR home, AR/RTL home, quiz answer flow).

## Phase 5 — Android & release

- [x] `tool/configure_android.mjs` (label, icons, signing, shrinking, mirror).
- [x] `.github/workflows/android-release.yml` (analyze, test, split APK,
  artifact, release on tag).
- [x] Release notes template.
- [x] First successful CI run (analyze + test + APK) — run `48630393705`.
- [x] First release tag `v0.1.0` published — run `48632790682`; release assets
  `khiarati-v0.1.0-arm64.apk` (19.0 MB), `khiarati-v0.1.0-arm32.apk`
  (16.8 MB), `SHA256SUMS.txt`. Debug-signed (no keystore secrets yet).

## Phase 6 — Verification & polish (as CI runs)

- [x] Analyzer clean and tests green in CI (`48630393705`).
- [x] Enforced formatting gate green (`48637589291`).
- [x] Confirm generated localizations freshness check passes in CI.
- [x] Confirm the release APK builds (split per ABI) and the signature is verified.
- [ ] Confirm adaptive + legacy launcher icons render on a device.
- [ ] Manual on-device pass: import a real AI-generated payload, study, restart.

## Phase 7 — Increment v0.1.1

- [x] Browse questions screen (read-only list with answers, explanations,
  status, search) reached from the bank study screen.
- [x] Post-session "Review your answers" list on the results screen.
- [x] Import "Insert example" template button.
- [x] `docs/ai-prompt.md` copy-paste prompt.
- [x] Quiz session integration test (`test/integration/quiz_controller_test.dart`).
- [x] Release signing configured (own keystore + GitHub secrets).
- [x] CI green for v0.1.1 (`48707308505`) and a signed `v0.1.1` release published.

## Phase 8 — Study Groups (v0.2.0)

- [x] Schema v2: `study_groups` + `group_questions` (additive migration).
- [x] `StudyGroup`/`GroupSummary` entities; `StudyGroupRepository` reusing the
  shared question history (no duplicated progress).
- [x] Study Groups section with progress cards (create/edit/reorder/delete/study).
- [x] Group editor (name, description, colour, icon) and question management
  (add, remove, move to another group).
- [x] Question picker (multi-select with search).
- [x] Group-scoped quiz (`restrictToQuestionIds`) and per-group browsing.
- [x] Integration tests (CRUD, move, shared progress, v1→v2 migration) and a
  scoped-quiz widget test.
- [x] CI green for v0.2.0 and a signed `v0.2.0` release published.
- [x] Group creation opens the question picker immediately, with a Skip action
  for an empty group (v0.2.1).

## Phase 9 — Import directly into a study group (v0.3.0)

- [x] Import destination selector (bank only / existing study group) inside the
  existing import workflow; the group list shows each group's bank title.
- [x] `ImportService.resolve` preview projection (new / existing / to link /
  already in group) and an atomic `commit` that writes the questions and the
  `group_questions` membership in one transaction.
- [x] Duplicate policy reused: new ids are inserted, existing ids are linked
  without copies, history is preserved, already-grouped questions are reported,
  and invalid questions are never linked.
- [x] Report shows the real counts and offers a direct "Open the group" action.
- [x] Integration tests (new, existing, already-grouped, invalid, cross-bank
  rejection, rollback) and a widget test for the destination → import → open
  flow.
- [x] CI green for v0.3.0 (run 48734223697: analyze, all tests, APK build).
- [x] Signed `v0.3.0` release published (run 48735704520): arm64 19,389,591 B,
  arm32 17,157,091 B, SHA256SUMS verified against the CI artifact.

## Phase 10 — Session option shuffling + Needs Practice (v0.4.0)

- [x] Shuffle each question's answer options per session, including the first
  opening, with the correct index remapped for feedback and session review.
- [x] Store the selected answer in the canonical option order so browse,
  statistics and later shuffles point at the same option.
- [x] Add the **Needs Practice** mode: wrong or never attempted; hides questions
  that have only ever been answered correctly. Existing modes are unchanged.
- [x] Unit tests for the shuffler and selector, an integration test for canonical
  answer storage, and a widget assertion for the shuffled quiz flow.
- [x] CI green for v0.4.0 (run 48759573862: analyze, all tests, APK build).
- [x] Signed `v0.4.0` release published (run 48760550217): arm64 19,389,667 B,
  arm32 17,157,171 B, SHA256SUMS verified against mirror downloads.

## Phase 11 — Welcome tour + developer credit (v0.5.0)

- [x] Three-page, theme-aware first-launch welcome tour with skip/next, animated
  page indicator, responsive layout, RTL support and Arabic/English copy.
- [x] Persist the tour as seen (inverse `onboarding_done` preference) so it runs
  once on a fresh install; re-show it from Settings → About without resetting
  the flag.
- [x] Developer credit (حسن الجرك / Jassan Alkerk) in Settings → About and on the
  tour.
- [x] Unit tests for onboarding persistence and widget tests for skip/advance.
- [x] CI green for v0.5.0 (run 48792261937: analyze, all tests, APK build).
- [x] Signed `v0.5.0` release published (run 48793242450): arm64 19,390,123 B,
  arm32 17,239,543 B, SHA256SUMS verified against mirror downloads.

## Phase 12 — Developer name correction (v0.5.1)

- [x] Correct the English developer name to **Hassan Aljerk** everywhere it is
  shown (Settings → About, welcome tour, docs) while keeping حسن الجرك.
- [x] CI green for v0.5.1 (run 48799083615: analyze, all tests, APK build).
- [x] Signed `v0.5.1` release published (run 48800263553): arm64 19,390,123 B,
  arm32 17,239,543 B, SHA256SUMS verified against mirror downloads.

## Phase 13 — Localized developer credit (v0.5.2)

- [x] Show the developer name in Settings → About according to the interface
  language only: حسن الجرك in Arabic, Hassan Aljerk in English.
- [x] Unit test for the language mapping and widget tests asserting the other
  language's name is absent.
- [x] CI green for v0.5.2 (run 48803128619: analyze, all tests, APK build).
- [x] Signed `v0.5.2` release published (run 48804152279): arm64 19,390,123 B,
  arm32 17,239,543 B, SHA256SUMS verified against mirror downloads.

## Phase 14 — Theme + prompt library (v0.6.0)

> Historical note: the current `lib/core/theme/app_theme.dart` uses the custom
> `useMaterial3: false` visual system (flat surfaces, stadium buttons, floating
> capsule navigation, floating snackbars). Material 3 Expressive dynamic colour
> variants and fade-forwards page transitions are not implemented in the
> current tree.

- [x] Historical v0.6.0 theme work (later superseded by the current custom
  non-Material-3 `AppTheme`): dynamic colour claims from that release do not
  describe the current code.
- [x] Normalise card/field corner radii across the app to the expressive scale.
- [x] Fix the four home statistics cards overflowing their container: they are
  now intrinsic-height pairs, with scaling values and ellipsizing labels.
- [x] Widget test at 1.6× system text size proving the dashboard does not
  overflow.
- [x] Question-generation prompt screen with two variants (empty explanations /
  source-supported explanations), copy-to-clipboard, opened from Import and
  Settings → Tools. The full prompt text is a pure, unit-tested template.
- [x] Unit tests for both prompt variants and a widget test for the toggle.
- [x] CI green for v0.6.0 (run 48825359222: analyze, all tests, APK build).
- [x] Signed `v0.6.0` release published (run 48826378816): arm64 19,521,311 B,
  arm32 17,370,731 B, SHA256SUMS verified against mirror downloads.

## Phase 15 — Metric-card fixes, copy-only prompt, any-AI wording (v0.6.1)

- [x] Fix the statistics metric grid: drop the fixed 1.55 aspect ratio and use
  `StatTileRow` (intrinsic height) so all eight cards show their value/label.
- [x] Share one `StatTileRow` between home and statistics.
- [x] Recolour stat cards with a soft brand-teal tint + outline; "incorrect"
  uses the theme error colour.
- [x] Prompt screen no longer renders the prompt text; it is copy-only, with
  the no-explanation / with-explanation choice kept.
- [x] Replace "ChatGPT" with "AI assistant/tool" across the UI, docs and the
  prompt; state that the prompt works with any capable AI.
- [x] Publish a universal APK next to the per-ABI builds.
- [x] CI green for v0.6.1 (run 48854299547: analyze, all tests, universal + split APKs).
- [x] Signed `v0.6.1` release published (run 48858295543): universal 55,491,753 B,
  arm64 19,521,311 B, arm32 17,354,347 B; SHA256SUMS verified against mirror
  downloads.

## Phase 16 — Tutorial video (after the release)

- [x] Script and storyboard prepared in `docs/tutorial-video-script.md`: a short
  (~90 s) and a full (~5 min) cut, scene list, on-screen text and Arabic
  voice-over.
- [x] AI video-generation prompt + voice-over prompt + the exact recording
  request prepared in `docs/video-generation-prompt.md`.
- [ ] Record the screen capture + voice-over on a phone or PC with a recorder.
- [ ] Edit, add Arabic/English subtitles, publish, and link it from the release
  notes and README.

## Phase 17 — One universal APK + readable metric labels (v0.6.2)

- [x] Ship a single universal APK (all ABIs) from the release workflow, with a
  version code (3000) higher than every earlier per-ABI build, so installing
  can never be a mix-up or a downgrade.
- [x] Metric cards: the name now sits next to its icon on a large bold line,
  with the value underneath, in home, statistics and the quiz summary.
- [x] CI green for v0.6.2 (run 48926469574: analyze, all tests, universal APK).
- [x] Signed `v0.6.2` release published (run 48926988789): single universal
  `khiarati-v0.6.2.apk`, 55,491,757 B, versionCode 3000, SHA256
  `0b72a07b…f2d51` verified against the mirror download.


## Phase 18 — KQ2 format, complete prompt, review and progress upgrade

- [x] Introduce KQ2 as the default compact import format (`f`, `n`, `l`, `q`,
  `i`, `t`, `o`, `a`, `e`) with strict validation: unique ids, exact answer
  match, at least two unique non-empty options, required explanation, clear
  errors naming the affected question. Keep legacy `KHIARATI_MCQ_V1` working.
- [x] Replace the old prompt variants with the single complete KQ2 prompt;
  show it verbatim with a full Copy prompt button, the field dictionary and a
  small valid example.
- [x] Import preview lists every valid question with options, correct answer
  and explanation; editable required bank name (from `n`) before creation;
  duplicate-name warning offering the existing bank; rename keeps history.
- [x] Reusable `ExplanationCard` used in answering, review, browsing and
  import preview.
- [x] Smart Review prioritisation in `SmartReview`: incorrect, repeated
  mistakes, new, correct-not-mastered (least recent first), mastered last.
- [x] One continuous segmented progress bar (dark completed mastery, light
  initial mastery, unfilled remainder) with arithmetic-average overall percent,
  compact legend, animation, light/dark themes and empty-bank safety; applied
  to home, bank cards, bank header, statistics and groups.
- [x] Unit, integration and widget tests for KQ2, legacy compatibility, prompt
  copy, explanations, smart review, progress math, segmented bar, bank naming
  and duplicate guard, backup/restore and history preservation.
- [x] CI green for the upgrade (run `50543694621`, commit `05446eb`: analyze, format,
  131 tests passed, universal APK artifact `khiarati-v0.6.2`, no release/tag).


## Phase 19 — Redesign UI and learning features (`redesign-ui` branch)

All items below were implemented in the existing app on top of v0.6.2. CI
verification is via `.github/workflows/android-release.yml` on `redesign-ui`
(analyze, format gate, l10n sync, full test suite, universal APK build).

- [x] Step 1 foundation: no-M3 light/dark theme, floating capsule nav bar,
  redesigned quiz screen (square dark question box, capsule options), IBM Plex
  Sans Arabic font, Lucide icons, approved design mockups in `docs/design/`.
  CI green on run `50890326549`.
- [x] Library migration (separate commit): Riverpod 3, go_router, freezed/
  freezed_annotation/build_runner, http, flutter_secure_storage, file_picker.
- [x] Subjects > chapters > lectures with additive schema v3 (`chapters`,
  `lectures`, `questions.lecture_id`); existing banks, questions and history
  survive; lecture-scoped study and progress.
- [x] Flashcards, error notebook, per-subject notes and question bookmarks
  (additive schema v4) with real history recording for flashcard answers.
- [x] True/False practice derived from MCQs and timed exams with countdown,
  navigation, auto-submit, topic results and wrong-answer review.
- [x] English/Arabic terminology writing with per-letter green/red boxes by
  position, correct spelling and hints (additive schema v5).
- [x] Smart revision (cross-subject daily review via SmartReview), weak topics,
  mastery and readiness (ReadinessCalculator) on the redesigned home/progress
  screens; every percentage paired with a progress bar.
- [x] PDF lecture import and AI generation: per-user API key in
  flutter_secure_storage, Gemini/OpenAI-compatible provider switching, model/
  base URL, Test connection, KQ2 validation, review/edit/delete before atomic
  save into a chapter/lecture; INTERNET permission applied in CI Android setup.
- [x] Final verification: GitHub Actions run on the final `redesign-ui` head
  commit green (format, analyze, tests, localizations sync, universal APK).

## Phase 20 — Unified specification (PARTS 1–10)

- [x] Audit documented in `docs/audit.md`; no Supabase exists or was modified.
- [x] Gemini-only AI architecture (OpenAI-compatible removed), current model
  selected from official docs (`gemini-3.8-flash`, alternatives documented in
  `docs/ai-integration.md`), key security/proxy evaluation/cost/privacy/actual
  verification status documented honestly (no live key available).
- [x] Main feature navigation on Home + `SubjectPickerScreen` with All Subjects;
  flashcards, error notebook, notes, bookmarks, True/False, terminology, timed
  exams and Progress support subject or All Subjects scope with source labels.
- [x] Distinct stored True/False question type (create/edit/soft-delete/practice)
  excluded from MCQ selection; custom flashcards with creation, editing,
  difficult-first ordering and separate review stats.
- [x] Exam history stored separately (`exams`/`exam_questions`), never alters
  ordinary practice mastery/attempts; recent exams shown on exam setup.
- [x] Spaced-repetition ladder service used by daily Smart Review.
- [x] Separate JSON workflows: exact-id deletion preview/confirm soft-delete,
  subject export (`KHIARATI_BANK_V1`) with validated preview/merge/conflict
  handling, and full schema-versioned backup preview/merge restore with
  rollback, preferences and legacy V1 compatibility (`docs/json-management.md`).
- [x] Optional "Explain with AI" educational explanation sheet using Gemini.
- [x] Tests added for spaced repetition, JSON deletion, subject export/re-import,
  backup merge/preview/conflicts/rollback/legacy, exam history separation,
  flashcards progress, True/False type, Gemini request/prompt helpers.
- [x] Final verification: CI run on the final `redesign-ui` head commit is green
  (analyze, format, l10n sync, all tests, universal APK build); no tag, release
  or merge was created.

## Phase 21 — Direct Gemini fixes and independent mastery (redesign-ui)

- [x] Verified no intermediate Gemini server/proxy/backend exists; app calls
  generativelanguage.googleapis.com directly; docs updated with the client-key
  security disclosure and removal of the proxy recommendation.
- [x] Verified current official Gemini model docs (2026-12-22); selectable list
  reduced to verified stable Flash models `gemini-3.8-flash` (default),
  `gemini-3.6-flash`, `gemini-3.5-flash-lite`; removed deprecated/unverified
  IDs and reject stored unsupported models transparently (no silent fallback).
- [x] Split connection checks into **Validate API key** (GET /models) and
  **Test model generation** (minimal exact-model generateContent requiring
  non-empty output); distinct error categories with sanitized provider detail.
- [x] Fixed generation pipeline: KQ2 `responseJsonSchema` structured output,
  omitted unsupported `temperature`, canonical `inlineData`/`mimeType`, UTF-8
  Arabic request bytes, 10 MB raw PDF cap, thought-part filtering, block/
  finish-reason handling, robust JSON extraction, transient-only retry, detailed
  parse failure counts, direct review/save flow tests with mocked HTTP + real DB.
- [x] Fixed mastery indicators: full mastery (dark) and principle mastery
  (light, all questions with a correct attempt including mastered) are clamped
  and calculated independently across bank/global/group/curriculum/lecture/
  study-plan queries; never subtract from each other; both can reach 100%;
  combined score is their arithmetic average; two independent progress bars.
- [x] Added tests for required mastery table/independence, real-DB mastery
  independence, Gemini request/key validation/model checks/error categories/
  retry/Arabic encoding/JSON schema/parser/full generate-parse-save flow.
- [x] Verified in GitHub Actions on the final head (analyze, format, l10n sync,
  all tests, universal APK build).

## Phase 22 — Dedicated AI question generation (direct Gemini)

- [x] Verified no Gemini proxy/backend/Supabase/auth exists; direct Flutter →
  Gemini remains the only architecture; no proxy code/config/deps to remove.
- [x] Schema v7 additive migration: `materials` (highest level),
  `banks.material_id` + `question_type`, generated-answer question columns,
  `dedupe_key` partial unique index, `ai_generation_operations`; existing banks
  become materials and all history survives; backup includes materials.
- [x] Materials → single-type bank browsing UI; manual creation follows the
  hierarchy; one question type per bank; import/manual creation auto-creates a
  material when none is given.
- [x] Central `AiPromptEngine`: exact common system prompt, seven dedicated
  type prompts, dynamic batch/difficulty/language parameters, type-specific
  JSON contracts and response schemas, tested-objective context.
- [x] Dedicated AI generation screen with material selector/create, all seven
  types, custom count (quick 10/20/30/50/100, 1–500), 3 difficulties, output
  and translation languages, PDF/text source, lecture title, settings summary,
  unfinished-operation resume list; no word-count settings.
- [x] Full-screen progress screen with persisted real stages
  (completed/active/pending/failed), elapsed time, requested/generated counts,
  completed batches, rejected duplicates and actual model name; no fake timers.
- [x] Batched generation (20 per request), incremental transactional saving,
  120s per-request timeout, transient retry, failure terminal states, operation
  IDs, duplicate-request refusal, resume/restart restoration and source
  retention.
- [x] Application-level validation and duplicate prevention: strict parser for
  all seven types (four balanced MCQ options, exact answer match, True/False,
  accepted answers), text normalization + semantic/objective/answer similarity,
  within-batch/cross-batch/cross-session/cross-bank-under-material dedupe,
  replacement batches, rejected duplicates never counted, per-bank DB unique
  fingerprint.
- [x] Unit, integration (real SQLite + mocked direct Gemini HTTP) and widget
  tests covering all seven types, custom counts, 3 difficulties, batching,
  auto bank creation, hierarchy, duplicates across sessions/banks, failure
  recovery/resume, timeout, legacy features preserved.
- [x] CI green run `51081408667` on commit `c8c6489` (format, l10n sync,
  analyze, 220 tests passed, universal APK artifact `khiarati-v0.6.2`);
  no tag, release or merge created.

## Phase 23 — Fresh UI from `khiarati_all` (`redesign-ui` branch)

- [x] Added the shared approved design kit (`app_page`, `app_card`,
  `app_button`, `app_prompt_box`, `app_section`, `app_text_field`,
  `progress_ring`, `app_palette`) and redesigned the shell navigation bar.
- [x] Rebuilt every app screen on the design kit and real providers: home,
  materials, workspace tabs, quiz, true/false, flashcards, onboarding,
  subject picker, statistics, settings, AI settings, Data & JSON hub, prompt,
  import, fill-blank/written practice, answer bank manager, exam setup/session/
  results, study groups/editor/picker, bank study/manager/browse/lecture,
  notes/bookmarks/errors/terminology practice, flashcard and True/False
  managers, AI generation settings/progress, lecture upload/review, AI explain
  sheet and shared explanation/metric widgets.
- [x] Removed old `.dc.html` design mockups and obsolete old widgets/screens
  (`app_logo`, `section_header`, unused `BanksScreen`); kept all real features
  (JSON import/export/copy/delete, backup/restore, Gemini, study tools, history).
- [x] CI green on `redesign-ui` (analyze, format, l10n sync, tests, universal
  APK artifact) at run `51324124580`; no merge to `main`, tag or release.

## Phase 25 — Official 1.0.0 release + APK installation fix

- [x] Version set consistently to 1.0.0: pubspec `1.0.0+3001` (versionCode
  continues from 3000 without reset), AppConstants.appVersion 1.0.0, release
  notes, CHANGELOG, README/AGENTS release docs; tag must match pubspec or CI
  fails.
- [x] Workflow hardened: APK ZIP header + EOCD check, zipfile testzip,
  AndroidManifest.xml and classes*.dex presence, zipalign -c, aapt badging
  package/versionName/versionCode check, sha256sum -c, mandatory apksigner
  verification (release-signed required on tags), workflow artifact download
  round-trip comparison, and post-release asset download round-trip comparison.
- [x] Root-cause investigation of the reported parse failure: the v0.6.2
  GitHub Release asset metadata already matched its reported size/digest, while
  a truncated/incomplete APK download has a PK header without EOCD and a
  different hash; workflow artifacts are ZIP bundles rather than directly
  installable APKs. Release notes now point to the release APK and checksum
  verification and no longer tell users to uninstall first.
- [x] Official release v1.0.0 published from tag `v1.0.0` (run
  `51442447867`, commit `9b9ad82`): analyze clean, 236 tests passed,
  APK 62,674,032 bytes, SHA-256
  `b9d6d34938a2a79b810b59cea6f62afacfa53375b1e8c43620b8c4946c07920c`,
  ZIP/manifest/DEX valid, package com.aljerk.khiarati, versionName 1.0.0,
  versionCode 3001, V2 signer CN=Khiarati, release asset re-downloaded and
  matched byte-for-byte; branch main untouched.

## Known limitations / decisions needing future attention
- **No local compile check.** Everything is validated by CI. If CI is
  unavailable, treat all Dart as unverified. CI currently runs Flutter 3.50.4.
- **`dart format` is an enforced CI gate.** It excludes the generated
  `lib/l10n/app_localizations.dart`. Format locally with a Dart that uses the
  project language version (3.4) so local and CI agree; the Termux `dart`
  package plus a `.dart_tool/package_config.json` pinning `languageVersion:
  "3.4"` achieves this.
- **`package:flutter/material.dart` is deprecated** in the CI Flutter (post
  v3.47) in favour of a `material_ui` package that is not yet declared.
  `deprecated_member_use` is ignored in `analysis_options.yaml`; adopting the
  rename is a future task.
- **Import parse runs via `compute` with a synchronous fallback.** Very large
  payloads fall back to parsing on the main isolate if the result cannot cross
  the isolate boundary; a future task could stream validation instead.
- **`android/` is regenerated in CI**, so Gradle edits must go through
  `tool/configure_android.mjs` — never edit a checked-in Gradle file.
- **Release signing is configured.** The `ANDROID_KEYSTORE_*` secrets are set on
  the repository and the keystore lives at `../keys/khiarati-upload.p12`
  (`CN=Khiarati`). Keep that file and its password; a lost key cannot be
  replaced for already-published versions.
- **Generated localization Dart is committed** (no `flutter gen-l10n` in CI)
  because the editing machine has no Flutter SDK.

## Phase 24 — v2 subject flow, first-launch key screen, 3-per-batch stop/resume

- [x] First-launch Gemini key screen when no saved key exists; opens
  https://aistudio.google.com/app/apikey with url_launcher; key stored only in
  flutter_secure_storage; one-time flag means it never reappears after saving;
  key remains editable in Settings.
- [x] v2 design flow on real app components/database: Home -> subjects ->
  sources -> type grid -> setup -> progress; subject icons, multi-source
  ownership and subject-scoped statistics; existing workspace/features kept.
- [x] Real incremental generation capped at 3 questions per request with each
  batch saved transactionally, graceful stop/pause and resume; default Gemini
  model name unchanged.
- [x] Schema v9 additive migration (sources, material icon, bank target count)
  with legacy source copy-forward, backup/restore updated, and tests updated.
- [x] CI green verification: run `51383559911` (format, l10n sync, analyze,
  all tests, universal APK built); no merge to `main`, tag or release.

## Phase 26 — TASK 00–10 completion and production release v1.0.3 (2026-12-27)

### Task completion evidence

- [x] **TASK 00 — Database migration hardening (supporting work, not a
  replacement for TASK 01–10):** schema preflight/fingerprint validation,
  fail-closed rejection of partial/unknown/trigger/virtual-table schemas, safe
  Case B repair for complete v9 databases with lowered `user_version`, and
  compatibility tests. `databaseVersion` remains 9.
- [x] **TASK 01 — Fix Backup & Restore with Safe Additive Merge:** threshold-aware
  mastery merge, strict metadata/preference validation and 18-table ID-remap /
  repeat-restore coverage (`d7fdb60`, `326665f`).
- [x] **TASK 02 — Fix Study Groups Data Integrity:** validated transactional
  moves/adds/removes/reordering, cross-bank rejection, shared-history counts and
  group import/link coverage (`9d786b6`, `3089db7`, `74af02d`).
- [x] **TASK 03 — Fix Study Mode Defaults and Learning Mastery Logic:**
  centralized 1–5 threshold normalization, two-way mastery reevaluation,
  serialized settings refresh and bank/group default-mode tests (`f8b6074`).
- [x] **TASK 04 — Make Question Re-import Safe for Existing Learning History:**
  option-text history remapping, unknown-index preservation, mastery revocation
  on significant changes and re-import regression coverage (`9d786b6`,
  `74af02d` integration).
- [x] **TASK 05 — Fix Riverpod Cache Invalidation After Database Changes:**
  shared cache-invalidation extension, mutation call sites, serialized settings
  saves and stale async quiz/exam/import protection (`9d786b6`, `3089db7`).
- [x] **TASK 06 — Harden KQ2 and Legacy Import Validation:** strict format,
  language and field validation, limits, shared persistence validation and
  transactional import/group/lecture saving (`74af02d`, `2d4c081`).
- [x] **TASK 07 — Fix Statistics Empty State and Study Session Lifecycle:**
  empty-state actions, failure retry, one-time session-start recording and
  stale quiz-load protection (`9d786b6`, `3089db7`).
- [x] **TASK 08 — Audit Dependencies, Theme Consistency, and Documentation:**
  bounded `intl` compatibility, non-M3 IBM Plex theme test, schema-v9/19-table/
  migration/backup documentation and fail-closed signing documentation
  (`9d786b6`, `659ff3d`).
- [x] **TASK 09 — Full Khiarati Regression Audit and Verification:** complete
  suite, migration compatibility, backup/import/group/mastery/async/widget/
  release-integrity coverage and final CI verification.
- [x] **TASK 10 — Release Integrity and Verified Release Preparation:**
  fail-closed signing, release metadata validator, exact-APK SHA-256 handling,
  debug-signing rejection, published-asset round-trip verification and
  production release validation (`85a05cb`, `e0a527c`, `2454eb4`).

### Final release evidence

- **Version / versionCode:** `1.0.3` / `3004`
- **Release commit / tag:** `33d5f1eb93ea471039fc075912865aab4b06f04c` /
  `v1.0.3` on `main`
- **GitHub Release:** https://github.com/hassanaljerk/khiarati/releases/tag/v1.0.3
- **APK:** `khiarati-v1.0.3.apk`, 79,219,213 bytes, package
  `com.aljerk.khiarati`, versionName `1.0.3`, versionCode `3004`,
  minSdk API 24 (Android 7.0)
- **SHA-256:** `2ea97053275b34ea46c0efd46dc628eb06d7ba7efb506e383cb43ee79c2bb8f6`
- **Release signing:** APK Signature Scheme v2 verified; certificate
  `C=SA, O=Khiarati, CN=Khiarati`; debug signing rejected by workflow.
- **Automated verification:** `Verify Tests` run `52141120438` on merged
  `main`: 468 tests passed, 0 failed, 0 skipped; Flutter Analyze clean;
  formatting 217 files, 0 changed; localization sync 1041 messages.
- **Production build/release run:** `Build & Release` run `52141447588` on
  `v1.0.3`: APK ZIP/manifest/DEX/package/version/zipalign/signature/SHA-256
  checks passed; workflow artifact round-trip and published release asset
  download round-trip passed.
- **Documentation historical note:** `docs/audit.md` retains its 2026-12-22
  schema-v6 record with an explicit current-schema-v9 clarification; current
  facts live in `AGENTS.md`, `README.md` and this section.
- **Remaining limitation:** no physical Android device or `adb` was available
  in the Termux environment, so manual on-device installation/launch/workflow
  testing could not be performed; automated APK structure, signature, version,
  checksum and public-download verification passed. Google Play publication was
  not performed or configured.
