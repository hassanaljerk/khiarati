# AI question generation (dedicated flow)

This document describes the dedicated AI question generation feature added on
the existing Khiarati Flutter app (`redesign-ui`). The legacy PDF-to-lecture
review flow remains available, and nothing from the existing library/study
functionality was removed.

## 1. Architecture: direct Flutter → Gemini (no proxy)

- There is **no intermediate Gemini server/proxy/backend** in this repository or
  in the request path. The app calls `generativelanguage.googleapis.com`
  directly from `AiService` (`lib/data/services/ai_service.dart`) with the
  student's own key stored only in `flutter_secure_storage` and sent in the
  `x-goog-api-key` header. No proxy endpoints, forwarding services, proxy
  configuration or proxy-only dependencies exist to remove; the direct flow is
  the only flow and is preserved.
- No Supabase or authentication code exists in this repository; none was
  modified.
- Security disclosure: a key held by a distributed client app cannot be
  guaranteed secret. The key is per-device, never embedded in the APK/Git,
  never stored in SQLite/preferences/backups, never put in URLs and is redacted
  from error details. Students should restrict their key in Google Cloud/AI
  Studio where possible.

## 2. Material → bank → questions hierarchy (schema v7)

- New `materials` table is the highest organizational level. Each bank has
  `material_id` and `question_type`; each bank holds one question type only.
- Migration v6 → v7 is additive: every existing bank becomes its own material
  with its existing title (legacy flat behavior preserved), and every existing
  question, option, stat, attempt, note, bookmark, term, flashcard, exam and
  lecture remains untouched.
- New question columns store generated answer-based content:
  `answer_text`, `accepted_answers`, `learning_objective`, `source_language`,
  `target_language` and `dedupe_key` (unique per bank where non-empty).
- Manual creation now flows through Materials → single-type banks. Imported
  and legacy-created banks automatically receive a material with the same title.
- UI: Materials screen (shell tab) → material banks screen (create/rename/delete
  single-type banks) → existing bank study screen (chapters, lectures, groups,
  tools, progress).

## 3. Dedicated AI generation screen

Route `/ai-generate`, also reachable from the Home **AI question generation**
button. The student chooses:

- material (existing or new);
- one of seven question types (Multiple Choice, True or False, Fill in the
  Blanks, Open-ended Question and Answer, English Terminology Extraction,
  Definitions and Terminology, Understanding and Analysis), plus Flashcards as
  the eighth prompt-library content type;
- a custom numeric question count (`1..500`, with quick shortcuts 10/20/30/50/
  100 — the numeric field is primary);
- difficulty (Easy / Medium / Hard);
- output language (`ar` / `en`), plus source/target language context for the
  terminology-extraction content type (the specialized terminology prompt
  always extracts English terms literally present in an Arabic source);
- study content: PDF (max 10 MB raw) or pasted text, and a lecture/exercise
  title;
- a settings summary before starting.

There are no word-count/answer-length/explanation-length controls.

Starting validates the source/key, prepares a durable operation and creates or
reuses the appropriate single-type bank under the material automatically
(then opens the progress screen). The old review-before-save PDF lecture flow
is untouched.

## 4. Central prompt library

`lib/domain/services/prompt_templates.dart` (`PromptTemplateLibrary`) is the
single source of truth for every AI prompt:

- shared global academic and validation instructions;
- eight specialized modules: Multiple Choice, True/False, Fill in the Blank,
  Open-ended Questions and Answers, English Terminology Extraction, Definitions,
  Understanding and Analysis, and Flashcards;
- type-specific validation requirements and JSON examples;
- dynamic injection of type, requested count/batch settings, output language,
  difficulty, lecture title, source content requirements/source text, and
  previously tested items;
- actual type-specific JSON output contracts and Gemini `responseJsonSchema`
  definitions (MCQ external copy uses the importable KQ2 contract; other
  content types use their actual parser contracts).

`AiPromptEngine` is the internal Gemini facade over this library, and
`PromptScreen` builds its copyable prompt dynamically from the same library.
`QuestionPrompt` and `LectureGenerationPrompt` also delegate to the library so
no duplicate prompt definitions exist. English Terminology Extraction extracts
only English terms literally present in the original Arabic source, never
translates or invents terms, preserves exact spelling and complete multi-word
terms, and verifies every term against the source.

All internal prompts are English; questions/answers follow the selected output
language.

## 4.1 Page-by-page source preprocessing and persistence (TASK 11/14)

- `SourcePageExtractor` splits form-feed text sources into ordered pages and
  performs best-effort pure-Dart PDF page/text extraction. PDF pages with no
  extractable text are recorded as failed with an OCR-required reason; they are
  never silently skipped or filled with invented content.
