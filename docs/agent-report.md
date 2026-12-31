# Generation Pipeline Phases 3–6 — Step 0 Closure Report

Date: 2026-12-31

This report covers **Step 0 only** (closing the local UI/UX work and required
pre-Phase-3 corrections). Generation pipeline Phases 3–6 have **not** started;
waiting for the owner's `continue`.

## 1. Phase done and what changed

### Step 0.1–0.2 — Local work committed, pushed, and verified

- Base before Step 0: `main` at `3c7fa2adac12991f52a8db4e6913a12219781753`.
- Committed and pushed only source, test and documentation changes; no keys,
  APKs, build folders or temporary files were committed. The existing local
  artifact `ui_changes.diff` was intentionally left untracked.
- Commit sequence:
  - `73ad12e9f3568d7c22ba409b9bb44f79bf778630` — UI/UX reorganization and
    independent-review fixes (TASK_00–TASK_12 plus E-026–E-032 work).
  - `5bd21a7a1dbe739e57fcf045c15b741ba78a4103` — analyzer fixes from CI
    E-033 (`unfinished_work_screen.dart`, `bank_study_screen.dart`,
    `output_language_prompt_test.dart`).
  - `dd4da915b2f6e6e5f3ae23ab95118c01cd9741ea` — widget-test synchronization
    fixes from CI E-034 (`source_management_test.dart`,
    `bank_routing_test.dart`, `home_unfinished_banks_test.dart`).
  - `70263c3cdc687eaba15a5d7fcce1c4ccda17b0e6` — mapped
    `resource_kind` into `BankOverview` in `bank_repository.dart` (production
    bug found by routing tests), plus Home summary/source-dialog test waits
    (E-035).
  - `147974713f168568a3b7d3dc1be70ecf6c30bd07` — injected a static
    in-memory `AiGenerationOperationRepository` in the Home widget test to
    avoid real sidecar file I/O inside fake-async `testWidgets` (E-036).

### Step 0.3 — Missing PDF language metadata now stays `unknown`

Changed files:

- `lib/domain/services/output_language.dart`
  - Added `OutputLanguage.unknown = 'unknown'` and
    `supportedBankLanguages` (`ar`, `en`, `mixed`, `unknown`).
  - `bankLanguageFor` now returns `unknown` when there is no reliable local
    script evidence (including native PDFs passed with empty `sourceText`), and
    never coerces missing evidence to English. Explicit `ar`/`en` choices are
    preserved; local Arabic/Latin text still resolves to `ar`/`en`/`mixed`.
- `lib/domain/services/prompt_templates.dart`
  - Same-as-source prompts (internal/external, terminology and ordinary types,
    including flashcards) now explicitly tell the model that source-language
    metadata may be unknown for native PDFs and to detect and follow the
    attached source language instead of defaulting to English. Terminology
    still requires the exact copied English term as `correct_answer`.
- `lib/data/services/bank_transfer_service.dart`
  - Bank export/import validation accepts `unknown` additively; existing
    `ar`/`en`/`mixed` documents remain valid. (The existing
    `AiGenerationService.prepare` call already passes empty `sourceText` for
    PDFs, so new PDF-source banks now persist `unknown` while the operation and
    prompt retain `source`.)
- `docs/UX_DECISIONS.md`, `docs/DECISIONS.md`, `ERRORS.md` updated to describe
  the `unknown` rule instead of the previous English fallback.

Tests added/updated:

- `test/unit/output_language_test.dart` — empty/evidence-free source resolves
  to `unknown`, not `en`.
- `test/unit/output_language_prompt_test.dart` — PDF/unknown metadata prompts
  across multiple choice, English terminology and flashcards tell the model to
  follow the source language and never default to English.
- `test/integration/ai_generation_service_test.dart` — Arabic PDF source (real
  inline PDF upload path with mocked Gemini response) keeps
  `outputLanguage: 'source'`, persists `bank.language == 'unknown'` (asserted
  not `'en'`), sends the follow-source instruction, and saves the generated
  question.
- `test/integration/json_management_test.dart` — an `unknown`-language bank
  exports and previews validly.

### Step 0.4 — Manual non-MCQ import report (not implemented)

Current behavior is unchanged: the manual JSON screen shows real prompts for
all eight types, but validation/import is disabled for non-MCQ types with a
localized notice because the existing importer only supports KQ2 and legacy
`KHIARATI_MCQ_V1` multiple-choice payloads. No schema or importer change was
made. The owner decision proposal is in section 4 below.

