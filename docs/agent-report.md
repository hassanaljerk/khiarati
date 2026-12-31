# Khiarati — Study Fixes and Generation Pipeline Phases 3–6 Report

Date: 2026-12-31

Base: latest `main` after Step 0 (`9db9485` / `1479747`). Work was done
directly on `main`; no branches, force-push, tags or releases were used.
Existing UI reorganization and Mistakes Notebook on `main` were preserved;
Mistakes Notebook already had the subject→bank hierarchy and mistake ratio bar,
so it was **not modified or redesigned**.

## Part A — Study fixes

### A1. All study modes work for every question type

- Changed `lib/domain/services/question_selector.dart` so active questions of
  every type participate in every mode (previously only `QuestionType.mcq`).
- `lib/features/question_banks/bank_study_screen.dart` now routes study modes
  for answer-based banks to `AnswerPracticeScreen` and for MCQ/True-False banks
  to the option player (`QuizScreen`). `AnswerPracticeScreen` accepts a
  `StudyMode`/`randomOrder`, uses `QuestionSelector`, records attempts through
  `LearningRepository` and invalidates library caches. `TrueFalseScreen` also
  invalidates caches after recording answers.
- Tests: expanded `test/unit/question_selector_test.dart` for all types and
  modes, updated `test/integration/true_false_test.dart`, added
  `test/widget/study_all_types_test.dart` (all six modes open the matching
  player for text and True/False banks; True/False and text attempts persist and
  update progress).

### A2. Overall progress bars

- `lib/features/materials/materials_screen.dart`: aggregate
  `LearningProgressSummary` at the top of Materials.
- `lib/features/subjects/kind_banks_screen.dart`: aggregate
  `LearningProgressSummary` at the top of the material's banks list.
- `SubjectViewScreen` already had a material overall progress card on `main`
  and was kept unchanged (verified in tests).
- Tests: new `test/widget/overall_progress_test.dart`.

### A3. Terminology terms with periods

- `lib/domain/services/ai_generated_questions_parser.dart`: accepts internal
  periods such as `E. coli`; still rejects trailing periods, sentence
  boundaries, Arabic/mixed text, explanatory sentences and >8-word phrases.
- Tests: expanded `test/unit/output_language_prompt_test.dart`.

### Part A verification and APK

- Code commit: `84574c3ed6e0f3c69c1c71f5134b613e4261ecb5` (fix commit
  `75097994f74694b00013d4fcf2192043dc636062`).
- Verify Tests run `52963676523` on `7509799`: **success**.
- Signed test APK Build & Release run `52964091380` on `7509799`:
  **success**, artifact **`khiarati-v1.0.3`** (`khiarati-v1.0.3.apk`), no tag
  or GitHub Release published.

## Part B — Phase 3 knowledge map

- Added:
  - `lib/domain/entities/knowledge_map.dart` (items/pages/map entities with
    status, reason, kind, statement, quote, importance, page).
  - `lib/domain/services/knowledge_map_parser.dart` (strict JSON validation:
    every page listed, no missing/duplicate pages, unique item ids, allowed
    kinds, non-empty reasons for blank/unreadable/failed pages, no invented
    items on failed pages).
  - `lib/domain/services/knowledge_map_prompt.dart` (versioned
    `knowledge-map-v1` prompt/schema; page-range requests; PDF/file rules;
    tables/equations/images; verbatim quote rules).
  - `lib/data/services/knowledge_map_store.dart` (file cache keyed by owner +
    source fingerprint + prompt version + model; partial maps for resume).
  - `lib/data/services/knowledge_map_service.dart` (PDF sent as inlineData or
    fileUri, never `SourcePageExtractor` text; range requests; truncated
    `finishReason`/invalid range retried with smaller ranges; missing pages fail
    with real error; partial cache resume; cache reuse across question types).
- `lib/domain/services/ai_generated_questions_parser.dart`: removed the
  temporary `nativePdfWithoutVerificationSource` exemption; Definitions and
  English terminology now require source quotes/text. `AiGenerationService`
  feeds knowledge-map quotes into `AiGenerationRequest.sourceQuotes` for PDF
  Definitions/terminology on the legacy path and for every streaming-pipeline
  request; legacy PDF definitions/terminology service tests were updated to
  provide knowledge-map extraction responses and still pass.
