# Khiarati (خياراتي) v{{VERSION}}

An offline-first, bilingual multiple-choice study companion.

## Install

1. Download `khiarati-v{{VERSION}}.apk`. It is a universal build that works on
   every phone (all ABIs), so there is nothing to choose.
2. Open the file on the phone and allow installs from this source when asked.
   It installs as an update over an existing Khiarati installation that was
   signed with the same release key, keeping your library and progress.
3. Android {{MIN_ANDROID}} or newer is required.

No internet connection is needed after installation.

## What's new in v{{VERSION}}

- Hardened SQLite compatibility and migrations: schema preflight and fingerprint
  validation protect existing v1–v9 data, reject unsafe or unknown schemas
  before writing, and safely repair complete v9 databases with a lowered
  `user_version`.
- Improved backup and restore merge behavior: mastery calculations use the
  effective restored/current threshold, malformed metadata and preferences are
  rejected safely, and all 18 backed-up tables are covered by ID-remapping and
  repeat-restore tests.
- Tightened KQ2 and legacy import validation with strict format, language and
  field checks, shared persistence validation, enforced payload limits and
  transactional import/group/generated-lecture saving.
- Centralized mastery thresholds to the supported 1–5 range (default 2), added
  two-way mastery reevaluation and made saved default study modes consistent.
- Strengthened Riverpod cache invalidation, serialized settings saves and
  protected quiz, exam and import flows from stale asynchronous results.
- Made release signing fail closed, validated version/release metadata,
  generated exact-APK SHA-256 checksums, rejected debug-signed APKs and verified
  artifact and published-release round-trips.
- Corrected documentation to match schema version 9, all database tables and
  migrations, the backup table inventory and mandatory release signing.
- Verified with the full Flutter test suite, Flutter Analyze, formatting,
  localization synchronization and migration/release-integrity checks in CI.

## What is inside

- Question banks imported from AI-generated compact KQ2 JSON (legacy `KHIARATI_MCQ_V1` still supported).
- Embedded complete KQ2 prompt with full copy button, field dictionary and example.
- Smart Retry, Full Review, Wrong Answers Only, All Questions, Mastered and Needs Practice modes.
- Per-question history, explanations in a dedicated card, and a configurable mastery rule (two correct in a row by default).
- Segmented learning progress bar with arithmetic-average overall progress.
- Subjects, chapters and lectures; materials workspace; AI generation; study tools; timed exams; light/dark themes; Arabic and English interfaces; backup and restore.

## Verify the download

Download `khiarati-v{{VERSION}}.apk` and `SHA256SUMS.txt` from this release,
place them in the same folder, and run:

```
sha256sum -c SHA256SUMS.txt
```

The APK is also validated in CI before publishing: ZIP integrity, Android
manifest and DEX presence, package name, version name/code, zipalign, and the
Android signature. The published release asset is downloaded and re-checked
against the built SHA-256.

## Known limitations

- **This build has not been tested on a physical Android device yet.** The
  automated pipeline validates the APK structure, manifest, version, checksum
  and signature, and the full test suite passes in CI, but manual on-device
  verification is still pending.
- Learning data is stored only on the device and is removed if you uninstall the app.
  Use Settings → Back up data before switching devices.
- Release builds require the project signing credentials; builds without valid signing credentials are rejected by the release workflow.
