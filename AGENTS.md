# AGENTS.md — Khiarati (خياراتي)

Read this file first in any new session. It is the durable instruction set for
this repository; `TASKS.md` is the ordered work tracker and `README.md` is the
user-facing manual. If they disagree, trust this file for facts and `TASKS.md`
for what to do next.

Last updated: 2026-12-22.

---

## 1. What this is

Khiarati is an offline-first, bilingual multiple-choice-question study app.
Students generate MCQs from their own material with an AI assistant, paste the
resulting compact **KQ2** JSON into the app (legacy `KHIARATI_MCQ_V1` is still
accepted), and review the questions with a spaced, mastery-based learning
engine. Everything runs on-device; there is no backend.

### Independence

This is an independent project. It must not reuse another application's name,
logo, branding, colours, package identifiers, database, configuration, source
code or assets. All identity here — icon, logo, palette, fonts, package id,
protocol id — is original to Khiarati.

## 2. Environment facts (Termux on Android)

- There is **no Flutter, Java or Gradle** in Termux. `flutter analyze`,
  `flutter test` and the APK build run **only in GitHub Actions**. CI is the
  compile and test check; never claim code compiles or passes locally.
- A standalone **Dart SDK is available** (`pkg install dart`, currently 3.14.3).
  It runs `dart format` (and catches syntax errors by parsing), but it cannot
  resolve `package:flutter/*` imports, so it cannot analyze the app.
- `git`, `node`, `curl` and `gh` (authenticated as `hassanaljerk`, `repo` +
  `workflow` scopes) are available.
- Node is used for two committed generators (see §5). They are run by hand and
  their output is committed, so CI needs no extra tools.
- `android/` is **not committed** except the generated branding PNGs, which live
  under `android_assets/`. CI regenerates `android/` with `flutter create` and
  then runs `node tool/configure_android.mjs`.
- CI uses Flutter **stable** (3.50.4 in recent verification). That Flutter
  deprecates `package:flutter/material.dart` in favour of a `material_ui`
  package that is not yet declared here; `deprecated_member_use` is therefore
  ignored in `analysis_options.yaml` so the analyzer output stays signal-only.
  A verified green run of the KQ2 upgrade is `50543694621`; the redesign branch is
  verified by GitHub Actions runs recorded in `TASKS.md`.
- The `dart format` CI check is **enforced** (excluding the generated
  `lib/l10n/app_localizations.dart`). A Termux Dart SDK is available via
  `pkg install dart`; format with the project language version (the pubspec
  `sdk:` lower bound, currently 3.4) so local output matches CI. A local
  `.dart_tool/package_config.json` pinning `languageVersion: "3.4"` is the trick
  that makes the standalone formatter agree with Flutter's bundled Dart.

## 3. Architecture

Clean-Architecture-lite with the Khatwa library stack: **Riverpod 3**,
**go_router**, **freezed_annotation** (with `freezed`/`build_runner` available in
dev dependencies), **http**, `flutter_secure_storage`, and `file_selector`, plus
the **IBM Plex Sans Arabic** font. Only those libraries (and the font) are
shared with Khatwa — no Khatwa code, branding, identifiers or assets.

```
lib/
  main.dart                 opens the DB, loads settings, starts the app
  app/                      app.dart (MaterialApp.router), router.dart, providers.dart
  core/                     constants, theme, utils, reusable widgets
  data/                     database, repositories, services
  domain/                   entities (pure data) + services (pure logic)
  features/<feature>/       UI per feature
  l10n/                     ARB files + generated app_localizations.dart
```

Rules:

1. **Business logic never lives in widgets.** The learning rules are in
   `domain/services/learning_engine.dart`; mode filtering is in
   `domain/services/question_selector.dart`; validation is in
   `domain/services/import_parser.dart`. All three are pure and unit-tested.
2. `domain/` must not import `package:flutter/material.dart`. The only Flutter
   import allowed in `domain/` is `dart:ui`/`material` where an entity genuinely
   needs a `Locale`/`ThemeMode` (`domain/entities/app_preferences.dart`), and
   that is the sole exception.
