# Khiarati — خياراتي

An offline-first, bilingual (Arabic / English) study companion. Turn AI-generated
or PDF-derived questions into subjects, chapters and lectures with smart,
mastery-based review sessions — stored on your device. Only the optional AI
question generation sends material to the provider whose API key you supply.

<p align="center"><em>Khiarati · خياراتي · “my choices”</em></p>

---

## Purpose

Studying from lecture notes, slides and textbooks is slow. The intended workflow:

1. Upload your material to any AI assistant (PDF, Word, PowerPoint, images…).
2. Copy the built-in prompt from **Import → Question generation prompt**; it
   asks for the compact **KQ2** JSON format (`"f": "KQ2"`).
3. Copy the JSON the assistant returns.
4. Open Khiarati → **Import questions**.
5. Paste, validate, review the full preview (including the editable bank name),
   and import.

Legacy **`KHIARATI_MCQ_V1`** payloads remain supported for backward
compatibility.

The questions then live on the device and are reviewed with a learning engine
that tracks per-question history and mastery. No account, no server, no network
required after install.

## Features

- **Subjects > chapters > lectures** — organize each subject (bank) into
  chapters and lectures with real progress per lecture, plus lecture-scoped
  study. Existing banks and learning history are preserved by an additive
  migration.
- **Flashcards, error notebook, notes and bookmarks** — flip-card practice that
  records real answers, every missed question with mistake counts, per-subject
  notes and bookmark toggles in Browse.
- **True/False practice** — judge proposed answers derived from your questions,
  with immediate feedback, explanations and recorded history.
- **Timed exams and results** — choose question count and duration, navigate
  freely, auto-submit on timeout, then see score, per-topic bars and a
  wrong-answer review.
- **Terminology writing** — practice English/Arabic terms with per-letter
  green/red boxes by position, the correct spelling and mistake hints.
- **Smart revision & readiness** — a home dashboard with today's cross-subject
  Smart Review, exam readiness, mastery, weak topics and a 7-day chart.
- **PDF lecture generation with your own Gemini key** — pick a PDF, choose
  question count and difficulty; the app calls Gemini **directly from the
  device** (no proxy/server; default `gemini-3.8-flash`, verified alternatives
  `gemini-3.6-flash` and `gemini-3.5-flash-lite`; see
  `docs/ai-integration.md`) using a key stored per device user in
  `flutter_secure_storage`. Settings has separate **Validate API key** and
  **Test model generation** checks plus optional **Explain with AI**. Generated
  KQ2 questions (validated against a JSON schema and the strict parser) must be
  reviewed, edited or deleted before saving into a lecture. Keys are never
  hardcoded, logged, backed up or committed. A client-held API key cannot be
  guaranteed secret and may be extracted from the device; restrict keys in
  Google Cloud where supported.
