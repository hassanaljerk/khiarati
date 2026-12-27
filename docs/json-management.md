# JSON question management, subject export and full backup (schema v9)

Access these separate workflows from **Settings → Tools → JSON & data
management**. They do not replace the existing KQ2 import screen.

## 1. Delete questions by JSON (`KHIARATI_DELETE_V1`)

1. Choose the target subject (bank).
2. Paste a JSON document:

   ```json
   { "format": "KHIARATI_DELETE_V1", "questionIds": ["1", "2"] }
   ```

   Identifiers are exact `external_id` values inside the selected subject
   (strings or integers converted to strings). No text/approximate matching.
3. Preview resolves every identifier against that subject only and reports:
   matched questions, unknown identifiers, identifiers that exist only in a
   different subject (never deleted), duplicate identifiers and invalid entries.
4. Deletion requires explicit confirmation.

**Safety:** malformed JSON or wrong format is rejected; identifiers in another
subject are never deleted; matched questions are **soft-deleted**
(`questions.is_deleted = 1`) inside one subject. Rows, ids, `question_stats`,
`attempts`, study-group links, bookmarks, notes and exam snapshots are kept, so
history is preserved. Active lists/statistics hide deleted questions; re-import
of the same `external_id` revives the row with its history.

## 2. Export one subject (`KHIARATI_BANK_V1`)

`BankTransferService.exportBank(bankId)` produces portable JSON containing bank
metadata (title, description, language), chapters (stable export keys), lectures
(chapter key), questions (externalId identity, type `mcq`/`trueFalse`, text,
options, correct answer index/text, explanation, topic, difficulty, lecture key)
and terminology entries. No credentials or secrets are included. The sheet
copies the JSON to the clipboard.

### Re-import / merge policy

`BankTransferService.previewImport` requires `format: "KHIARATI_BANK_V1"` and
`version: 1`, required top-level `chapters`/`lectures`/`questions`/`terms`
arrays, a supported bank language (`ar`, `en`, or `mixed`), unique ids, two or
more unique non-empty options, an exact/consistent correct answer, a known
question type and valid lecture references; invalid entries are counted, never
silently accepted. It then reports new questions, identical existing questions,
conflicting identifiers, new chapters/lectures/terms and invalid entries.

`commitImport` runs in one transaction:
- new subject (matched by trimmed case-insensitive title) is created if absent;
- missing chapters/lectures are created and linked;
- new questions are inserted with their original `externalId` and type;
- an existing active question with identical content is skipped;
- an existing identifier with different content is reported as a **conflict**
  and skipped — existing questions are **never silently overwritten**;
- new terminology pairs are added; identical pairs skipped.

## 3. Full portable backup (`KHIARATI_BACKUP_V1`, schemaVersion 2)

`BackupService.export()` writes a self-describing JSON document with explicit
`schemaVersion: 2`, database `version: 9`, `appVersion`, non-secret
`preferences` (language, theme, mastery threshold, default mode, random order)
and all 18 backed-up tables in parent-before-child order: materials, sources,
banks, chapters, lectures, questions, options, question_stats, attempts,
study_groups, group_questions, notes, bookmarks, terms, flashcards,
flashcard_reviews, exams, exam_questions. The runtime AI operation table
(`ai_generation_operations`) is not included in backups. Export verifies its own
JSON parses. API keys are stored only in `flutter_secure_storage` and are never
in the backup; no passwords, tokens or signing keys are included.

### Restore preview and safe merge

1. Paste or choose a `.json` backup file.
2. The app validates format, version and every row container, then shows a
   preview: new records, identical existing records, conflicting records, and
   whether preferences differ.
3. Confirming runs **merge** restore in one transaction: new rows inserted,
   identical existing rows skipped, conflicting primary keys/identity skipped
   and reported. Existing student data is never replaced by default. Merged
   mastery streak calculations use the backup's valid mastery threshold when
   present, otherwise the current local threshold; malformed preference types
   or invalid schema metadata are rejected as `BackupException` before writes.
4. Any database error (for example a broken foreign key) rolls back the whole
   transaction and reports failure, keeping the pre-restoration state.
5. After commit, non-secret preferences are applied and the UI refreshes.
6. Old V1 documents without `schemaVersion`/`preferences` are still accepted
   and treated as schema version 1.

The explicit "Reset all data" workflow remains separate and destructive by
confirmed design.
