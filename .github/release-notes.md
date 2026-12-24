# Khiarati (خياراتي) v{{VERSION}}

**Version name:** `{{VERSION}}`  
**Android versionCode:** `{{VERSION_CODE}}`  
**Release date:** {{RELEASE_DATE}}  
**APK:** `{{APK_NAME}}` — {{APK_SIZE}} bytes  
**SHA-256:** `{{APK_SHA256}}`  
**Build result:** {{BUILD_STATUS}}  
**APK validation:** {{VALIDATION_STATUS}}

An offline-first, bilingual multiple-choice study companion.

## Install

1. Download `{{APK_NAME}}` (universal APK with all ABIs).
2. Open it on the phone and allow installs from this source when asked. It
   installs as an update over an existing Khiarati build signed with the same
   release key.
3. Android {{MIN_ANDROID}} or newer is required.

No internet connection is needed after installation.

## Completed changes in this release

{{CHANGELOG}}

## Validation performed before publication

- `flutter pub get`
- Generated localization sync check (`node tool/gen_l10n.mjs`)
- Dart formatting check for handwritten sources and tests
- `flutter analyze` with zero issues
- Full `flutter test` suite with zero failures or skipped tests
- Release APK ZIP/DEX/manifest validation, package name
  `com.aljerk.khiarati`, versionName/versionCode match, ABIs present,
  zipalign, release signature verification, and SHA-256 checksum verification
- Published GitHub Release asset downloaded again and its checksum compared
  with the validated build

## Known limitations

- The automated pipeline validates the APK, but installation on a physical
  Android device is not performed automatically.
- Backup restoration is additive and matches banks/groups by normalized
  title/name when IDs conflict; existing records are preserved rather than
  overwritten.
- Historical Almarai font files remain unreferenced legacy assets in
  `assets/fonts/`; the bundled interface font is IBM Plex Sans Arabic.
- Manual on-device checks and the tutorial video remain tracked in `TASKS.md`.

## Verify the download

Download `{{APK_NAME}}` and `SHA256SUMS.txt` from this release, place them in
the same folder, and run:

```
sha256sum -c SHA256SUMS.txt
```

The expected SHA-256 is `{{APK_SHA256}}`.
