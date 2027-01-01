# UI/UX Defects Report

Verified by green **Verify Tests run `53120701037`**, commit `88752d5` (Analyze + 647 tests, including widget tests and localization sync).

## Fixed defects
- **Prompt library:** replaced oversized prompt/code block with compact type rows, icons, localized labels and per-row copy action (`PromptScreen`).
- **Home button:** `HomeNavigation` bridge registered by `ShellScreen`; `AppHeader` shows shared Home action on pushed routes; Workspace custom top row includes Home button.
- **Material import placement:** prominent localized Import Questions action at top of Workspace and Subject detail before long content; opens dedicated `MaterialImportScreen`.
- **Dedicated material import flow:** material dropdown, AI-assisted path and manual JSON path; AI screen selects source/type/count, shows page progress, per-page completed/skipped/failed results, questions, uncertain flags/reasons and source quote/page, then saves and navigates directly to destination.
- **Direct post-import navigation:** manual import commit now replaces to the target group editor (if group import) or to the correct bank/study destination based on resource kind/type.
- **Material export:** Workspace export now builds full UTF-8 JSON via pure `buildMaterialExportJson`, saves to user-selected file, falls back to clipboard only with explicit fallback message; reports saved/cancelled/failure accurately.
- **Study tools explanations:** `AiExplainButton` generalized to questions, flashcards and terms; explanation actions added to answer bank/practice, True/False, terms list/practice, flashcards, exam results (browse/quiz already had it); stored explanations remain non-AI and are never overwritten.
- **Bank study controls:** removed misplaced PDF lecture-generation and flashcards actions; added localized Study tools title and resume-generation card.
- **Keyboard:** removed automatic `autofocus` across screens/dialogs/forms.

## Test evidence
- Updated prompt library widget tests (`test/widget/app_widgets_test.dart`) for compact library, complete copy per type, and Arabic RTL.
- Updated import widget tests for direct navigation to group/editor or bank instead of intermediate report/button.
- Existing workspace, navigation, bank, study-tool, lifecycle and localization widget tests passed in CI run `53120701037`.

## Limitations
- No physical-device UI interaction/screenshot verification in Termux; file picker behavior on Android remains device-tested only conceptually, not in this environment.