- `PageByPageProcessor` processes pages independently in order, records
  blank-page skips and extraction failures, preserves page references, filters
  cross-page duplicates, and supports cancellation, resume and failed-page retry.
- `PersistedPageStore` stores page extraction and per-page states under the
  app database directory (`ai_pages/`) keyed by owner/material, stable source
  fingerprint and extraction version. Unchanged sources reuse persisted pages;
  changed content or extraction versions reprocess safely; duplicate jobs are
  guarded. This is file-backed additive storage, so no database schema migration
  was needed and existing data/history are untouched.

## 5. Full-screen progress (real events only)

Route `/ai-progress/:operationId`. Shows the seven real stages (receiving
content, extracting/preparing text, analyzing content, identifying important
information, generating questions, validating questions and answers, saving the
bank), each as completed/active/pending/failed, plus actual elapsed time,
requested count, generated count, completed batches, rejected duplicates and
the configured Gemini model name.

- No fake timers advance stages. A one-second timer only refreshes elapsed time.
- Operation state/counts/stages are persisted to `ai_generation_operations`
  after real events. Long operations use a 120-second per-request timeout in
  `AiService`, batch generation (20 per request by default), incremental
  transactional saving after every accepted batch, single retry of transient
  network/5xx failures, and a failed terminal state with a meaningful code.
- Duplicate request prevention: an active running operation for the same
  material + type refuses a second start; the unfinished-operations card on the
  generation screen offers **Resume**.
- Failure recovery/restoration: unfinished/failed operations are listed from
  SQLite; the source text (or copied PDF file path) and settings are retained;
  **Retry / resume** continues from the already-saved question count without
  deleting saved work. Stale running operations are marked interrupted.

## 6. Validation and duplicate prevention

- `lib/domain/services/ai_generated_questions_parser.dart` validates each batch
  independently of the model prompt: question text and answer presence, MCQ
  exactly four non-empty option strings (malformed entries are never silently
  dropped), no exact or normalized duplicate options, no ambiguous all/none
  options, a single exact correct option match, a non-empty MCQ explanation,
  True/False classification, accepted answers, and strict MCQ option length
  consistency (character and word spread limits) so answers cannot be guessed
  by length. The MCQ Gemini response schema also requires the explanation and
  exactly four options. Semantic source grounding and subtle distractor quality
  remain model-dependent checks guided by the shared prompt; deterministic
  validation does not claim to prove semantic correctness.
- `lib/domain/services/question_deduplicator.dart` normalizes text (case,
  punctuation, Arabic diacritics/tatweel, alef/ya/ta-marbuta variants) and
  rejects duplicates by exact normalized question/answer, near wording with the
  same answer, equivalent learning objective with related wording, or very high
  token similarity.
- Candidates are compared within the batch, across accepted batches, across all
  banks of the same material, and across previous sessions (all existing
  questions under the material are loaded). Rejected duplicates never count
  toward the requested total; extra batches are requested for replacements, and
  the prompt lists tested objectives so new material is prioritized.
- If the source cannot support the requested number of unique questions, the
  operation completes with the real generated count and the UI reports the
  limitation; the requested count is never silently lowered. For MCQ, an
  explicit empty questions array from the model marks the source as exhausted
  and preserves already-saved partial results; malformed responses with no
  saved progress still fail safely. Other content types keep their existing
  generation behavior.
- Server-side/application-side enforcement is backed by a per-bank unique
  `dedupe_key` partial index and transactional batch inserts. Existing questions
  and student progress are never modified or deleted.

## 7. Test coverage

Unit tests: prompt library and engine (shared global prompt, all eight
content-type modules, mandatory terminology and MCQ rules, dynamic settings,
examples, all three difficulty levels, both languages, schemas), type
parser/validator (all seven stored types, four-option/length/answer rules,
invalid JSON), deduplicator (normalization, semantic/objective detection,
cross-record filtering).

Integration tests with real SQLite and mocked direct Gemini HTTP: auto-created
material/bank, same-type reuse vs different-type bank, active-operation refusal,
batching (25 questions → 20 + 5), incremental saving, duplicates within/across
sessions and across banks under the same material, all seven types stored,
failed batch preservation and resume without duplicates, network timeout
terminal failure.

Widget tests: generation screen controls/summary/no word-count fields; progress
screen real persisted counts, model, stages and elapsed time.

## 8. Known limitations

- The answer-based question types (fill in the blanks, Q&A, English terminology
  extraction, definitions, understanding/analysis) are generated, validated and
  stored under their single-type banks and now use `AnswerPracticeScreen` for
  all study modes; MCQ/True-False use the option player. (Part A, 2026-12-31.)
- Existing legacy banks that contained mixed question types before v7 are kept
  intact for history preservation; the one-type rule is enforced for new banks
  and AI generation.
