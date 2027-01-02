# Changelog

All notable changes to Khiarati are documented here. The format loosely follows
[Keep a Changelog](https://keepachangelog.com/); versions match the Android
release tags (`vMAJOR.MINOR.PATCH`).

## [1.0.4] - 2027-01-02

### Added
- **UI/UX reorganization:** reorganized Home, Subjects, Workspace, Study Tools and central AI generation entry, with consistent routing, dialogs, RTL/LTR layouts, daily due review, mistakes notebook, statistics and bank-aware study tools.
- **Question-type prompt library:** added prompt rules and validation for multiple choice, true/false, fill-in-the-blank, open-ended Q&A, terminology, definitions, understanding/analysis and flashcards, shared global rules, output settings and review-sample export.
- **Generation pipeline:** added knowledge-map extraction and caching, persisted generation plans and drafts, streaming and parallel generation pipelines, accurate/fast modes, verification, operation metrics, pipeline controls and stop/retry handling.
- **PDF and material sources:** added PDF source text extraction, persisted material sources and page-extraction storage/reuse, bounded page concurrency, deterministic cache keys and truthful page-progress recovery and accounting.

### Changed
- **Study modes and progress:** made study modes work across all question types and added overall progress displays.
- **Import/export and routing:** expanded AI and material import/export workflows and fixed bank-type routing, source association and navigation consistency.
- **Testing:** expanded automated coverage across prompt validation, generation pipelines, PDF extraction, navigation, import/export and release checks.

### Fixed
- **Generation reliability:** fixed native PDF definition/terminology handling, content/progress separation, allocation and stop/fatal-error paths, quote handling, asynchronous progress updates and duplicate-draft accounting.
- **PDF fingerprints and previews:** moved to SHA-256 fingerprints with asynchronous hashing, refreshed previews after extraction, removed synchronous UI fingerprinting, and guarded ready-cache replacement and duplicate Start operations.
- **Verification:** formatting, generated localization synchronization, Flutter Analyze and the full 731-test suite pass in CI.

## [1.0.3] - 2026-12-27

### Fixed
- **Database compatibility (TASK 00):** schema preflight and fingerprint validation reject partial, unknown, trigger-bearing or virtual-table schemas before writes, safely repair complete v9 databases with a lowered `user_version`, and preserve existing data and learning history.
- **Backup merge integrity (TASK 01):** merged mastery calculations use the effective restored/current threshold, malformed backup metadata and preference types are rejected safely, and modern 18-table restore coverage verifies ID remapping and repeat-restore safety.
- **Import validation (TASK 06):** KQ2 and legacy imports enforce strict format/language/type checks, shared parsed-question validation, payload limits and transactional persistence for imports, group links and generated lectures.
- **Mastery and study-mode consistency (TASK 03):** mastery thresholds are strictly normalized to `1..5` with default `2` across settings, learning and flashcard review; mastery reevaluation works in both directions and saved default study modes apply consistently.
- **Cache invalidation and async safety (TASK 05):** Riverpod library caches refresh after database mutations, settings saves are serialized, and stale quiz/exam/import async results cannot overwrite newer state.
- **Release integrity (TASK 10):** release signing fails closed instead of falling back to debug signing, version metadata is validated by `tool/verify_release.mjs`, checksums are tied to the exact APK, debug-signed APKs are rejected, and release-note templates use version placeholders.
- **Documentation consistency (TASK 08):** README, backup documentation, AGENTS and the historical audit now reflect schema version 9, all 19 tables, the actual v3–v9 migrations, the 18-table backup inventory, fail-closed signing and workflow safeguards.
- **Regression verification (TASK 09):** the full Flutter test suite, Analyze, formatting, localization synchronization, migration compatibility and release-integrity tests pass in CI.

## [1.0.2] - 2026-12-24

### Added
- **Port of the v1.0.1 improvements onto the redesigned application:**
  hardened KQ2/legacy import validation (strict `ar`/`en`/`mixed` languages,
  explicit `f`/`format` detection, field-type checks and duplicate legacy
  option rejection); additive, transactional backup merge for the full v9
  schema with id-remapping and duplicate-attempt skipping; re-import option
  history remapping by option text; study-group integrity validation; default
  study mode for bank and group sessions; mastery promotion/revocation when the
  threshold changes; statistics empty-state actions; and consistent Riverpod
  cache invalidation after data changes.
- **Idempotent schema v9 migrations** — replaying migrations on a database
  whose `user_version` was lowered to 2 by v1.0.1 preserves existing
  `material_id` values, never duplicates materials or sources, and gives each
  bank created under v1.0.1 (NULL `material_id`) its own material.
- **Extended regression coverage** — migration repair, backup merge, study
  groups, mastery, re-import, provider invalidation, parser validation, quiz
  async races, session lifecycle, localization and theme consistency tests.

### Changed
- **Dependency, font and document consistency** — `intl` is constrained to
  `>=0.19.0 <0.21.0`; the documented interface font is IBM Plex Sans Arabic
  (Almarai files are unreferenced legacy assets); documentation now states the
  current `useMaterial3: false` custom theme instead of claiming Material 3
  Expressive/dynamic colours/fade-forwards transitions.

### UI & motion (A–I audit)
- **Guided generation flow** — subject name → sources → icon question-type
  grid → count, difficulty and bank name; subject type containers open banks
  with create-from-existing-source or import; incremental 1–3 question batches
  keep auto-saving with visible persisted progress.
- **Home & subjects** — Home shows the last active bank and unfinished banks;
  bank tiles use mastery colours; Statistics remains statistics-only; subject
  icon choices expanded to 40; fuller coloured containers and floating answer
  options; dark mode, no Material 3, IBM Plex Sans Arabic and floating bottom
  navigation retained.
- **Motion/UI libraries** — integrated `flutter_animate`, `rive`, `lottie`,
  `flutter_staggered_grid_view`, `smooth_page_indicator`, `fl_chart`,
  `smooth_sheets` and `shimmer` with versions checked against Flutter
  3.22–3.50 / Dart 3.4–3.14; bundled offline Rive/Lottie assets.


### Added
- **Redesign foundation:** no Material 3, light/dark palettes, RTL first, IBM
  Plex Sans Arabic and Lucide icons; floating capsule bottom bar; square dark
  question boxes (radius 8) with capsule answer options; floating subject tool
  tiles; approved mockups in `docs/design/`.
- **Subjects > chapters > lectures** with additive schema migration v3;
  existing banks/questions/history survive. Lecture study scopes quizzes and
  reports real progress.
- **Study tools:** flashcards (flip + know/didn't know), error notebook,
  per-subject notes and question bookmarks (schema v4).
- **True/False practice** derived from MCQs with real history recording.
- **Timed exams** with countdown, navigation, auto-submit, results by topic and
  wrong-answer review.
- **Terminology writing** in English/Arabic with per-letter green/red boxes by
  position, correct spelling and missing/extra-letter feedback (schema v5).
- **Smart revision dashboard:** cross-subject daily Smart Review, exam
  readiness, mastery, weak topics and 7-day activity.
- **PDF lecture generation:** per-student API key in `flutter_secure_storage`,
  Gemini/OpenAI-compatible provider selection, connection test, validation via
  KQ2 parser and mandatory review/edit/delete before atomic saving.
- **Library migration:** Riverpod 3, go_router, freezed/build_runner,
  flutter_secure_storage, file_selector and http.
- **Direct Gemini fixes and independent mastery:** confirmed direct
  mobile-to-Gemini flow (no proxy), verified stable model list, separate API-key
  validation and exact-model generation tests, KQ2 structured schema, UTF-8
  Arabic handling, user-visible error handling, 10 MB PDF cap, thought-part
  filtering and robust JSON extraction; full and principle mastery are now
  independent indicators with arithmetic-average combined mastery and separate
  progress bars.
- **Unified specification pass:** Home study tools with subject/All Subjects
  picker, distinct stored True/False type, custom flashcards with own review
  stats, separate exam history, spaced-repetition ladder, Progress subject
  scope, optional Explain-with-AI, JSON deletion (soft, history-preserving),
  subject export/re-import with conflict preview, schema-versioned backup
  preview/merge/rollback, and Gemini-only model selection documented from
  official docs (`gemini-3.8-flash` default; OpenAI-compatible removed).

## [1.0.0] - 2026-12-24

### Added
- **First official 1.0.0 release** of the redesigned Khiarati application on
  the approved custom design system: materials → sources → question types →
  setup → progress flow, dedicated workspace, seven AI question types plus
  flashcards, direct Gemini generation with reliability/backoff, large PDF
  files via the Gemini Files API, duplicate prevention, resume/restart,
  enriched statistics and weak-topic practice.
- **First-launch Gemini key screen**, editable later in Settings, with the key
  kept only in secure storage and an explicit security disclosure.
- **Versioned, verified release pipeline** with APK ZIP/EOCD validation,
  manifest/DEX/package/version checks, zipalign, signature verification, and
  artifact + release-asset round-trip SHA-256 verification.

### Fixed
- APK delivery clarity: workflow artifacts are ZIP bundles of the APK; the
  GitHub Release asset is the directly installable `khiarati-v1.0.0.apk` and
  is checksum-verified after upload. Version code continues from 3000 to 3001
  so 1.0.0 installs as an update over previous releases signed with the same
  key.

## [0.6.2] - 2026-12-12

### Fixed
- **Install failures** — the release now ships a single universal APK
  (`khiarati-vX.Y.Z.apk`) for every device. Mixing per-ABI builds (version code
  1000/2000 + build) with a universal build (version code = build) could look
  like an "invalid package" or a downgrade; one file removes that whole class of
  problem. Its version code (3000) is higher than every earlier per-ABI build.

### Changed
- **Metric card layout** — each statistic now writes its name on one large,
  bold line next to the icon, with the value underneath in an even larger
  weight, so every card reads the same in home, statistics and the quiz summary.

## [0.6.1] - 2026-12-11

### Fixed
- **Statistics metric cards** — the analytics grid used a fixed 1.55 aspect
  ratio, which clipped the value and label on smaller screens and larger system
  text sizes. It now uses the same intrinsic-height rows as the home dashboard,
  so every metric always shows its number and label.

### Changed
- **Metric card colour** — the stat cards no longer use the warm neutral
  surface; they now carry a soft tint of the brand teal with a subtle outline,
  so all counters look coordinated in light and dark themes. The "incorrect"
  accent follows the theme's error colour.
- **Prompt screen** — the full prompt text is no longer rendered as a
  copyable message. The screen keeps the *no explanations* / *with
  explanations* choice and a single **Copy prompt** button.
- **Tool-agnostic wording** — every "ChatGPT" reference in the interface, docs
  and prompt itself now says "AI assistant/tool", and the prompt states that it
  works with any capable AI that can read your files and return JSON.

### Added
- A **universal APK** (`khiarati-vX.Y.Z-universal.apk`) is now published next
  to the per-ABI builds, so a device never has to guess its architecture.

## [0.6.0] - 2026-12-11

### Added
- **Question generation prompt** — a new screen (from Import or Settings →
  Tools) that shows the tool-agnostic AI prompt for building Khiarati-ready
  banks, in two variants: **no explanations** (empty `explanation` field,
  smallest JSON) and **with explanations** (a short, source-supported note per
  answer). Copy it to the clipboard with one tap.

### Changed
- **Material 3 Expressive** — the theme now uses the expressive dynamic colour
  variant, larger rounded shapes, stadium buttons, a taller navigation bar,
  the fade-forwards page transition and floating snackbars. Card and field
  corners were normalised across the app to match.
- **Home dashboard** — the four statistics cards are laid out as intrinsic-height
  pairs, so the label and value can no longer overflow the card at any system
  text size. Values scale down and labels ellipsize when space is tight.

## [0.5.2] - 2026-12-11

### Changed
- The developer credit in Settings → About now follows the interface language
  instead of showing the Arabic and English names simultaneously: Arabic UI
  shows حسن الجرك, English UI shows Hassan Aljerk.

## [0.5.1] - 2026-12-11

### Fixed
- Correct the developer's English name to **Hassan Aljerk** (was Jassan
  Alkerk) in Settings → About and on the welcome tour.

## [0.5.0] - 2026-12-11

### Added
- **Welcome tour** — a three-page introduction shown once on a fresh install,
  with skip/next, a page indicator, Arabic/English copy, RTL support, light and
  dark themes, and the developer credit. It can be replayed from
  Settings → About → App introduction.
- **Developer credit** — Settings → About now shows the developer name
  (حسن الجرك / Jassan Alkerk).

### Changed
- The introduction is remembered in preferences; resetting learning data does
  not force it to appear again.


## [0.4.0] - 2026-12-11

### Added
- **Needs Practice** study mode — keeps questions you missed or have never
  attempted, and hides any question you have only ever answered correctly
  (mastered or not). Wrong Answers Only remains available for exactly the
  missed questions.
- **Shuffled answer options** — options are reordered randomly every time a
  study session opens, including the first time, so a generator that always puts
  the correct answer first cannot be gamed. The order is fixed for the session
  and the correct answer is remapped for feedback and review.

### Changed
- Chosen answers are stored against the bank's canonical option index even when
  shown shuffled. Browse, history and statistics therefore keep highlighting the
  option the student actually picked, and future sessions with a different order
  stay consistent.

## [0.3.0] - 2026-12-11

### Added
- **Import directly into a study group** — the import screen now has a
  destination selector. Choose the current bank only, or an existing study
  group (the list shows each group's bank). Imported questions are linked to the
  group automatically; no manual picker step afterwards.
- The preview reports new questions, existing bank questions, how many will be
  added to the group, and how many are already members.
- The report shows real database counts and offers **Open the group**.

### Changed
- The import commit writes the questions and the `group_questions` membership in
  one transaction: a failure rolls back both, so questions can never be imported
  without their intended group links.
- Existing questions keep their ids and learning history when linked; no
  duplicate question rows are created. Invalid questions are never linked.

## [0.2.1] - 2026-12-11

### Changed
- Creating a study group now opens the question picker immediately, with a
  **Skip** action to create the group empty.

## [0.2.0] - 2026-12-11

### Added
- **Study Groups** — divide any bank's questions into named groups (with an
  optional description, colour and icon), assign questions (a question may
  belong to several groups), move questions between groups, reorder groups, and
  study one group at a time. Group cards show question count, attempted count,
  mastery and last-studied date.
- Browse a single group's questions; group-scoped study sessions reuse the full
  quiz experience (feedback, explanations, results, answer review).
- Group progress is derived from the existing per-question history, so a shared
  question never duplicates its progress.
- Database schema v2 with an additive migration; existing banks, questions and
  learning history are untouched.

## [0.1.1] - 2026-12-11

### Added
- **Browse questions** — a read-only screen listing every question in a bank with
  the correct answer, explanation, difficulty, your last answer and your status,
  with search.
- **Review your answers** after a session — expand each result to compare your
  choice with the correct one.
- **Insert example** button on the import screen.
- `docs/ai-prompt.md` — a copy-paste prompt for any AI assistant.
- Quiz session integration test.

### Changed
- Release APKs are now **release-signed** with Khiarati's own key
  (`CN=Khiarati`); the signing secrets are configured on the repository.

## [0.1.0] - 2026-12-10

### Added
- First release. Offline-first, bilingual (Arabic/English) multiple-choice study
  app.
- Import of `KHIARATI_MCQ_V1` JSON (paste → validate → preview → commit) with a
  full validation report.
- Learning engine: per-question history, mastery after N consecutive correct
  answers, incorrect answers revoke mastery but never erase history.
- Five review modes: Smart Retry, Full Review, Wrong Answers Only, All
  Questions, Mastered.
- Question banks (create, import, search, sort, rename, delete) with
  independent progress.
- Statistics: totals, mastery, accuracy, a 7-day activity chart, per-bank
  progress and most-missed questions.
- Settings: language, theme, mastery threshold, default mode, order, backup and
  restore, reset.
- Light and dark themes; Arabic (RTL) and English (LTR) interfaces.
- Original branding (logo, adaptive + legacy launcher icons) and bundled fonts.
- Android release pipeline (analyze, test, split-per-ABI APK, GitHub Release on
  tag).
