# Repository audit and implementation notes (2026-12-22)

This audit was performed on `hassanaljerk/khiarati` (branch `redesign-ui`, based
on `main` at `2c652bd`, v0.6.2) before and during the unified implementation.

> **Historical schema note:** This document preserves the 2026-12-22 audit
> record, when SQLite schema version 6 was current. The current Khiarati schema
> is version 9; see `AGENTS.md` and `README.md` for the current table and
> migration inventory. Historical findings below are retained as originally
> written.

## 1. Architecture (as found)

- **Platform:** Flutter (CI uses stable 3.50.3), Android target generated in CI
  by `tool/configure_android.mjs`; `android/` is not committed.
- **Entry point:** `lib/main.dart` opens the local SQLite database and loads
  settings, then starts `KhiaratiApp` in `lib/app/app.dart`.
- **Local storage:** SQLite via `sqflite` (`lib/data/database/app_database.dart`)
  — there is **no Supabase, no backend, no account or authentication** in the
  project. No Supabase schema/table/policy was modified.
- **State management:** was Riverpod 2; migrated to **Riverpod 3** in a separate
  commit, with `go_router` for routing and `http` for AI requests.
- **Architecture pattern:** Clean-Architecture-lite: `domain/` pure entities and
  services, `data/` database/repositories/services, `features/` UI, `core/`
  theme/constants/widgets, `l10n/` ARB-generated localizations.
- **Tests/CI:** `test/unit`, `test/integration` (real SQLite via
  `sqflite_common_ffi`), `test/widget`; `.github/workflows/android-release.yml`
  runs l10n sync, format, analyze, tests and universal APK build on
  `workflow_dispatch` and `v*` tags. No tag/release was created for this work.
- **Design:** mockups in `docs/design/*.dc.html` (17 HTML mockups); approved
  visual language: Arabic-first RTL, IBM Plex Sans Arabic, Lucide icons, no
  Material 3, light and dark themes, flat surfaces, floating only bottom bar,
  answer options and subject tool tiles, square dark question box (radius 8).

## 2. Existing features discovered (preserved and extended)

| Feature | Files (main) | Data | Disposition |
| --- | --- | --- | --- |
| KQ2 + legacy KHIARATI_MCQ_V1 import | `domain/services/import_parser.dart`, `import_service.dart`, `features/import_questions/` | `banks`, `questions`, `options` | Preserved; duplicate/history policy unchanged; soft-deleted IDs revive safely on re-import |
| Banks/subjects, rename/delete | `bank_repository.dart`, `features/question_banks/banks_screen.dart` | `banks` | Preserved; UI redesigned as Subjects; soft-delete is separate from bank delete |
| Learning engine/mastery | `domain/services/learning_engine.dart`, `learning_repository.dart` | `question_stats`, `attempts` | Preserved unchanged; history append-only |
| Question modes & Smart Review | `question_selector.dart`, `smart_review.dart`, `option_shuffler.dart` | shared stats | Preserved; MCQ selection excludes the new True/False type |
| Study groups | `study_group_repository.dart`, `group_editor_screen.dart` | `study_groups`, `group_questions` | Preserved; membership reads exclude soft-deleted questions |
| Explanations/segmented progress | `explanation_card.dart`, `segmented_progress_bar.dart` | derived | Preserved |
| Prompt library | `question_prompt.dart`, `prompt_screen.dart` | static | Preserved |
| Settings/backup/reset/about | `settings_screen.dart`, `backup_service.dart` | prefs + DB | Backup upgraded to schema v2 with preview/merge; all previous settings kept |
| Onboarding | `onboarding_screen.dart` | prefs | Preserved |

## 3. Data model (as of the 2026-12-22 audit; historical schema version 6)

`banks` (subjects) → `chapters` → `lectures` → `questions` (`lecture_id` nullable,
`question_type` `mcq`/`trueFalse`, `is_deleted` soft-delete flag) → `options`.
History: `question_stats` (PK question_id) and append-only `attempts`.
Organizational: `study_groups` + `group_questions`.
Content/tools: `notes` (subject, optional chapter/lecture/question),
`bookmarks` (question_id unique), `terms` (bilingual Arabic/English),
`flashcards` + `flashcard_reviews` (own progress), `exams` + `exam_questions`
(separate exam history with question snapshots).
Preferences: non-secret settings in `shared_preferences`; Gemini API key only in
`flutter_secure_storage` (per provider key name, never exported).

Migrations are additive and forward-only: v2 groups, v3 curriculum, v4 notes and
bookmarks, v5 terms, v6 question type/soft delete, note relations, flashcards
and exam history. No table or history row is dropped by a migration.

At the time of this audit the schema ended at version 6. Subsequent additive
migrations v7–v9 extended the schema; the current version-9 table and migration
inventory is documented in `AGENTS.md` and `README.md`.

## 4. Migration and data-preservation decisions

- **JSON question deletion is a soft delete** (`is_deleted = 1`): rows,
  identifiers, `question_stats`, `attempts`, study-group links, favorites,
  notes, generated/exam snapshots remain stored; active queries (banks
  overviews, statistics, study plans, lists) filter `is_deleted = 0`. Re-import
  of a soft-deleted `externalId` revives the same row and history.
- **Exams do not write to practice history.** The timed exam stores its own
  attempt and question snapshots (`exams`, `exam_questions`), so ordinary
  mastery/accuracy/attempt statistics are not altered by examinations.
- **Generated questions are never inserted silently:** PDF → Gemini → KQ2
  validation → review/edit/delete → single transaction saving the chapter,
  lecture and approved questions.
- **Custom flashcards** have their own review stats, while auto cards derived
  from MCQs reuse the shared question history.

## 5. Known limitations of the audit

- No on-device Flutter SDK in the authoring environment; compile/test/build
  verification is exclusively through GitHub Actions.
- No real Gemini API key was available for live API verification; see
  `docs/ai-integration.md`.
- No backend proxy exists in this repository; see the proxy evaluation in
  `docs/ai-integration.md`.