3. Repositories own all SQL. Widgets and controllers never write SQL.
4. Dependencies are wired in `app/providers.dart`. `appDatabaseProvider` and
   `bootstrapSettingsProvider` are overridden in `main()` and in tests.
5. The visual system (`core/theme/app_theme.dart`,
   `core/theme/app_palette.dart`, `core/widgets/app_*.dart`) follows
   `docs/design/khiarati_all.dart.txt`, the sole approved visual design. The
   old `docs/design/*.dc.html` mockups and obsolete old UI widgets/screens have
   been removed; build new UI from `khiarati_all` and the shared `app_*`
   components. **No Material 3**, RTL first, borderless flat surfaces, light
   and dark palettes, IBM Plex Sans Arabic and Lucide icons. Only the bottom
   navigation bar, answer options and subject tool tiles float. The question
   box is dark with radius 8; options are capsules. Every percentage is paired
   with a progress bar, in both themes.
6. The welcome tour is `features/onboarding/onboarding_screen.dart`. `main()`
   loads `AppSettings.showOnboarding` from the inverse of the
   `khiarati.onboarding_done` preference, so a missing preference (fresh
   install) shows it once. Finishing or skipping calls
   `SettingsController.completeOnboarding()` and persists the flag. Settings →
   About can replay the same screen as a pushed route without touching the
   flag.
7. **KQ2 is the default manual-import format.** `PromptTemplateLibrary` in
   `domain/services/prompt_templates.dart` is the single source of truth for the
   complete prompt library covering Multiple Choice, True/False, Fill in the
   Blank, Open-ended Q&A, English Terminology Extraction, Definitions,
   Understanding and Analysis, and Flashcards. Internal Gemini generation and
   the external copy-prompt screen both build from its shared global and
   specialized type modules; MCQ external copy remains importable KQ2. The
   `QuestionPrompt` and `LectureGenerationPrompt` classes delegate to the same
   library. The small KQ2 example lives in `domain/services/import_examples.dart`.
8. **Explanations use one widget:** `core/widgets/explanation_card.dart`
   (title Explanation / الشرح, lightbulb icon, soft rounded container) in the
   quiz feedback, results review, browse screen and import preview.
9. **Progress uses one widget:** `core/widgets/segmented_progress_bar.dart`
   (`SegmentedProgressBar` + `LearningProgressSummary`) with the pure math in
   `domain/entities/progress_breakdown.dart`. Smart Review prioritisation is
   pure in `domain/services/smart_review.dart` and used by `QuestionSelector`.

## 4. Database rules

- SQLite via `sqflite`. Schema lives in `data/database/app_database.dart`;
  current schema is **version 9** (there is no Supabase/backend/auth).
- Foreign keys are ON; children cascade only from a deleted bank/question (or
  explicit deletion of an organizational row). A deleted chapter/lecture keeps
  its questions and their learning history (`questions.lecture_id` becomes
  NULL via `ON DELETE SET NULL`).
- **Curriculum (v3, additive):** subjects are the existing `banks` table;
  `chapters` belongs to a bank, `lectures` belongs to a chapter, and
  `questions.lecture_id` optionally links a question to one lecture. Existing
  banks/questions survive untouched with `lecture_id = NULL`.
- **Study tools (v4, additive):** `notes` (per subject, optional lecture) and
  `bookmarks` (one flag per question, unique `question_id`).
- **Terminology (v5, additive):** `terms` stores bilingual Arabic/English
  terms per subject (optional lecture).
- **v6 (additive):** `questions.question_type` (`mcq`/`trueFalse`) and
  `questions.is_deleted` (soft delete); `notes.chapter_id`/`question_id`;
  `flashcards` + `flashcard_reviews` (custom card progress); `exams` +
  `exam_questions` (exam history kept separate from practice attempts).
