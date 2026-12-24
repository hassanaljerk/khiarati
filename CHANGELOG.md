# Changelog

All notable changes to Khiarati are documented here. The format loosely follows
[Keep a Changelog](https://keepachangelog.com/); versions match the Android
release tags (`vMAJOR.MINOR.PATCH`).

## [1.0.1] - 2026-12-24

### Added
- **Hardened import validation** — supported KQ2/legacy languages are strictly
  `ar`, `en` or `mixed`; format detection uses explicit `f`/`format` signatures
  and rejects ambiguous or malformed files; unexpected field types and duplicate
  legacy options are rejected.
- **Additive backup merge** — exports all seven tables and restores by merging
  into existing data inside one transaction, remapping conflicting ids and
  skipping duplicate attempts without deleting local records.
- **Extended regression coverage** — added migration, backup merge, study-group,
  mastery, re-import history, provider invalidation, parser validation, session
  lifecycle, async-race, localization and theme consistency tests (221 tests).

### Fixed
- **Re-import history safety** — reordered options remap
  `question_stats.last_selected_index` and `attempts.selected_index` by option
  text; unmappable historical choices are marked (`NULL` / `-1`) rather than
  pointing at a different option.
- **Study-group integrity** — question moves run in one transaction with full
  validation, and group sessions are recorded only after a non-empty quiz loads.
- **Default study mode & mastery** — saved `defaultStudyMode` now drives bank
  and group sessions, and mastery reevaluation promotes or revokes mastery when
  the threshold changes.
- **Cache consistency** — Riverpod providers are invalidated after restore,
  wipe, bank/group changes, imports and learning progress changes; stale async
  quiz loads cannot overwrite newer state.
- **Statistics empty states** — empty statistics show Import questions / Start
  studying actions instead of a misleading Retry; real load failures keep Retry.

### Changed
- **Dependency, font and document consistency** — `intl` is constrained to
  `>=0.19.0 <0.21.0`; the documented interface font is IBM Plex Sans Arabic
  (Almarai files are unreferenced legacy assets); documentation now states the
  current `useMaterial3: false` custom theme instead of claiming Material 3
  Expressive/dynamic colours/fade-forwards transitions.

## [Unreleased]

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
- **Theme (current implementation is not Material 3)** — the current
  `AppTheme` uses `useMaterial3: false` with flat borderless surfaces, stadium
  buttons, a floating capsule navigation bar and floating snackbars. Earlier
  descriptions of Material 3 Expressive dynamic colours or fade-forwards page
  transitions do not match the current code.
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