- Semantic duplicate detection is deterministic lexical/objective similarity
  (no external embedding service, consistent with the offline-first direct
  client architecture); borderline paraphrases may require the model's next
  replacement batch.
- Live Gemini calls were not verified here (no valid key in the authoring
  environment); verification uses mocked direct-HTTP tests plus the existing
  user-facing key/model checks in Settings.

## 9. Phases 3–6 (2026-12-31): knowledge map, streaming, verification, comparison

### Phase 3 — knowledge map

- `KnowledgeMapService` extracts one structured JSON map
  (`totalPages`, `pages[page,status,reason,items[id,kind,statement,quote,importance]]`)
  for PDFs and text sources. PDFs are always sent as the PDF itself
  (`inlineData` or `fileUri`), never as `SourcePageExtractor` text.
- Every page is listed; blank/unreadable/failed pages require a reason and
  empty items. Long documents are read in page ranges against the same file;
  truncated/invalid range responses are retried with smaller ranges; missing or
  duplicate pages fail with the real error.
- Maps are cached in files keyed by owner + source fingerprint + extraction
  prompt version (`knowledge-map-v1`) + model. The cache is reused across
  question types; changed source/prompt/model invalidates it. Partial maps
  allow stop/resume during extraction.
- Quotes feed `AiGenerationRequest.sourceQuotes`; the temporary native-PDF
  validation exemption was removed. PDF Definitions and English terminology
  now validate against map quotes. Model-produced quotes are not independent
  proof — Phase 5 verification is the substantive check.
- Progress shows total/completed/skipped/failed pages; extraction failure stops
  with a real coded error and never silently falls back.

### Phase 4 — allocation and streaming generation

- `GenerationAllocator` allocates items before generation: one item from every
  page first, then remaining items by importance, without reuse. The plan is
  persisted per operation (`GenerationPlanStore`) so resume keeps the exact
  allocation instead of recalculating quotas.
- Requests contain only assigned knowledge items (never the whole source/PDF)
  with 10 items per request (`AppConstants.aiPipelineBatchSize`) and at most 3
  parallel requests. HTTP 429 drops concurrency to 1 and honors Retry-After;
  fatal auth/quota/request errors stop further work.
- Generation uses `streamGenerateContent?alt=sse`; a safe incremental JSON
  parser emits each complete object immediately so locally valid questions are
  saved/shown as they complete (Fast mode) or become checking drafts (Accurate
  mode). Broken/truncated streams keep already-complete items and can resume.
- Each item produces at most one question/card with `itemId` and page
  traceability, one clear idea, understandable without the source, one correct
  answer, similar realistic distractors, and an explanation covering why the
  answer is right and why the strongest distractor is wrong. Insufficient
  items are omitted and reported, never filled.
- MCQ options are shuffled with `OptionShuffler`; order-dependent options are
  never reordered. Metrics (time to first question, total time, requests,
  tokens, rejected reasons) are updated from real events, including parallel
  requests.

### Phase 5 — verification and drafts

- Local checks validate schema, four distinct options, answer among options,
  known `itemId`, page match, duplicates and shuffle safety before acceptance.
- Accurate mode (default in UI) sends a separate verifier request per 10–20
  questions with only question, options and source item — no marked answer or
  explanation. It accepts only a matching, source-supported, unambiguous answer;
  otherwise regenerates once, then drops and records the reason
  (`mismatch`, `ambiguous`, `unsupported`, `verifierFailure`).
- Locally valid candidates awaiting verification live only in the file draft
  store as `checking`; they never enter the bank, exams or review until
  accepted. Drafts survive restart and resume verifies/saves them. Progress
  shows `N drafts checking`.
- Fast mode uses local checks only. Accurate/Fast/Legacy batch are selectable
  in the generation screen; the legacy batch path remains available for phone
  comparison.
- **Calculations:** Gemini code execution is not enabled. Official docs confirm
  the code-execution tool but do not confirm combining it with structured
  output (`responseJsonSchema`) in this generateContent profile; calculations
  verification remains a documented limitation.

### Phase 6 — measurement and export

- Progress screen shows mode, time to first question, total time, requests,
  tokens, total rejected count and localized rejection reasons.
- Completed operations offer **Export 30-question sample** (clipboard + file
  save) with source external ids, options, answers, explanations and objectives.
- Automated timings are mocked and are not real performance evidence. Use the
  owner's own key on the phone for a real comparison. Whether to keep or hide
  the temporary metrics card is an open owner decision (currently kept).

### Official API references

- <https://ai.google.dev/api/generate-content>
- <https://ai.google.dev/gemini-api/docs/structured-output>
- <https://ai.google.dev/gemini-api/docs/text-generation#streaming-responses>
- <https://ai.google.dev/gemini-api/docs/code-execution>