### Step 0.5 — Bank routing capability tests and bug fix

Changed files:

- `test/widget/bank_routing_test.dart`
  - Seeds a question for every one of the eight `AiQuestionType` values and
    opens each bank from Workspace, asserting the destination screen exposes
    its applicable capabilities:
    - MCQ → `BankStudyScreen`: Start studying, Browse all questions, Import
      questions.
    - True/False → `BankStudyScreen`: Browse all questions, True / False tool,
      no MCQ-only Import questions; separate test opens the True / False tool
      and verifies its manager (`True / False questions`) and Add question
      control.
    - Six answer-based types → `AnswerBankScreen`: Practice answers, Add
      question, Edit question action, and the stored question text.
    - Flashcards → `FlashcardsScreen` with Manage cards → opens
      `FlashcardManagerScreen` (card management); tested from both Workspace
      and Subjects → Flashcards.
  - Existing mapping test still checks every type’s destination class.
- `lib/data/repositories/bank_repository.dart`
  - Fixed `overviews()` to pass the selected `resource_kind` column into
    `BankOverview`; previously flashcards were misreported as ordinary
    question banks, hiding them from Workspace and Subjects → Flashcards.
  - Covered by the routing tests and verified green in CI.

### Documentation and CI tracking

- `ERRORS.md`: E-026–E-032 closed with green run evidence; E-033–E-036 added
  and resolved; E-023 updated; E-014/E-024/E-025 remain documented.
- `docs/TASK_STATUS.md`, `docs/FINAL_ERROR_REPORT.md`, `TASKS.md`,
  `docs/UX_DECISIONS.md`, `docs/DECISIONS.md` updated for verified status and
  the `unknown` language rule.
- `docs/agent-report.md`: this report.

## 2. Commit hash, Verify Tests run ID and result

- Verified implementation commit:
  `147974713f168568a3b7d3dc1be70ecf6c30bd07`
- Verify Tests run: **`52955159901`** — **success**
  (`https://github.com/hassanaljerk/khiarati/actions/runs/52955159901`)
- Steps passed: checkout, Flutter 3.50.4 setup, `flutter pub get`, generated
  localization sync check, `dart format` check, `flutter analyze`, and the full
  test suite (**591 tests passed**).
- Earlier failed runs during Step 0 are retained in `ERRORS.md` as E-033
  (`52950068276`), E-034 (`52950798135`), E-035 (`52953443888`) and E-036
  (`52954492101`).
- The documentation/report update commit follows this verified implementation
  commit; its own Verify Tests run is reported in the final handoff.

## 3. What was not tested, and why

- **No local Flutter/Java/Gradle or device testing in Termux** — the
  environment has only standalone Dart 3.14.3 without Flutter; all formatting,
  l10n sync, `flutter analyze` and 591 tests ran in GitHub Actions
  (Verify Tests run `52955159901`). This is the repository's documented
  environment constraint.
- **Build & Release / APK build** — intentionally not run; the owner asked not
  to run it unless requested, and it was not needed for Step 0 verification.
- **Physical Android device visual verification** — unavailable (E-014);
  widget tests cover narrow/Arabic RTL layouts but do not replace a phone
  check.
- **Real Gemini API calls** — not made; service tests use `MockClient`. The
  Arabic PDF source test exercises the real request assembly (inline PDF,
  prompt, schema, parsing, persistence) against a mocked HTTP response, so no
  real API key was used or logged.
- **Manual typed import for non-MCQ/flashcards** — not implemented or tested
  by design; awaiting owner decision.
- **Generation pipeline Phases 3–6** — not started; awaiting `continue`.

## 4. Risks and decisions that need the owner

### Decision needed: validated manual import format for all eight types (not implemented)

To support validated manual import for all eight types (including flashcards)
while keeping KQ2 and legacy `KHIARATI_MCQ_V1` working, the following would be
needed:

1. **Versioned typed envelope, additive to existing formats.** Keep
   `ImportParser` detection of KQ2/legacy untouched and add a new explicit
   format (for example `format: "KHIARATI_TYPED_V1"`) with `type`, `title`,
   `language` (`ar`/`en`/`mixed`/`unknown`), and `items`; optionally allow
   `KHIARATI_MCQ_V1` payloads through the existing MCQ path unchanged. Never
   infer a non-MCQ type from a KQ2 payload.