- **Home study tools + All Subjects** — flashcards, error notebook, notes,
  bookmarks, True/False, terminology writing, timed exams, smart review and
  Progress are reachable from Home; each asks for a subject or **All Subjects**
  (combined view preserving each item's source subject).
- **Custom flashcards & distinct True/False type** — create/edit your own
  flashcards with persisted review stats, and create stored True/False
  questions practiced in their dedicated screen and excluded from MCQ sessions.
- **Timed exam history** — exams are stored separately from ordinary practice
  attempts, with results by topic, wrong-answer review and recent-exam history.
- **JSON management & safe backup** — separate exact-id JSON question deletion
  (soft delete preserving history), subject export/re-import
  (`KHIARATI_BANK_V1`) with validation/conflict preview, and schema-versioned
  full backup preview/merge restore with rollback, preferences and legacy
  compatibility. See `docs/json-management.md`.
- **Redesigned UI** — no Material 3, RTL first, light and dark themes, IBM Plex
  Sans Arabic, Lucide icons, flat borderless surfaces and floating capsules only
  where the approved mockups in `docs/design/` place them.
- **KQ2 import** — the compact default format (`f`, `n`, `l`, `q`, `i`, `t`,
  `o`, `a`, `e`) with exact correct-answer matching, required explanations,
  unique ids and at least two unique options. Legacy `KHIARATI_MCQ_V1` payloads
  are still accepted.
- **Import review** — paste JSON, validate, preview every valid question with
  its text, options, marked correct answer and explanation, then import.
  Choose whether to import into the current bank, a new bank or directly into an
  existing **study group**; new, existing and already-grouped questions are each
  reported. Malformed questions are reported with their number and id, never
  silently dropped. Markdown fences are handled.
- **Bank naming** — the suggested `n`/title name is editable before a new bank
  is created and a non-empty name is required. Existing banks can be renamed
  without touching questions or learning history. A duplicate bank name triggers
  a warning and an offer to import into the existing bank.
- **AI question generation** — dedicated flow: choose a material, one of seven question types (plus Flashcards as an eighth prompt-library content type), a custom count (batched automatically), difficulty and output language; PDF or pasted text source; direct Flutter-to-Gemini with the student key; real staged progress screen with elapsed time/counts/model; automatic single-type bank creation under the material; strict validation and cross-session/material duplicate prevention with resume after failures. See `docs/ai-generation.md`.
- **Materials** — highest library level above single-type banks; browse materials first, then their banks (existing banks keep all history as one-bank materials).
- **Prompt library** — complete tool-agnostic prompts for Multiple Choice,
  True/False, Fill in the Blank, Open-ended Q&A, English Terminology Extraction,
  Definitions, Understanding and Analysis, and Flashcards. The same embedded
  templates power internal Gemini generation and the dynamic **Copy prompt**
  screen (Import screen and Settings → Tools); MCQ copy remains importable KQ2.
- **Explanations** — every explanation appears in a reusable titled container
  (Explanation / الشرح) with a lightbulb icon and soft rounded background: while
  answering, in the session review, in Browse questions and in the import
  preview.
- **Smart Review** — prioritises mistakes (repeated mistakes first), then new
  questions, then questions answered correctly but not yet mastered (least
  recently seen first), with mastered questions kept out of Smart Retry.
- **Independent mastery indicators** — dark bar = full mastery, light bar =
  principle mastery (answered correctly at least once, including mastered
  questions). The two are fully independent (both can reach 100%; one never
  subtracts from the other); the combined percentage is their arithmetic
  average. Shown on home, subject cards/headers, statistics and study groups.
- **Six review modes** — Smart Retry, Full Review, Wrong Answers Only, All
  Questions, Mastered, Needs Practice (wrong or never attempted; questions you
  always answer correctly are hidden) — with sequential or random order.
- **Shuffled answer options** — each study session displays every question's
  options in a fresh random order, so the correct answer is not always first.
  History still stores the canonical option, so browse and later sessions agree.
- **Study Groups** — divide any bank into named groups (optional description,
  colour and icon), assign questions (a question may be in several groups), move
  questions between groups, reorder them, and study one group at a time. Each
  group card shows its question count, attempted count, mastery and last-studied
  date. Full-bank study is always still available.
- **Browse questions** — a read-only list of every question with the correct
  answer, explanation, difficulty, your last answer and your status, with search.
- **Session review** — after finishing, expand each answer to compare your
  choice with the correct one.
- **Learning engine** — per-question attempts, correct/incorrect counts,
  consecutive-answer streaks, mastery (two correct in a row by default), last
  answer, accuracy and dates. History is never erased.
- **Statistics** — totals, mastery, accuracy, overall segmented progress, a
  7-day activity chart, per-bank segmented progress and your most-missed
  questions.
- **Banks** — create, import, search, sort, rename, delete, each with its own
  segmented progress and average overall progress.
- **Backup & restore** — export the whole library to JSON (clipboard) and
  restore it after validation.
- **Themes** — light, dark or system, following the approved flat, borderless
  redesign with capsule buttons and dark square question boxes.
- **Languages** — Arabic (RTL) and English (LTR), switchable at runtime.
- **Welcome tour** — a polished, theme-aware introduction on first launch with
  skip/next controls, animated page dots and developer credit. Replay it from
  Settings → About.

## Author

**حسن الجرك — Hassan Aljerk**

Khiarati is designed and developed by Hassan Aljerk. The name is shown in
Settings → About and on the welcome tour.

## Supported languages

Interface: **العربية** and **English**. Content: any language; each question is
stored and displayed in its original script and is never translated.

## Architecture

Clean-Architecture-lite with Riverpod 3, go_router, http, freezed_annotation
(freezed/build_runner available) and SQLite via `sqflite`. Fonts: IBM Plex Sans
Arabic (OFL). No Material 3.

```
lib/
  main.dart            opens the DB, loads settings, starts the app
  app/                 MaterialApp + all provider wiring
  core/                constants, theme, utils, reusable widgets
  data/                database, repositories, services
  domain/              entities + pure services (learning engine, selector, Smart Review, parser, prompt)
  features/            onboarding, home, question_banks, quiz, exam, study_tools, lecture_generation, import_questions, prompts, statistics, settings, shell
  l10n/                ARB files + generated localizations
```

The learning rules, mode selection and JSON validation are pure Dart in
`domain/services/` and are unit-tested independently of the UI.

## Project structure

```
khiarati/
  AGENTS.md  TASKS.md  README.md
  pubspec.yaml  analysis_options.yaml
  assets/branding/  assets/fonts/
  android_assets/                 generated launcher icons (committed)
  lib/  test/  docs/
  tool/gen_l10n.mjs               ARB -> Dart
  tool/gen_branding.mjs           logo + icons (dependency-free PNG encoder)
  tool/configure_android.mjs      applies label/icons/signing in CI
  .github/workflows/android-release.yml
```

## Setup

Requires a Flutter SDK (stable, ≥ 3.22) with Android tooling.

```bash
flutter pub get
node tool/gen_l10n.mjs        # regenerate localizations from the ARB files
node tool/gen_branding.mjs    # regenerate brand PNGs (only if the logo changes)
flutter run
```

> The development machine this repository is maintained on has no Flutter SDK;
> `node tool/gen_l10n.mjs` is the only generation step that must be run by hand
> after editing an ARB file (its output is committed).

## Development commands

```bash
flutter analyze
flutter test --reporter expanded
dart format lib test
flutter build apk --release
```

## Question JSON format — KQ2

Full specification: [`docs/json-protocol.md`](docs/json-protocol.md). Minimal
example:

```json
{
  "f": "KQ2",
  "n": "Human Anatomy",
  "l": "en",
  "q": [
    {
      "i": "1",
      "t": "Which organ pumps blood throughout the body?",
      "o": ["Liver", "Heart", "Lung", "Kidney"],
      "a": "Heart",
      "e": "The heart pumps blood throughout the body through the circulatory system."
    }
  ]
}
```

Keys: `f` format (`KQ2`), `n` bank name, `l` language (`ar`/`en`), `q`
questions, `i` unique id, `t` question text, `o` options, `a` exact correct
answer, `e` required explanation. Legacy `KHIARATI_MCQ_V1` payloads are still
accepted.

## Import instructions

1. Open **Import → Question generation prompt** and tap **Copy prompt**; it
   shows and copies the complete KQ2 prompt, every key's meaning, and a small
   valid example.
2. Send that prompt with your material to any AI assistant and copy the JSON it
   returns.
3. In Khiarati, tap **Import questions** (Home or Banks).
4. Tap **Paste from clipboard** (or paste manually).
5. Under **Import destination**, keep the bank only, or choose **Study group**
   and pick an existing group. The preview then shows how many questions are
   new, how many already exist and how many are already in the group.
6. Tap **Validate**. Review every question, its options, the marked correct
   answer and the explanation. For a new bank, edit the suggested **Bank name**
   if you want; a duplicate name warns before creating another bank.
7. Tap **Import**. The bank appears immediately, and the questions are already
   inside the selected group — no manual assignment needed.

Re-importing to the same bank updates changed questions in place and preserves
all learning history; a changed question loses mastery but keeps its attempts.
Existing questions are linked to the selected group without creating copies, and
questions already in the group are reported as already present. Renaming a bank
from the Banks list never changes its questions or history.

## Database behaviour

- Store of record: SQLite (`khiarati.db`), schema version 9, foreign keys on.
- Tables (19): `materials`, `sources`, `banks`, `questions`, `options`,
  `question_stats`, `attempts`, `study_groups`, `group_questions`, `chapters`,
  `lectures`, `notes`, `bookmarks`, `terms`, `flashcards`, `flashcard_reviews`,
  `exams`, `exam_questions`, `ai_generation_operations`.
- AI API keys live only in `flutter_secure_storage` per provider/device user;
  they are never part of the database, backups or source code.
- Study groups are organizational: `group_questions` is a many-to-many join, and
  a question shared by several groups keeps a single progress record.
- Deleting a bank cascades to bank-owned rows:
  questions/options/stats/attempts/bookmarks, chapters/lectures, notes, terms,
  flashcards/reviews, and study groups/memberships. Exam history is retained
  separately, and `ai_generation_operations` rows are kept with `bank_id` set to
  NULL.
- Migrations are forward-only and additive:
  - v3 adds curriculum (`chapters`, `lectures`, `questions.lecture_id`).
  - v4 adds `notes` and `bookmarks`.
  - v5 adds bilingual `terms`.
  - v6 adds the stored True/False type, soft-delete flag, note chapter/question
    links, custom flashcards/reviews, and separate exam history.
  - v7 adds the `materials` hierarchy (`banks.material_id`,
    `banks.question_type`), generated-question columns (`answer_text`,
    `accepted_answers`, `learning_objective`, `source_language`,
    `target_language`, `dedupe_key` with a per-bank partial unique index), and
    `ai_generation_operations`; existing banks become one-bank materials.
  - v8 adds material workspace source fields (`source_kind`, `source_text`,
    `source_file_name`, `source_file_path`), `banks.resource_kind`, and
    `ai_generation_operations.source_remote_uri`/`resource_kind`.
  - v9 adds `materials.icon`, `banks.target_count`, and the `sources` table;
    legacy material source fields are copied forward into `sources`.
  No migration drops learning history.
- `Settings → Back up data` writes a `KHIARATI_BACKUP_V1` JSON document
  (schemaVersion 2, preferences and the 18 backed-up tables listed in
  `docs/json-management.md`, no secrets) and saves/copies it. `Restore` validates
  and previews new/existing/conflicting records, then merges safely in one
  transaction (rollback on failure) without overwriting existing data; legacy V1
  backups remain accepted. Runtime `ai_generation_operations` state is not
  included in backups.

## Testing

```bash
flutter test
```

- `test/unit` — learning engine, question selection, JSON parser, Smart
  Review, progress/readiness, terminology spelling, True/False items, exam
  scoring, AI request builders and key masking.
- `test/integration` — real SQLite via `sqflite_common_ffi`: import, history
  preservation, migrations v1→v9 and compatibility repairs, curriculum, study
  tools, terms, weak topics, generated-lecture saving and backup/restore.
- `test/widget` — English LTR and Arabic RTL home, onboarding, settings, quiz
  and import flows.

## Android APK build

The release build expects an Android project. `android/` is not committed; CI
generates it:

```bash
flutter create --platforms=android --org com.aljerk --project-name khiarati --no-pub /tmp/scaffold
cp -R /tmp/scaffold/android ./android
node tool/configure_android.mjs
flutter build apk --release
```

`tool/configure_android.mjs` sets the localised app name and INTERNET
permission (plus the https VIEW query used by the key-setup link), installs the
generated launcher/adaptive icons, requires and applies release signing from the
`ANDROID_KEYSTORE_*` environment variables, enables R8 minification and
resource shrinking, and adds a Maven mirror for CI. Missing signing credentials
or an undecodable keystore fail configuration clearly; a keystore that cannot
sign fails the build, and release builds never fall back to debug signing.

## GitHub Actions workflow

`.github/workflows/android-release.yml` runs on pushes to `redesign-ui`, on
`v*` tags, and on manual `workflow_dispatch`:

1. set up JDK 17 and Flutter (stable);
2. generate and configure the Android project, including mandatory release
   signing;
3. `flutter pub get`, verify localizations are in sync, check formatting;
4. `flutter analyze` and `flutter test`;
5. verify release metadata/version consistency with
   `node tool/verify_release.mjs`;
6. build the universal release APK;
7. validate the built APK (ZIP integrity/EOCD, `AndroidManifest.xml` and DEX
   files, package name `com.aljerk.khiarati`, version name/code, `zipalign`);
8. write `SHA256SUMS.txt` for the exact versioned APK, render and check the
   release notes, verify the checksum with `sha256sum -c`, and reject
   debug-signed APKs using `apksigner`;
9. upload the exact APK and checksum as a workflow artifact, then download it
   again and verify byte-for-byte equality, SHA-256 and ZIP integrity;
10. on a matching `v*` tag, publish a GitHub Release with the verified APK,
    `SHA256SUMS.txt` and notes, then download the published release assets again
    and verify byte-for-byte equality, SHA-256, ZIP integrity and `apksigner`
    signature.

Release signing is mandatory. The workflow reads `ANDROID_KEYSTORE_BASE64`,
`ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD` and
`ANDROID_KEYSTORE_TYPE` from repository secrets (`ANDROID_KEY_PASSWORD` defaults
to the store password when omitted; `ANDROID_KEYSTORE_TYPE` defaults to
`PKCS12`). Missing credentials or an undecodable keystore fail configuration
clearly; debug-signed APKs are rejected, and release secrets must never be
committed.

## Release instructions

Versioning follows semantic releases: patch updates `1.0.1`, `1.0.2`, …;
feature updates `1.1.0`, `1.2.0`, …; major updates `2.0.0`, …. The build number
after `+` is the Android `versionCode` and is always incremented, never reset
(v1.0.0 uses `1.0.0+3001` after v0.6.2's `3000`).

```bash
# bump version in pubspec.yaml and AppConstants.appVersion, commit, then
git tag v1.0.0
git push origin v1.0.0
```

The tag push runs the workflow and creates the release with the verified APK
attached. The tag must match the pubspec version or the workflow fails. To
build without releasing, run the workflow manually from the Actions tab (it
produces a workflow artifact ZIP containing the APK and `SHA256SUMS.txt`, not a
release and not an installable file itself).

## License

MIT — see [LICENSE](LICENSE). Bundled fonts are OFL-licensed
(`assets/fonts/OFL.txt`).