- **v7 (additive):** `materials` is the highest level above `banks`;
  `banks.material_id` and `banks.question_type` (one type per bank);
  generated-answer columns on `questions` (`answer_text`, `accepted_answers`,
  `learning_objective`, `source_language`, `target_language`, `dedupe_key`
  with a per-bank partial unique index) and `ai_generation_operations`.
  Migration gives every existing bank its own material with the same title;
  questions, options, stats, attempts and all other rows are untouched.
- **v9 (additive):** `materials.icon` (chosen subject icon), `banks.target_count`
  (requested generation count for incomplete-bank detection) and `sources`
  (multiple text/PDF sources owned by a subject via `material_id`). Legacy
  material source fields are copied into `sources`; all questions/history stay.
- **JSON deletion is soft delete only** (`is_deleted = 1`, exact `external_id`
  inside one selected subject, explicit confirmation). Active queries filter
  `is_deleted = 0`; history/attempts/links stay. Exams never call
  `LearningRepository.recordAnswer`.
- `BackupService` exports schemaVersion 2 with all 18 tables in parent-before-
  child order (materials first, then sources) plus non-secret preferences. Restore is merge-oriented: new rows
  inserted, identical skipped, conflicts reported/skipped, one transaction with
  rollback on failure; legacy V1 backups remain accepted. Never include AI keys.
- **Study groups** are two tables: `study_groups` (per bank) and
  `group_questions` (many-to-many). They carry **no progress of their own**;
  group statistics are computed from `question_stats` by
  `StudyGroupRepository`, so a question shared by several groups reports one
  consistent history.
- **Learning history is sacred.** Never delete `question_stats` or `attempts`
  because a bank was re-imported, a question text changed, or a setting moved.
  History is only ever advanced (see `LearningRepository`).
- Migrations are forward-only and additive. Each change bumps
  `AppConstants.databaseVersion` and appends an `if (oldVersion < N)` block in
  `_onUpgrade`. Migrations must copy data forward, never drop history.
- Every multi-row write runs inside a transaction.
- **Historical KQ2 note:** KQ2 was introduced when the database schema was
  version 2 and needed no schema change of its own; it stores into the existing
  `banks`, `questions`, `options`, `question_stats` and `attempts` tables (so
  the schema version stayed 2 at that time). The current SQLite schema is
  version 9; later schema additions are tracked separately above, while KQ2 and
  legacy imports continue to use those existing tables. Renaming a bank updates
  only `banks.title`; question ids, history and attempts are never touched.

## 5. Code generation (committed output)

Two Node scripts generate committed files. Run them by hand and commit the
result; CI verifies the localization output is not stale.

```
node tool/gen_l10n.mjs       # lib/l10n/app_*.arb -> lib/l10n/app_localizations.dart
node tool/gen_branding.mjs   # -> assets/branding/*.png and android_assets/mipmap-*/*.png
```

Edit the ARB files or the branding script, never the generated Dart/PNG directly.

Do **not** run `dart format lib` — it reformats the generated
`lib/l10n/app_localizations.dart` and makes the CI sync check fail. Format only
the hand-written trees:
`dart format lib/app lib/core lib/data lib/domain lib/features lib/main.dart test`.

## 6. Localization & direction

- All user-facing strings live in `lib/l10n/app_en.arb` and `app_ar.arb`. Never
  hardcode interface text in a widget.
- The generator enforces that both ARBs have identical keys **and identical
  placeholders**; a mismatch fails the generator.
- Arabic is RTL, English is LTR; Material handles direction from the locale.
- Question content keeps its own language. `BidiText` chooses per-string
  direction so an Arabic question aligns right even in the English interface.

## 7. Learning rules (the product)

- A question is **mastered** after `masteryThreshold` consecutive correct
  answers (default 2, configurable 1–5 in Settings).
- Any wrong answer resets the consecutive-correct streak, revokes mastery, and
  is recorded forever. Counts and dates are never destroyed.
- Modes: **Smart Retry** (never attempted / wrong / unmastered, mastered
  excluded), **Full Review** (all), **Wrong Answers Only** (≥1 wrong), **All
  Questions**, **Mastered** (mastered only), **Needs Practice** (wrong or never
  attempted; hides questions that have only ever been answered correctly,
  whether mastered or not).