2. **Per-type strict item schemas matching the existing domain models:**
   - Multiple choice: 4 similar options, exact `correct_answer` text in
     options, explanation, learning objective (existing KQ2 can map here).
   - True/False: statement, exact `True`/`False` (localized equivalents as
     persisted by existing True/False data), explanation, learning objective.
   - Fill blank: question with one blank, exact answer, accepted answers,
     learning objective.
   - Question/answer: question, model answer, learning objective.
   - Understanding/analysis: question, model answer, explanation, learning
     objective.
   - Definitions: term, definition, learning objective.
   - English terminology: question, exact literal English `correct_answer`,
     accepted source variants, learning objective. Manual payload has no model
     verification; to preserve source traceability the format should include
     the source quote and/or require selecting the subject source so the
     importer can verify the English term literally appears in the source
     (otherwise fail closed or require an explicit owner-approved
     “user-asserted” warning; never silently accept Arabic answers/sentences).
   - Flashcards: front/back (and optional explanation/learning objective) in a
     `cards` collection; no options/correct-answer index.
3. **Type-aware parser/model extensions.** Existing `ParsedQuestion` is
   MCQ-shaped (options + `correctAnswerIndex`). Add a typed import model or
   extend it with `questionType`, `answerText`, `acceptedAnswers`,
   `explanation`, `learningObjective`, and a separate flashcard payload;
   validate uniqueness, lengths, answer-in-options for MCQ, exact True/False,
   non-empty answers/explanations per the existing AI parser rules, and
   report malformed item indexes/ids without inventing data.
4. **Destination integrity and transactional commit.** Require explicit
   subject and type; reuse/create the single type-specific bank for that
   subject (`banks.question_type`, `resource_kind = 'questions'`) or the
   flashcard collection (`resource_kind = 'flashcards'`) inside the same
   transaction. Reject importing a typed payload into an existing bank of a
   different type/resource kind (extend the Step 0 `ImportService`
   prerequisites). Preserve legacy behavior for new-bank MCQ imports.
5. **Type-aware persistence and re-import/history preservation.**
   - Answer-based questions must write `questions.question_type`,
     `answer_text`, `accepted_answers` with no options; existing
     `QuestionRepository.updateContent`/option history remap paths assume MCQ
     and must gain type-aware branches so re-import keeps question ids and
     `question_stats`/`attempts`, revoking mastery on significant content
     changes without deleting history.
   - Flashcards must be inserted/updated via `FlashcardRepository` in
     `flashcards` (never `questions`), preserving existing card review history
     and avoiding duplicate cards; cancellation/rollback must keep all rows
     consistent.
6. **UI destination and preview.** Enable validation/import for all types only
   after the parser + destination guards exist; preview must show typed items
   (options/correct answer only for MCQ/True-False, model answers for
   answer-based types, front/back for cards) and return to the correct bank
   screen. Manual JSON remains disabled for non-MCQ until then.
7. **Tests and format compatibility.** Unit/parser tests for each of the eight
   schemas, invalid shapes, answer/source validation, destination mismatch,
   transactional rollback, re-import preserving history, flashcard review
   preservation; regression tests proving KQ2, legacy `KHIARATI_MCQ_V1`, and
   existing backup/restore still pass. Bank transfer validation should accept
   the additive `unknown` metadata as already done in Step 0.

This is a proposal only; no typed import code or schema change has been
implemented.

### Other risks / notes

- **Prompt-only PDF language evidence.** For PDFs, missing local metadata now
  stores `unknown` and instructs the model to follow the attached source; the
  model still produces the quotes/language, so this is not independent proof.
  Phase 5 verification is the real check, and Phase 3 will cache a page map.
- **`unknown` in bank transfer.** Existing `ar`/`en`/`mixed` exports remain
  valid; `unknown` is additive. No schema migration was made (schema remains
  version 9).
- **Existing product/data-model limitations remain open:** E-024 (no separate
  editable pre-save stage for the main AI path; incremental transactional save
  preserved) and E-025 (schema does not store general study-session duration or
  ordinary quiz session counts; Statistics does not fabricate them). Physical
  device checks remain E-014.
- **Test-only injection:** the Home unfinished-generation widget test uses a
  static in-memory operation repository because production sidecar file I/O
  does not complete in fake-async `testWidgets`; production behavior is
  unchanged and repository/service persistence is exercised by non-widget
  tests.