- Progress page metrics show total/completed/skipped/failed pages from the map;
  extraction failures set real coded errors (`knowledgeMapFailed`,
  `knowledgeMapIncomplete`) and never silently fall back. Docs note that model
  quotes are not independent proof; Phase 5 verification is the real check.
- Tests added: `test/unit/knowledge_map_test.dart`,
  `test/integration/knowledge_map_service_test.dart` (PDF inline extraction,
  cache reuse/no second request, source/model/prompt-version invalidation,
  truncated range retry, missing page failure, stop/resume partial cache), and
  updated PDF definitions/terminology service tests.
- Commits: `07dff0177bf76586a8761ee779bc01c4f55b1826`,
  `f4f9e36841ebf4b8d3f3674666ce8d6a2a74882a`.
- Verify Tests run `52969545459` on `f4f9e36`: **success**.

## Part C — Phase 4 allocation and streaming generation

- Added:
  - `lib/domain/entities/generation_plan.dart`,
    `lib/domain/services/generation_allocator.dart` (cover every page before
    taking a second item from a page, then importance descending; no reuse;
    deterministic batches).
  - `lib/data/services/generation_plan_store.dart` (per-operation persisted
    allocation plan and done-item ids; serialized writes).
  - `lib/domain/services/incremental_json_parser.dart` (safe streaming parser
    for complete `questions`/`cards` objects; partial objects never emitted).
  - `lib/data/services/ai_service.dart`: `streamGenerateContent?alt=sse`
    streaming client, SSE event parsing, usage/finishReason handling, 429
    `Retry-After` surfaced to orchestrator, no hidden retries.
  - `lib/domain/services/prompt_templates.dart` / `ai_prompt_engine.dart`:
    item-scoped `knowledge-generation-v1` prompt and response schema with
    `itemId`/`page`; only assigned items are sent per request.
  - `lib/data/services/ai_generation_service.dart`: streaming pipeline with
    knowledge map, persisted allocation plan, max 3 parallel requests,
    adaptive gate dropping to 1 on HTTP 429 with `Retry-After`, fatal errors
    stopping further work, immediate per-question transactional saving in fast
    mode, `itemId`/`page` traceability in `externalId`, dedupe, MCQ option
    shuffle via `option_shuffler.dart` (order-dependent options never
    reordered), real request/token/time metrics and rejection reasons.
  - `lib/domain/services/option_shuffler.dart`: order-dependent option guard.
  - `lib/domain/entities/ai_generation_request.dart`: `pipelineMode`
    (`batch`/`accurate`/`fast`), default `batch` for legacy callers; UI default
    `accurate` in Part E.
  - `lib/domain/entities/ai_generation_operation.dart` and operation
    repository sidecar: persisted `pipelineMode`/`draftCount` without DB schema
    change.
- Tests added: `test/unit/generation_allocator_test.dart`,
  `test/unit/incremental_json_parser_test.dart`,
  `test/unit/ai_streaming_test.dart`,
  `test/integration/streaming_generation_test.dart` (items-only PDF requests,
  immediate save before stream close, max 3 parallel, 429 drop/Retry-After,
  fatal auth one request, broken stream and truncated stream preserve complete
  questions and resume remaining items, stop/resume persisted allocation with
  no duplicates), plus order-dependent shuffler test.
- Commits: `aafe719dc5845e46895f137879856db6589fdaf8`,
  `285b4d8dadbc5deeb14aa444cf41805ddd52d232`,
  `ead40774a184151baf44b1370ffa6941e1100ed0`.
- Verify Tests run `52973061221` on `ead4077`: **success**.

## Part D — Phase 5 verification

