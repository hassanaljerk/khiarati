# Generation Problems Report

Verified baseline: green **Verify Tests run `53120701037`**, commit `88752d5`, 647 tests.

## Resolved issues
1. **Stop with no Continue/Cancel:** `AiGenerationStatus.cancelled` added; paused screen exposes Continue and Cancel; cancel keeps saved questions and excludes operation from `incomplete()` list.
2. **Opening an existing bank did not go to it:** `KindBanksScreen._openBank` now opens the actual bank destination by type/resource kind. `BankStudyScreen` shows an optional Resume card for incomplete generation when bank target count exceeds existing questions.
3. **Misplaced bank controls:** Flashcards tool and PDF lecture-generation action removed from Bank Study; section localized as Study tools.
4. **Completion intermediate screen:** completed active run auto-replaces to the generated bank/study destination (`bankDestinationForDetails`), preserving saved data. Completion screen remains for `autoStart:false` history/inspection and supports manual Open bank.
5. **Reusable JSON export:** generation progress offers localized export action; `BankTransferService.exportReusableJson` chooses KQ2 for complete valid MCQ banks and `KHIARATI_BANK_V1` portable JSON for answer-based types. Portable format preserves type, answer text, accepted answers, learning objective, source/target language, dedupe key, explanation, topic and difficulty.
6. **Flashcard placement:** removed bank-level PDF lecture generation and misplaced flashcard tool; generation entry points remain in workspace/generation flow, with dedicated flashcard collection routing via `bank_routing.dart`.
7. **Autofocus/keyboard:** removed all `autofocus: true` occurrences from feature text fields.

## Tests added/updated
- Integration test in `test/integration/ai_generation_service_test.dart`: cancelling a paused operation preserves saved question and clears `operations.incomplete()`.
- Integration test in `test/integration/json_management_test.dart`: KQ2 export for valid MCQ; full DTO round-trip for Arabic fill-in-blank bank into a new bank preserving fields.
- New parser/prompt unit tests in `test/unit/new_tasks_regression_test.dart`.
- Existing generation service, widget, progress, resume, page-processing, retry/recovery tests all passed in CI run `53120701037`.

## Known limitations / not verified
- No live Gemini calls were made.
- Physical-device background/network behavior was not exercised.
- The project explicitly excludes generation-speed targets and thinking-token optimization from this cycle.