- **Smart Review prioritisation** (`SmartReview`, domain service): four states
  — incorrect, new, learning (correct at least once, not mastered), mastered.
  Order: incorrect first; repeated mistakes get extra priority (more wrong
  attempts, then longer wrong streak); then never-attempted; then learning
  questions least-recently-answered first (shorter correct streak breaks ties),
  so recent correct answers do not keep reappearing without a learning reason;
  mastered last (excluded from Smart Retry, reachable via Mastered / Full
  Review). No history is modified by ordering.
- **Progress model** (`ProgressBreakdown`): **two independent mastery
  indicators**. Dark = full mastery (`mastered / total * 100`). Light =
  principle mastery (questions answered correctly at least once / total * 100,
  including mastered questions — mastering never removes principle mastery).
  Each is clamped independently against total; neither is computed by
  subtracting from the other, and both can reach 100% together. Combined mastery
  = **arithmetic average** `(fullPercent + principlePercent) / 2`, never the
  sum. Example: principle 60%, full 80% → combined 70%. `remaining` means
  questions not yet fully mastered (`total - mastered`). Empty banks report 0
  safely. `LearningProgressSummary` renders two independent bars (historical
  `SegmentedProgressBar` class name) on home, bank cards, bank header,
  statistics and group cards.
- Answer options are shuffled for display in every study session. The chosen
  answer is always stored in the bank's canonical option order, so browsing,
  stats and a later shuffle all point at the same option. The stored
  `correctAnswerIndex` is never changed.
- Answering always updates history through `LearningRepository.recordAnswer`,
  which applies the engine inside a transaction.
- **Study groups** reuse everything above: a group session is a normal
  `QuizScreen` scoped with `restrictToQuestionIds`, and full-bank study is
  unchanged. Group counts (total / attempted / mastered) come from the shared
  question history, never from a parallel store.
- **Chapters & lectures** are organizational like groups: progress is derived
  from `question_stats` on the questions. Decks/tools (flashcards, true/false,
  error notebook, timed exams, terminology) never duplicate progress.
- **Daily Smart Review** (`dailyReviewProvider`) combines all subjects'
  non-mastered questions, orders them with `QuestionSelector`/`SmartReview`,
  and applies the documented `SpacedRepetition` interval ladder
  (0/1/3/7/14/30 days from consecutive-correct streak; mistakes/new always due)
  — not claimed to be scientifically validated. It never writes history.
- **Home study tools** are accessible before choosing a subject; each opens
  `SubjectPickerScreen` with one subject or **All Subjects** (a combined view,
  never a database merge). Progress has the same subject/All Subjects scope.
- **True/False** is a stored distinct question type with its own creation/edit
  and practice, excluded from MCQ selection. **Exams** save separate exam
  history (score/topic analysis) without altering practice stats.
- **Readiness** (`ReadinessCalculator`): `0.5 * masteryRate + 0.25 * coverage
  + 0.25 * accuracy`, zero for an empty library. **Weak topics** group
  incorrect-attempt data by question topic, lecture title, or subject name.
- **Flashcards, True/False and timed exams** record every answered item through
  `LearningRepository.recordAnswer` in canonical option order (shuffled display
  maps back); unanswered exam questions are not recorded. **Terminology
  practice** compares letter-by-letter by position (Arabic ignores diacritics
  and common alef/ya/ta-marbuta variants) and does not change question stats.
- **Notes, bookmarks and terms** are user content stored in SQLite; they never
  modify question history.

## 8. Import protocol

- **KQ2** is the default compact format: `{"f":"KQ2","n":"bank","l":"en","q":[
  {"i":"1","t":"question","o":["A","B","C","D"],"a":"A","e":"explanation"}]}`.
  Keys: `f` format, `n` bank name, `l` language (`ar`/`en`, `mixed` accepted),
  `q` questions, `i` unique id, `t` text, `o` options, `a` exact correct answer
  text, `e` required explanation. Full spec in `docs/json-protocol.md`.