- Added:
  - `lib/domain/services/question_verifier.dart`: independent verifier prompt
    and schema (question, options, source item only — marked answer and
    explanation excluded), strict parser, decision rules for accepted /
    mismatch / ambiguous / unsupported.
  - `lib/domain/entities/generation_draft.dart`,
    `lib/data/services/generation_draft_store.dart`: file-backed pending
    drafts (`checking`) keyed by operation; never inserted into bank/exams/
    review until accepted; survive restart.
  - `lib/data/services/ai_generation_service.dart`: accurate mode creates
    checking drafts, verifies per batch of up to 20 questions, accepts only
    supported/unambiguous/matching answers, regenerates failed items once via
    streaming, verifies again, then drops and records reason
    (`mismatch`/`ambiguous`/`unsupported`/`verifierFailure`); pending drafts
    are verified/saved on resume. Fast mode skips model verification.
    `_verifyCandidates` records real verifier request/token metrics. Local
    checks (schema/options/answer/itemId/page/dedupe/shuffle) run before drafts.
  - Progress screen shows `N drafts checking` (`generation-drafts-checking`) and
    localized rejection reason labels.
- **Code execution:** not enabled. Official Gemini docs confirm code execution
  as a tool, but do not confirm that `codeExecution` can be combined with
  `responseJsonSchema`/structured output in this app's `generateContent`
  profile; per the requirement it was only to be used after confirming it works
  with structured output. Calculations verification therefore remains an
  explicit documented limitation, not silently claimed.
- Tests added: `test/unit/question_verifier_test.dart`,
  `test/integration/verification_pipeline_test.dart` (mismatch, ambiguous,
  unsupported, verifier failure, regenerate-once then accept/drop, restart with
  pending checking drafts and resume), and widget test for checking-drafts
  display.
- Commits: `242d60aa2f4fc5185fec21c7b9ec93d0b3047bf6`,
  `98137857aeaee8ac344c289292d74f78754a1f9f`,
  `c241902b93b1ade0de72973873c6be03049f1dd4`,
  `8e948053a0cc7937fa93aabc833e52226217edd0`,
  `62409753aec10184d3b9c0a7e4629e2ce1c535fd`,
  `ae38ffc1f377ae386f7c21bd1bf69d50c30b3b28`,
  `994b97acfb678c101406864618852790df0e4df3`.
- Verify Tests run `52982412280` on `994b97a`: **success**.

## Part E — Phase 6 measurement and cleanup

- `lib/features/ai_generation/ai_generation_screen.dart`: generation mode
  selector — **Accurate (default)**, Fast, and **Legacy batch (comparison)**;
  selected mode is sent as `pipelineMode`; old batch path remains selectable.
- `lib/features/ai_generation/generation_progress_screen.dart`: shows pipeline
  mode, time to first question, total time, request/token counts, total
  rejected count and localized rejection reasons; completed operations expose
  **Export 30-question sample** (`generation-export-sample`) via clipboard and
  file save location.
- `lib/domain/services/review_sample_exporter.dart`: pure exporter capped at
  30 questions with `externalId` traceability, options, answer, explanation,
  objective.
- Localized all new strings in `app_en.arb` / `app_ar.arb`; regenerated
  `app_localizations.dart` with `node tool/gen_l10n.mjs`.
- Docs updated: `docs/ai-generation.md`, `docs/ai-integration.md`,
  `docs/DECISIONS.md`, `TASKS.md`, `ERRORS.md`, `docs/agent-report.md`.
- **Mocked timings:** automated tests use mocked HTTP/stream responses and do
  not represent real Gemini performance. The owner must run a real comparison
  on the phone with their own key; the app records real wall-clock timings and
  token usage only from actual requests.
- Tests added: `test/unit/review_sample_exporter_test.dart`; updated
  `test/widget/ai_generation_widget_test.dart` for mode selector, rejected
  count, mode label and export action.
- Commit: `030107ae1ed929708e563dbd553c8accdf0cd3ee`.
- Verify Tests run `52983778076` on `030107a`: **success**.

## Part F — Final signed test APK

- Build & Release workflow_dispatch run `52985595266` on latest `main` commit
  `9bb86901d6348cef77b384f0ac39131560924648`: **success** (no tag, no GitHub
  Release).
- Artifact: **`khiarati-v1.0.3`** (artifact id `18338733550`), containing
  `khiarati-v1.0.3.apk` (80,529,609 bytes). SHA-256 of the APK:
  `080728ce62f964be114071bf4580ae1c74e1280e994d636c221647c96f5ea32b`.
  The workflow verified the downloaded artifact matches the verified APK.
