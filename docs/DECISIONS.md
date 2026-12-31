# Implementation Decisions Log

Short chronological decisions made while executing TASK_00–TASK_12. Durable UX
rationale is in `docs/UX_DECISIONS.md`.

- **2026-12-30 / TASK_00** — Audited repository at `main` commit
  `3c7fa2adac12991f52a8db4e6913a12219781753`, clean tree. Confirmed Flutter is
  unavailable locally and that this prompt forbids pushing without explicit
  authorization, so changes stay uncommitted on `main`; CI verification cannot
  be triggered from this session (E-023).
- **TASK_00** — Preserve the existing 18 historical tasks in `TASKS.md`; add a
  separate “UI/UX Reorganization (TASK_00–TASK_12)” section and new `tasks/`
  directory instead of renumbering old tasks.
- **TASK_00** — No database schema change/migration. Active unreviewed mistakes
  are derived from existing `question_stats.consecutive_incorrect > 0`; bank
  overviews may add a computed non-persisted count via SQL context.
- **TASK_00** — No new dependencies (no Material 3, no router changes, no
  state-management changes). Reuse `go_router`, Riverpod 2, existing widgets,
  ARB localization and `PromptTemplateLibrary`.
- **TASK_00** — Mistake percentage ambiguity resolved as active unreviewed
  mistakes ÷ total active questions in the bank; documented in
  `docs/UX_DECISIONS.md`; progress bar green completed/red remaining without
  numerical progress percentage.
- **TASK_03** — `outputLanguage` accepts `source` in addition to `ar`/`en`;
  internal/external prompt settings add explicit preserve-source/no-translation/
  bilingual-term/no-invented-translation rules while explicit ar/en remain
  translation-capable.
- **TASK_05** — Manual import destination creates/reuses a bank inside
  `ImportService.commit` using new optional `materialId`, `questionType` and
  `resourceKind` parameters, so transaction rollback cannot leave an empty bank.
- **TASK_08** — Statistics does not fabricate study hours or ordinary session
  counts not stored by the existing schema (E-025); real today attempts,
  correct/incorrect today, completed exams and existing metrics are shown.
- **TASK_12** — Local verification performed: `node tool/gen_l10n.mjs`,
  `dart format` on hand-written trees, pure-Dart `dart analyze` for changed
  domain files and l10n key existence check. Flutter tests/analyze/APK and CI
  remain unverified until authorized push or Flutter environment (E-023).
- **Review 2026-12-31 — bank routing** — Added
  `lib/features/question_banks/bank_routing.dart` and applied it consistently;
  restored `AnswerBankScreen` for answer-based banks and `FlashcardsScreen` for
  flashcard collections instead of routing every bank to BankStudy (E-026).
- **Review 2026-12-31 — language rules** — Same-as-source prompt rules are
  content-type aware (terminology exception), parser rejects mixed/Arabic/
  sentence answers, and bank metadata language is normalized via
  `OutputLanguage` while operation/prompt keeps `source` (E-027). Missing
  evidence (including native PDFs without extracted text) stores `unknown`,
  never English, and the prompt tells the model to follow the attached source
  language; bank transfer accepts `unknown` additively.
- **Review 2026-12-31 — unfinished work** — Added `UnfinishedWorkScreen` and a
  compact Home count card to preserve access to all unfinished banks and AI
  operations (E-028).
- **Review 2026-12-31 — source management** — Workspace/subject refresh now
  invalidates source caches and stale legacy source fallback was removed;
  source CRUD widget tests added (E-029).
- **Review 2026-12-31 — import integrity** — `ImportService` requires explicit
  type for material-scoped new banks, validates `resourceKind` and rejects
  non-MCQ/flashcard/mismatched destinations; manual non-MCQ prompts show a
  clear notice and cannot import; BankStudy only exposes KQ2 import for MCQ
  question banks (E-030).
- **Review 2026-12-31 — statistics** — Added exact `completedExams` count to
  `StatisticsSnapshot` via scoped SQL instead of using the capped recent-exam
  list (E-031).


- **2026-12-31 — Study fixes (Part A):** all question types participate in
  `QuestionSelector`; answer-based banks use `AnswerPracticeScreen` for all
  study modes, MCQ/True-False use the option player; overall progress summary
  added to Materials and material banks list (SubjectView already had one);
  terminology terms may contain internal periods such as `E. coli` while
  trailing periods/sentences remain rejected.
- **2026-12-31 — Knowledge map (Phase 3):** knowledge maps are file-cached by
  owner + source fingerprint + `knowledge-map-v1` + model; PDFs always sent as
  the file itself; partial maps resume; quotes feed `sourceQuotes` and the
  native-PDF validation exemption was removed.
- **2026-12-31 — Streaming pipeline (Phase 4):** allocation is persisted per
  operation; 10 items/request, max 3 parallel; HTTP 429 drops to 1 and honors
  Retry-After; `streamGenerateContent?alt=sse` with a safe incremental JSON
  parser; generation requests carry only assigned items; itemId/page traceability
  is stored in the stable external id.
- **2026-12-31 — Verification (Phase 5):** Accurate is the UI default with
  independent model checks and file-backed `checking` drafts; Fast skips model
  verification; legacy batch path remains selectable for phone comparison;
  code-execution calculation verification is not enabled because structured
  output compatibility was not confirmed in official docs.
- **2026-12-31 — Measurement (Phase 6):** progress shows real metrics and total
  rejected count, offers a 30-question sample export; temporary metrics remain
  visible pending the owner's keep/hide decision; mocked test timings are never
  reported as real performance.
