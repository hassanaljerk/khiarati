# TASK_03 — Central Generation Entry and AI Generation Flow

## Objective
Provide one primary Generate Questions entry with exactly two paths (AI and
Manual JSON) and implement the approved AI sequence preserving context and
existing generation backend.

## Relevant files / screens
- New `lib/features/generation/generate_questions_screen.dart`
- `lib/features/subjects/choose_subject_screen.dart`
- `lib/features/subjects/new_subject_screen.dart`
- `lib/features/subjects/type_grid_screen.dart`
- `lib/features/subjects/source_pick_screen.dart`
- `lib/features/subjects/setup_screen.dart`
- `lib/features/ai_generation/ai_generation_screen.dart`,
  `generation_progress_screen.dart`
- `lib/features/subjects/subject_source_actions.dart`,
  `source_picker_sheet.dart`
- `lib/data/services/ai_generation_service.dart`,
  `lib/domain/entities/ai_generation_request.dart`
- `lib/app/router.dart`, `lib/l10n/*.arb`
- `test/widget/generation_wizard_test.dart`, new navigation tests

## Required behavior
- Home Generate Questions opens `GenerateQuestionsScreen` with exactly two
  clear paths: AI Question Generation and Manual JSON Generation. No other
  generation entry point in primary navigation.
- AI flow sequence: Choose Subject (existing or Add New Subject) → Choose
  Question Type → Select Sources (only selected subject's sources; add/import
  source supported) → Generation Settings → Generate → progress/results/save.
  New subject created inside flow preserves context and goes to type selection.
- Type selection lists existing supported generation types (`kGenerationKinds`);
  source picker carries kind and goes to Setup; Setup carries material, kind,
  selected sources. `SourcePickScreen` without kind remains compatible by
  going to TypeGrid.
- Settings include question count, difficulty, output language (Same as Source
  default, Arabic, English), bank name, existing translation direction; keep
  existing validation/defaults.
- Same-as-source resolves language without translation/new facts; preserve
  explicit Arabic/English translation option. Document PDF native constraint.
- Preserve Gemini integration, API key handling, templates, validation, error
  handling, progress, incremental saving, stop/resume, duplicate prevention,
  and validate-before-save behavior. Do not create duplicate/empty banks;
  reuse selected subject/type bank per existing service rules.
- Remove/retire duplicate generation shortcuts in Subject detail/Workspace
  (contextual shortcuts route through central flow with context).
- After save, progress screen provides path to saved bank.

## Must not change
- `AiGenerationService` core generation pipeline rules (except supporting
  same-as-source resolution), schema, file-first parts, thinking levels,
  metrics, D1–D8 fixes.
- No fake generation placeholders; no new API providers/dependencies.

## Acceptance criteria
- Generate Questions shows exactly two paths; AI flow follows approved order
  and carries subject/type/sources/settings end-to-end.
- New/existing subject paths work; output language default is Same as Source.
- Saving targets correct subject/type bank; existing safeguards preserved.

## Required tests / verification
- Widget/navigation tests for entry two choices, full AI path context carry,
  new subject in flow, source filtering per subject, settings same-as-source
  default, bank save target.
- Pure unit tests for source-language resolution / request validation.
- Run ARB generator and ensure key/placeholder parity across languages.

## Dependencies
TASK_00, TASK_02 (Subject/Bank hierarchy), TASK_04 (source association).
