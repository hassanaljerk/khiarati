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

## What is inside

- Question banks imported from AI-generated compact KQ2 JSON (legacy `KHIARATI_MCQ_V1` still supported).
- Embedded complete KQ2 prompt with full copy button, field dictionary and example.
- Smart Retry, Full Review, Wrong Answers Only, All Questions and Mastered review.
- Per-question history, explanations in a dedicated card, and a configurable mastery rule (two correct in a row by default).
- Segmented learning progress bar with arithmetic-average overall progress.
- Statistics, light/dark themes, Arabic and English interfaces, backup and restore.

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

## Notes

- Learning data is stored only on the device and is removed if you uninstall the app.
  Use Settings → Back up data before switching devices.
- If your build is debug-signed, install it only for personal testing.