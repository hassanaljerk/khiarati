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
