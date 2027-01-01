# Import / Export / Backup Report

Verified by green **Verify Tests run `53120701037`**, commit `88752d5` (Analyze + 647 tests).

## Implemented
- **KQ2 & legacy compatibility preserved:** existing KQ2 and `KHIARATI_MCQ_V1` parsers/tests unchanged in compatibility and passed.
- **Reusable AI question export:** `BankTransferService.exportReusableJson` exports KQ2 for complete MCQ banks and portable `KHIARATI_BANK_V1` for non-MCQ/answer-based banks; UI action added on generation progress.
- **Portable bank metadata/fields:** optional bank `questionType`, `resourceKind`, `targetCount`, and question `answerText`, `acceptedAnswers`, `learningObjective`, `sourceLanguage`, `targetLanguage`, `dedupeKey`; import stays additive/conflict-preserving and never deletes history.
- **AI-assisted material/PDF import:** dedicated page-scoped prompt + strict parser (`material_import.dart`), `MaterialImportService` using existing `SourcePageExtractor`, `AiService`, and `BankTransferService` merge commit; dedicated screens. Missing/unreadable source fails explicitly; image-only/blank-extraction pages are failed with reason rather than inventing content; uncertain answers are flagged; source quote must occur on the page.
- **Manual import navigation:** successful commit navigates directly to group editor or target bank/study destination; preserves destination type and existing group membership behavior.
- **Material file export:** new pure builder exports material metadata, sources, banks, full question fields/options/answers/explanations and flashcards; Workspace action saves a real JSON file via picker with accurate success/cancel/failure fallback.
- **File backup/restore:** existing `JsonManagementScreen` flow already saves full JSON backup to file (with clipboard fallback) and restores from pasted JSON with preview/confirmation/additive merge; updated localized descriptions to state merge/no-overwrite accurately. Added clear `materialImportTitle` action in tool management.
- **Tests:** unit tests for material export Unicode/metadata; prompt/parser tests for material import traceability/uncertainty; integration test for reusable KQ2 and portable full-field round-trip; existing backup/import/parser integration/widget suites passed.

## Limitations / blocked
- **Live AI import** with real Gemini was not executed (no API key/environment).
- **Scanned/image-only PDF OCR** is not available through approved existing dependencies; such pages fail explicitly with extraction reason and are counted in failed pages.
- **Source quote/uncertainty persistence:** shown and validated before save; after save only page number is stored (as topic) because no schema migration/columns were approved. This is recorded as E-053.
- **Physical device** save/open file-picker paths were not manually tested; code compiles/analyzes and logic is unit/integration tested.
