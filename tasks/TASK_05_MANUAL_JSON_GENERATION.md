# TASK_05 — Manual JSON Generation

## Objective
Create a separate manual JSON workflow under Generate Questions: choose type →
real prompt + copy + JSON paste/validate/import with correct destination.

## Relevant files / screens
- New `lib/features/generation/manual_json_screen.dart` (or combined screen)
- `lib/features/prompts/prompt_screen.dart`,
  `lib/domain/services/prompt_templates.dart`, `import_examples.dart`
- `lib/features/import_questions/import_screen.dart`
- `lib/domain/services/import_parser.dart`, `import_models.dart`
- `lib/data/services/import_service.dart`
- `lib/features/subjects/subject_style.dart` (question type mapping)
- `lib/app/router.dart`, `lib/l10n/*.arb`

## Required behavior
- From GenerateQuestionsScreen → Manual JSON → type selection only (no AI
  source picker or AI generation settings). Use real `PromptContentType` values
  and existing prompt library; do not invent generic templates.
- Prompt+JSON screen displays ready-to-use prompt for selected type, copy
  action (clipboard + local snackbar), clearly labelled JSON paste area,
  paste/clear, validate action, preview/issues and Import action via existing
  strict parser/import service. Preserve KQ2 default and legacy
  `KHIARATI_MCQ_V1` compatibility and validation rules.
- Destination resolution: if opened with existing bank context preserve it;
  otherwise require/select subject destination without silently picking an
  arbitrary subject; ensure bank is associated with selected subject and
  selected type (create/reuse appropriate bank through existing repository/
  import service; no duplicate banks where single-type bank exists). Avoid
  introducing AI source-selection/settings into this path.
- Keep `/prompt` and `/import` routes compatible (may be reused/pushed).
- Clear success/report and failure states; do not save invalid results.

## Must not change
- Strict import parser rules, history preservation/re-import semantics, schema,
  existing KQ2 protocol/doc; do not hardcode manual prompts separately.

## Acceptance criteria
- Manual path has type-only first step; shows real prompt, copy works, paste/
  validate/import works; correct subject/type destination; legacy compatible.

## Required tests / verification
- Widget tests: manual flow type selection → prompt/JSON screen; shows type
  prompt; copy; validation/import; destination subject/type correct; wrong
  context preserved; invalid JSON rejected.
- Preserve existing import parser/import screen tests; update route tests.

## Dependencies
TASK_00, TASK_02, TASK_03.