- APK details: universal APK, ABIs `arm64-v8a`, `armeabi-v7a`, `x86_64`;
  package `com.aljerk.khiarati`, `versionName='1.0.3'`, `versionCode='3004'`;
  ZIP/manifest/DEX/alignment/checksum/signature checks all passed.
- Signing: V2 signer certificate SHA-256
  `087c8285f082f8f06541f25d7577ac6dc367580428f34442014de1e1a06a1f86`,
  identical to the owner's current APK from run `52734180590`.
- **Install over current app:** yes — expected to install over the existing
  app without uninstalling or losing data, because package name
  (`com.aljerk.khiarati`), release signing certificate, and version code
  (`3004`) are identical to the current APK (Android permits update/reinstall
  when the package and signing key match and version code is not a downgrade;
  it is not a version-code increase, so the installer may show an update/
  reinstall prompt). Physical installation was not run here (Termux has no
  Android build/adb environment); this is a signature/manifest comparison, not
  a device test.
- This report-only commit follows the APK build commit; it changes no app code,
  so the artifact above is the build of the latest code and docs at build time.

## What was not tested, and why

- **No local Flutter/Java/Gradle or device verification** — Termux has only
  standalone Dart 3.14.3; all Flutter format/l10n/analyze/test checks ran in
  GitHub Actions (`Verify Tests`).
- **Live Gemini API calls** — not made; all generation/verification/streaming
  tests use mocked HTTP/SSE clients, so real model latency, token counts,
  quality, rate-limit behavior and PDF visual reading are unverified. The
  owner's on-phone key comparison is the real validation.
- **Code-execution calculation verification** — not enabled; official docs did
  not confirm compatibility with structured output in this generateContent
  profile.
- **Physical Android install/visual check** — not performed; E-014 remains.
- **Non-MCQ manual JSON import** — still intentionally disabled with a
  localized notice pending the Step 0 owner decision on a typed format.
- **Build & Release final APK** — pending Part F; no tag/release was created.

## Risks and owner decisions

1. **Temporary progress metrics:** keep or hide the "Generation metrics
   (testing)" card on the progress screen? It is currently kept (plus new
   rejected count/export) so the owner can compare Accurate, Fast and Legacy
   batch on the phone; hiding it is a one-line UI change if preferred.
2. **Code-execution calculations:** currently not enabled because structured
   output compatibility was not confirmed; owner decision if a separate
   non-structured verification path is acceptable.
3. **Live comparison:** owner should run Accurate, Fast and Legacy batch with
   their own key on the phone, compare time-to-first-question, total time,
   tokens, rejected counts and exported 30-question samples. Mocked timings are
   not performance evidence.
4. **PDF knowledge-map quotes:** model-produced quotes are not independent
   proof; Phase 5 verification is the substantive check. Legacy batch PDF
   Definitions/terminology use map quotes too.
5. **Draft/verification scope:** accurate verification sends question/options/
   source item without marked answer/explanation; regenerates once and drops
   with a recorded reason. Answer-based/flashcard verification uses the same
   verifier prompt (answer text compared; options may be empty).
6. **APK install over current app:** final APK uses package
   `com.aljerk.khiarati`, version `1.0.3+3004` (same version code as the
   owner's current APK from run `52734180590`) and the same release signing
   key; it should install over the current app without uninstalling (preserving
   data), subject to Android's same-version/same-signature replacement rules.
   No uninstall or data wipe is needed. Confirm on the phone.

## Official Gemini API references checked

- Generate content / streaming method and response fields:
  <https://ai.google.dev/api/generate-content>
- Structured output (`responseMimeType` / `responseJsonSchema`):
  <https://ai.google.dev/gemini-api/docs/structured-output>
- Streaming responses and SSE (`alt=sse` REST example):
  <https://ai.google.dev/gemini-api/docs/text-generation#streaming-responses>
- Code execution tool (not enabled for calculations):
  <https://ai.google.dev/gemini-api/docs/code-execution>