- Legacy **`KHIARATI_MCQ_V1`** remains accepted for backward compatibility (same
  fields as before; explanation/topic/difficulty optional).
- The prompt source of truth is `PromptTemplateLibrary` in
  `domain/services/prompt_templates.dart`. `QuestionPrompt.text` and
  `LectureGenerationPrompt` delegate to its MCQ/KQ2 external prompt;
  `features/prompts/prompt_screen.dart` dynamically builds every prompt-library
  content type from the same templates. Keep KQ2 protocol/parser changes and
  prompt templates in sync, and update `docs/ai-prompt.md` too.
- The parser never invents data. Malformed questions are reported with their
  question number and id, not silently accepted. KQ2 requires unique ids, at
  least two unique non-empty options, an exact match for `a`, and a non-empty
  `e`.
- Duplicate identity is (bank, question id). Re-import preserves history; a
  significant content change revokes mastery but keeps attempts.
- The import preview lists **every** valid question with its options, marked
  correct answer and explanation card. When creating a new bank, the suggested
  `n`/title is editable in a required Bank name field and the approved name is
  used (`ImportService.commit(newBankTitle: ...)`). If an existing bank already
  has that title (case-insensitive), the screen warns and offers to import into
  the existing bank or explicitly create a new one. Existing banks can be
  renamed from the Banks list without touching questions or history.
- An import may target an existing **study group**. The destination is interface
  state, never a JSON field: `ImportService` writes each question once into the
  bank and adds the `group_questions` membership rows in the same transaction,
  so questions and links commit or roll back together. Existing questions keep
  their ids and history; already-grouped questions are reported, never
  duplicated.
- **JSON management:** separate from KQ2 import: `KHIARATI_DELETE_V1` exact-id
  soft deletion; `KHIARATI_BANK_V1` subject export/preview/merge import;
  full backup preview/merge restore. See `docs/json-management.md`.
- **PDF + AI lecture generation:** a student picks a PDF lecture and count/
  difficulty; `LectureGenerationPrompt` asks the configured provider for KQ2
  JSON; the response is validated by the same `ImportParser`; the student must
  review, edit, delete or accept every question before
  `ImportService.saveGeneratedLecture` atomically creates the chapter (when
  needed), the lecture and its new questions in one transaction. Existing
  questions and history are never touched.
- **Dedicated AI generation:** `features/ai_generation/` (settings screen +
  full-screen progress) is independent of the legacy PDF lecture flow. It
  selects material/source, one of seven question types, custom count (1–500,
  auto-batched), difficulty and output language/terminology context, builds
  the request from the single `AiPromptEngine` facade over
  `PromptTemplateLibrary` (shared global instructions + eight specialized
  content-type modules + examples + validation rules + schemas), validates with
  `AiGeneratedQuestionsParser` (including strict MCQ option-length balance),
  deduplicates with `QuestionDeduplicator` against the batch, all banks under
  the material and previous sessions, saves incrementally per batch inside a
  transaction, and records real stages/counts/model in
  `ai_generation_operations` (resume/retry, graceful stop -> paused and resume,
  at most 3 questions per request via `AppConstants.aiBatchSize = 3`, no fake
  timers, duplicate-request guard). The v2 subject flow lives in
  `features/subjects/`; the one-time first-launch Gemini key screen appears
  when no key is saved, opens
  `https://aistudio.google.com/app/apikey` via `url_launcher`, stores only in
  `flutter_secure_storage`, and never returns after saving. Auto-creates/reuses the single-type bank under the material. Answer-
  based types are stored (with `answer_text`) and excluded from MCQ practice.
  Materials are browsed first (Materials screen → material banks → bank).
  See `docs/ai-generation.md`.
