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

- Hand-ported the v1.0.1 fixes onto the redesigned Cloud UI and schema v9:
  hardened KQ2/legacy import validation, additive 18-table backup merge,
  re-import option-history remapping, study-group integrity checks, saved
  default study mode for bank and group sessions, mastery promotion/revocation
  when the threshold changes, statistics empty-state actions, Riverpod cache
  invalidation, and stale async quiz-load protection.
- Made schema v3–v9 migrations idempotent so databases whose `user_version` was
  lowered to 2 by v1.0.1 migrate safely: existing `material_id` values are
  preserved, materials/sources are never duplicated, and banks with NULL
  `material_id` each receive their own material.
- Added regression coverage for migrations, backups, study groups, mastery,
  re-import, provider invalidation, parser validation, quiz async races,
  session lifecycle, localization and theme consistency.
- Completed the A–I UI audit: guided generation flow (subject → sources → icon
  type grid → count/difficulty/bank name), subject type containers → banks +
  create from source/import, home last/unfinished banks, mastery-coloured bank
  tiles, expanded subject icons, fuller containers and floating options, plus
  motion/chart/sheet integrations (`flutter_animate`, Rive, Lottie, staggered
  grid, page indicator, `fl_chart`, `smooth_sheets`, `shimmer`).

## What is inside

- Question banks imported from AI-generated compact KQ2 JSON (legacy `KHIARATI_MCQ_V1` still supported).
- Embedded complete KQ2 prompt with full copy button, field dictionary and example.
- Smart Retry, Full Review, Wrong Answers Only, All Questions and Mastered review.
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
