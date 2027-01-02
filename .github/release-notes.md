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

- Reorganized Home, Subjects, Workspace, Study Tools and the central AI
  generation entry, with consistent routing, dialogs, RTL/LTR layouts, daily
  review, mistakes notebook, statistics and bank-aware study tools.
- Added question-type-specific prompt rules and validation for multiple choice,
  true/false, fill-in-the-blank, open-ended Q&A, terminology, definitions,
  understanding/analysis and flashcards, plus shared rules and review-sample
  export.
- Expanded AI generation with knowledge maps, persisted plans and drafts,
  streaming and parallel pipelines, accurate/fast modes, verification,
  operation metrics, pipeline controls and safer stop/retry handling.
- Added PDF source text extraction and persisted material sources, page
  extraction storage and reuse, bounded page concurrency, deterministic cache
  keys, truthful page-progress recovery and asynchronous SHA-256 fingerprinting.
- Improved PDF previews to refresh after extraction, load files and fingerprints
  asynchronously, avoid UI-thread hashing, and guard ready-cache replacement and
  duplicate Start operations.
- Fixed generation and source pipeline defects including PDF definitions and
  terminology handling, content/progress separation, allocation and stop/fatal
  error paths, quote handling, asynchronous progress and duplicate-draft
  accounting.
- Expanded AI and material import/export workflows, repaired bank-routing and
  navigation edge cases, and broadened automated regression coverage.
- Verified with Flutter formatting, generated localization synchronization,
  Flutter Analyze and the full 731-test suite in CI.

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