- **AI (direct Gemini only):** the app
  talks **directly** from the device to `generativelanguage.googleapis.com`;
  there is no intermediate server/proxy and none should be added. Each device
  user stores their own Gemini key in `flutter_secure_storage` via
  `AiSettingsRepository`, never in shared preferences, SQLite, logs, backups or
  source code; header-only key. No OpenAI/Groq or automatic provider switching.
  Verified selectable models: `gemini-3.8-flash` (default),
  `gemini-3.6-flash`, `gemini-3.5-flash-lite` — see
  `docs/ai-integration.md`; removed/unsupported IDs are rejected with
  `unsupportedModel`, never silently substituted. Settings has separate
  **Validate API key** (GET /models) and **Test model generation** (minimal
  exact-model generateContent) checks. Client-held keys can be extracted from a
  device — documented security disclosure; practical protections only. The
  release manifest's INTERNET permission is added by
  `tool/configure_android.mjs`. Optional "Explain with AI" shows a sheet and
  never silently overwrites content.

## 9. Testing

Tests live in `test/{unit,integration,widget,fixtures}`. They are mandatory and
run in CI. New coverage includes schema migrations and compatibility repairs
(v1→v9), curriculum, study tools, terms, weak topics/readiness, terminology
spelling, True/False items, exam scoring, AI request builders/response parsing,
key masking and atomic generated-lecture saving. Prefer pure unit tests for domain logic; use `sqflite_common_ffi`
(temporary file DB) for repository/migration tests; widget tests must not call
`pumpAndSettle` while an indeterminate progress indicator is on screen (use the
`pumpUntil` helper). Never mark a task done without a passing CI run.
Fixtures `valid_kq2.json` / `valid_kq2_ar.json` are KQ2; `valid_en.json`,
`valid_ar.json` and `mixed.json` remain legacy fixtures for compatibility tests.
Unit tests cover KQ2/legacy parsing, the prompt text, Smart Review priority,
progress arithmetic (including empty banks) and segmented bar rendering.

## 10. Release & CI

- `.github/workflows/android-release.yml` runs on `workflow_dispatch`, pushes
  to `redesign-ui`, and on `v*` tags: setup → generate android → pub get →
  l10n sync check → format → analyze → test → `node tool/verify_release.mjs` →
  build the universal APK → APK validation (ZIP/EOCD, manifest, DEX,
  package/version, zipalign, apksigner, mandatory release signing) → exact
  checksum file → artifact upload + round-trip download check → release on tag
  → final release asset download and checksum check.
- Versioning: `pubspec.yaml` `version: X.Y.Z+BUILD` and
  `AppConstants.appVersion` must match; the tag must be `vX.Y.Z`. The build
  number is the Android versionCode and only increases (v0.6.2 = 3000,
  v1.0.0 = 3001). Never reset it or replace the signing key.
- Signing uses GitHub secrets (`ANDROID_KEYSTORE_BASE64`,
  `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`,
  `ANDROID_KEYSTORE_TYPE`). Missing signing credentials fail the release
  configuration clearly; release builds never silently fall back to debug
  signing. Never commit keys.
- Khiarati's own keystore lives **outside the repo** at
  `../keys/khiarati-upload.p12` (PKCS12, alias `upload`, `CN=Khiarati`,
  expires 2054); its password is in `../keys/khiarati-upload-password.txt`. The
  secrets above are already set on the repository, so releases are
  release-signed.
- **`flutter analyze` here treats `info` as fatal**, so the tree must stay free
  of all lints (the `material.dart` deprecation is the only one ignored).
- To release: bump `version:` in `pubspec.yaml` and `AppConstants.appVersion`,
  commit, then `git tag vX.Y.Z && git push origin vX.Y.Z`.

## 11. Changing existing behaviour

- Never regress the data-preservation guarantees in §4 without a migration that
  keeps history.
- When you change a public method signature, update every caller and the tests.
- Keep the ARBs, the generated Dart, and `docs/json-protocol.md` mutually
  consistent; a change to the protocol touches all three plus the parser tests.

## 12. How to resume

1. Read `TASKS.md`; open the first unchecked item.
2. Implement only that task; add/extend tests.
3. Commit and push; let CI verify; fix; then tick the task.
4. Update this file if a durable fact changed.
