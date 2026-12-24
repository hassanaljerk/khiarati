# AGENTS.md — Khiarati (خياراتي)

Read this file first in any new session. It is the durable instruction set for
this repository; `TASKS.md` is the ordered work tracker and `README.md` is the
user-facing manual. If they disagree, trust this file for facts and `TASKS.md`
for what to do next.

Last updated: 2026-12-24.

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
  An earlier verified green run was `50543694621` (KQ2 upgrade on top of
  v0.6.2, no release).
- The `dart format` CI check is **enforced** (excluding the generated
  `lib/l10n/app_localizations.dart`). A Termux Dart SDK is available via
  `pkg install dart`; format with the project language version (the pubspec
  `sdk:` lower bound, currently 3.4) so local output matches CI. A local
  `.dart_tool/package_config.json` pinning `languageVersion: "3.4"` is the trick
  that makes the standalone formatter agree with Flutter's bundled Dart.

## 3. Architecture

Clean-Architecture-lite with Riverpod 2 (no code generation).

```
lib/
  main.dart                 opens the DB, loads settings, starts the app
  app/                      app.dart (MaterialApp), providers.dart (all DI)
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
5. The current visual system is a custom Material-2-based theme
   (`core/theme/app_theme.dart`, `useMaterial3: false`): flat borderless
   surfaces, teal seed with amber accent, rounded cards, stadium buttons, a
   floating capsule bottom navigation bar (`core/widgets/floating_nav_bar.dart`)
   and floating snackbars. There is no Material 3 Expressive dynamic colour
   variant or fade-forwards page transition — do not enable Material 3 or add a
   new visual system without an explicit product decision. The interface font is
   **IBM Plex Sans Arabic** (`AppTheme.fontFamily`, declared in `pubspec.yaml`);
   the Almarai files in `assets/fonts/` are unreferenced legacy assets and are
   not bundled.
6. The welcome tour is `features/onboarding/onboarding_screen.dart`. `main()`
   loads `AppSettings.showOnboarding` from the inverse of the
   `khiarati.onboarding_done` preference, so a missing preference (fresh
   install) shows it once. Finishing or skipping calls
   `SettingsController.completeOnboarding()` and persists the flag. Settings →
   About can replay the same screen as a pushed route without touching the
   flag.
7. **KQ2 is the default question format.** The one complete generation prompt
   is `QuestionPrompt.text` in `domain/services/question_prompt.dart`; the
   prompt screen displays it verbatim and copies it in full (no second variant).
   The small example lives in `domain/services/import_examples.dart` and is KQ2.
8. **Explanations use one widget:** `core/widgets/explanation_card.dart`
   (title Explanation / الشرح, lightbulb icon, soft rounded container) in the
   quiz feedback, results review, browse screen and import preview.
9. **Progress uses one widget:** `core/widgets/segmented_progress_bar.dart`
   (`SegmentedProgressBar` + `LearningProgressSummary`) with the pure math in
   `domain/entities/progress_breakdown.dart`. Smart Review prioritisation is
   pure in `domain/services/smart_review.dart` and used by `QuestionSelector`.

## 4. Database rules

- SQLite via `sqflite`. Schema lives in `data/database/app_database.dart`.
- Foreign keys are ON; children cascade from a deleted bank/question only.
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
- KQ2 needs no schema change: it stores into the existing `banks`, `questions`,
  `options`, `question_stats` and `attempts` tables (schema version stays 2).
  Renaming a bank updates only `banks.title`; question ids, history and
  attempts are never touched.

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
- **Progress model** (`ProgressBreakdown`): dark segment = completed mastery
  (`mastered / total * 100`); light segment = initial mastery (answered
  correctly at least once but not mastered, never counting mastered questions
  again); unfilled = remaining. Overall progress = **arithmetic average**
  `(completedPercent + initialPercent) / 2`, never the sum. Example: 45% and
  25% → 35% overall, with bar segments 45% dark, 25% light, 30% unfilled. Empty
  banks report 0 safely. Shown with `LearningProgressSummary` on home, bank
  cards, bank header, statistics and group cards.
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

## 8. Import protocol

- **KQ2** is the default compact format: `{"f":"KQ2","n":"bank","l":"en","q":[
  {"i":"1","t":"question","o":["A","B","C","D"],"a":"A","e":"explanation"}]}`.
  Keys: `f` format, `n` bank name, `l` language (`ar`/`en`/`mixed`; missing `l`
  defaults to `en`, unsupported values are rejected), `q` questions, `i` unique
  id, `t` text, `o` options, `a` exact correct answer text, `e` required
  explanation. Format detection uses explicit signatures (`f:"KQ2"` or legacy
  `format:"KHIARATI_MCQ_V1"`); conflicting markers are rejected and an unrelated
  `f` field on a legacy payload is ignored. Full spec in
  `docs/json-protocol.md`.
- Legacy **`KHIARATI_MCQ_V1`** remains accepted for backward compatibility (same
  fields as before; explanation/topic/difficulty optional, unique options and
  supported `language` values enforced).
- The matching AI prompt is the single `QuestionPrompt.text` in
  `domain/services/question_prompt.dart`, shown verbatim by
  `features/prompts/prompt_screen.dart` together with the KQ2 field dictionary
  and a small valid example. Keep it in sync with the protocol and parser
  whenever either changes; update `docs/ai-prompt.md` too.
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

## 9. Testing

Tests live in `test/{unit,integration,widget,fixtures}`. They are mandatory and
run in CI. Prefer pure unit tests for domain logic; use `sqflite_common_ffi`
(temporary file DB) for repository/migration tests; widget tests must not call
`pumpAndSettle` while an indeterminate progress indicator is on screen (use the
`pumpUntil` helper). Never mark a task done without a passing CI run.
Fixtures `valid_kq2.json` / `valid_kq2_ar.json` are KQ2; `valid_en.json`,
`valid_ar.json` and `mixed.json` remain legacy fixtures for compatibility tests.
Unit, integration and widget tests cover KQ2/legacy parsing and language/format
validation, option-history remapping, learning/mastery rules, prompt text,
Smart Review priority, progress arithmetic (including empty banks), segmented
bar rendering, additive backup merge, provider invalidation, async request
protection and study-session lifecycle behavior.

## 10. Release & CI

- `.github/workflows/android-release.yml` runs on `workflow_dispatch` and on
  `v*` tags: setup → generate android → pub get → l10n sync check → format →
  analyze → test → build the universal APK → artifact → release on tag.
- Signing uses GitHub secrets (`ANDROID_KEYSTORE_BASE64`,
  `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`,
  `ANDROID_KEYSTORE_TYPE`). Without them the APK is debug-signed so forks still
  build. Never commit keys.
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
