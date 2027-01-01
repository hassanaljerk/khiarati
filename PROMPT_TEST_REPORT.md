# Prompt Test Report — 2026-12-31 / 2027-01-01

## Scope
All eight Study Tools prompts share `PromptTemplateLibrary`; internal generation and copied external prompts use the same settings/schema library.

## Deterministic tests actually executed in CI
Verified by green **Verify Tests run `53120701037`** on commit `88752d5` (format, localization sync, Analyze, **647 tests**):

- Existing prompt/template/parser suites cover all eight tools, KQ2 and legacy protocols, Arabic/English output, page-by-page prompts, and global rules.
- New `test/unit/new_tasks_regression_test.dart` verifies:
  - True/False response schema requires `explanation`.
  - English terminology schema requires `source_language`, `target_language`, `accepted_answers`.
  - A valid deterministic fixture parses for each of the 7 `AiQuestionType` values, plus the separate flashcard parser fixture (front/back/explanation/objective).
  - Parser rejects missing/empty `learning_objective`, malformed/non-string `accepted_answers`, and terminology metadata not exactly `ar`→`en`.
  - Material-import prompt includes page context and traceability/uncertainty fields; parser accepts a valid uncertain item and rejects wrong page or invented source quote.
  - AI explanation prompts include stored answers/explanations for question-answer questions and flashcards; terminology prompt available via shared API.
- Widget tests verify the compact prompt library lists types, copies the complete MCQ prompt and a distinct True/False prompt, and follows Arabic RTL.

## What was fixed
- Added required explanation to True/False prompt/schema; aligned parser requirement.
- Terminology requires exact source/target language and strict non-empty string list of accepted answers.
- Fill-in-the-blank prompt no longer claims an unsupported explanation field.
- Replaced the single huge prompt view with compact per-type rows and adjacent copy buttons; settings remain editable.

## Honest limitations / not verified
- **Live Gemini prompt-quality execution was not run** (no API key/environment). Deterministic fixtures prove parser/schema contracts only; they do not prove live model output quality.
- No claim is made that deterministic string checks prove semantic quality.
