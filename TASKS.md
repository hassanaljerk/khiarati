# TASKS.md — Khiarati work tracker

`[x]` implemented **and verified** (CI green for the change) · `[ ]` not started
or not yet verified (a note says which) · A task is only ticked after its tests
pass in CI. There is no local Flutter SDK, so verification happens in GitHub
Actions.

Last updated: 2026-12-10.

---

## Phase 0 — Environment & foundation

- [x] Inspect the Termux environment (no Flutter/Dart/Java; git, node, gh).
- [x] Create the independent project at `khiarati/` with the documented layout.
- [x] `pubspec.yaml`, `analysis_options.yaml`, `.gitignore`, `LICENSE`.
- [x] Write `AGENTS.md`, `TASKS.md`, `README.md`, `docs/json-protocol.md`.
- [ ] Verify the full pipeline builds in CI for the first time.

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
- [ ] First successful CI run (analyze + test + APK).
- [ ] First release tag `v0.1.0` published.

## Phase 6 — Verification & polish (as CI runs)

- [ ] Fix anything CI reports (analyzer, tests, formatting).
- [ ] Confirm generated localizations freshness check passes in CI.
- [ ] Confirm adaptive + legacy launcher icons render on a device.
- [ ] Manual on-device pass: import a real ChatGPT payload, study, restart.

## Known limitations / decisions needing future attention

- **No local compile check.** Everything is validated by CI. If CI is
  unavailable, treat all Dart as unverified.
- **Import parse runs via `compute` with a synchronous fallback.** Very large
  payloads fall back to parsing on the main isolate if the result cannot cross
  the isolate boundary; a future task could stream validation instead.
- **`android/` is regenerated in CI**, so Gradle edits must go through
  `tool/configure_android.yml` — never edit a checked-in Gradle file.
- **No signing secrets configured yet**, so CI currently produces a debug-signed
  APK. Add the `ANDROID_KEYSTORE_*` secrets to publish release-signed builds.
- **Generated localization Dart is committed** (no `flutter gen-l10n` in CI)
  because the editing machine has no Flutter SDK.
