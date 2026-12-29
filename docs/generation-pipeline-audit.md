# TASK 13 — Generation Pipeline Audit and Baseline

Audit date: 2026-12-29. This is an audit-only document; no source, schema,
database, prompt, UI or configuration behavior was changed by TASK 13.

> **Generation v2 Phase 1 correction (D8):** The audit's PDF observations must
> not be read as an environment-only limitation. Sending extractor text instead
> of the PDF was a code defect (D1), now fixed by native `inlineData`/`fileUri`
> PDF attachment. The hand-written extractor was tested only against simplified
> PDFs; the TASK 17 numbers are mocked scheduling measurements, not real Gemini
> performance. See `ERRORS.md` E-013/E-015–E-021.

## Scope and call-flow map

1. **Source selection / request** — `AiGenerationScreen` builds
   `AiGenerationRequest` and calls `AiGenerationService.prepare`.
2. **Preparation** — `AiGenerationService.prepare` validates count/source/
   language, creates or reuses `StudyMaterial`/`QuestionBank`, stores PDF bytes
   under `ai_sources`, and persists an `AiGenerationOperation`.
3. **Run orchestration** — `AiGenerationService.run`:
   - stages `receivingContent` / `preparingText`;
   - reads PDF bytes or splits text with `TextChunker`;
   - stages `analyzingContent` / `identifyingInformation`;
   - loads existing material questions/cards for duplicate prevention;
   - single-page text path: `while` batch loop calling
     `AiService.generateQuestionsDetailed` with
     `AiPromptEngine.buildRequest` / `buildFlashcardRequest`;
   - multi-page/PDF path (TASK 11): `SourcePageExtractor.extract` →
     `PageByPageProcessor.process` → per-page AI requests → parser →
     `QuestionDeduplicator` → transactional save via `_saveBatch` /
     `_saveFlashcardBatch` → operation persistence and `onUpdate`.
4. **AI transport** — `AiService.generateQuestionsDetailed` →
   `AiService._send` → direct HTTPS `generateContent` with
   `responseMimeType: application/json` and `responseJsonSchema`; retry/backoff
   and fallback model handling are inside `AiService`.
5. **Validation** — `AiGeneratedQuestionsParser.parse` / `parseFlashcards`
   validates schema, required fields, MCQ four-option/single-answer/length
   balance, fill-in-the-blank marker, definitions term/source presence,
   understanding explanation, English terminology literal source substring, and
   flashcard learning objective. `QuestionDeduplicator` filters cross-batch,
   cross-page and material-wide duplicates.
6. **Persistence and progress** — `_saveBatch` / `_saveFlashcardBatch` write in a
   transaction and touch bank/material timestamps;
   `AiGenerationOperationRepository.update` persists real counts/stages;
   `GenerationProgressScreen` reads persisted operation state and `onUpdate`.
7. **Recovery** — failed/paused operations can be resumed via
   `AiGenerationService.resume`; saved questions are kept and dedupe prevents
   re-saving. Page states are retained in `_pageStates` in memory for the same
   service instance (persistent page storage is TASK 14).

## Baseline observations (measured vs unavailable)

- **Available:** deterministic unit/integration verification through GitHub
  Actions `Verify Tests`; last baseline before TASK 14 is run `52459100064`
  (format, analyze, and 522 tests passed).
- **Not measured in the offline Termux environment:** live Gemini end-to-end
  latency, token usage, API quota/rate-limit behavior, real device memory and
  database I/O cost, OCR quality, and physical Android runtime timing. No
  metrics are invented here; TASK 17 will report reproducible mocked/available
  measurements and state unavailable live metrics explicitly.

## Evidence-based bottlenecks and gaps

1. **Repeated PDF extraction on resume:** PDF bytes are read/extracted per run;
   page extraction results are not persisted across service instances or app
   restarts. This is the primary TASK 14 target.
2. **No persistent page table:** page number/status/skip/failure/reference are
   currently in memory (`_pageStates`) or inside question external IDs
   (`-p<page>-`); TASK 14 must add persistent page storage and migration.
3. **Per-page requests are serial:** the TASK 11 page path issues one bounded
   batch per page at a time. TASK 15 can introduce conservative configurable
   concurrency (2–3) with page-boundary preservation and rate-limit awareness.
4. **Prompt/settings construction:** shared templates/settings are centralized
   in `PromptTemplateLibrary`; no duplicate prompt definitions were found.
   Bounded source context is already passed per batch/page; no token trimming
   beyond source chunking was measured.
5. **Retry behavior:** `AiService` has bounded retry/backoff for transient
   network/5xx and honors `Retry-After` for 429; permanent schema/content
   failures are handled by parser failure paths rather than endless retries.
   Page-level retry of failed pages is available in `PageByPageProcessor` but
   service-level selective retry still needs persistent page state.
6. **Progress truthfulness:** operation counts/stages come from real events;
   page counts are not yet surfaced in the persisted operation/UI until
   TASK 14/16.
7. **Deterministic vs semantic validation:** schema/structure/count/duplicate/
   literal terminology checks are deterministic; semantic source support,
   distractor plausibility and subtle ambiguity remain model-dependent and are
   not claimed to be proven by string matching.
8. **SQLite persistence:** each accepted batch is saved in its own transaction;
   large material-wide duplicate loading (`_materialQuestions` / flashcards) is
   serial and could grow with bank size; TASK 15/16 should measure/limit where
   safe without weakening history preservation.

## Prioritized plan for TASK 14–17

- **TASK 14:** persist source fingerprint, extraction version, page count,
  per-page text/status/reference/error and timestamps; add forward-only additive
  migration; make preprocessing idempotent; connect generation to persisted
  pages and support selective failed-page retry/resume.
- **TASK 15:** reuse persisted pages, avoid repeated extraction, keep bounded
  page batches, add conservative configurable page concurrency and safe
  deterministic caching keys, benchmark equivalent mocked runs.
- **TASK 16:** strengthen deterministic validation, bounded transient retries,
  truthful page/batch/generated progress fields, cancellation/resume and
  progressive persistence without weakening rules.
- **TASK 17:** run final mocked/reproducible benchmarks and full CI regression
  verification; report actual metrics and all unavailable live/device metrics.
