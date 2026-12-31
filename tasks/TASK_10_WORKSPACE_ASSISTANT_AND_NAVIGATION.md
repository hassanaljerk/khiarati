# TASK_10 — Workspace, Assistant, Groups, and Secondary Navigation

## Objective
Audit and reorganize Workspace so it preserves useful subject context and
assistant/source/group/progress capabilities without duplicating the whole
generation system or acting as a second Home.

## Relevant files / screens
- `lib/features/workspace/workspace_screen.dart`
- `lib/features/materials/material_banks_screen.dart`
- `lib/features/ai_generation/ai_generation_screen.dart`
- `lib/features/subjects/subject_view_screen.dart`,
  `subjects/subject_style.dart`
- `lib/app/providers.dart`
- `test/widget/workspace_test.dart`

## Required behavior
- Preserve six tabs (Overview, Sources, Tools, Groups, Assistant, Progress)
  and all subject-scoped capabilities; no data loss/feature removal.
- Overview: useful subject summary/actions with subject context; not a clone
  of Home.
- Sources: canonical subject source management (list/preview/add text/PDF,
  rename/replace/delete) scoped to that subject only.
- Tools & Assistant: preserve assistant capabilities, but route generation
  actions through canonical central generation flow with this subject context
  preselected (type/source/settings; no duplicate legacy generation form).
  Assistant rows remain useful and subject-scoped.
- Groups: show subject banks/collections and groups; clicking a bank opens its
  study screen; avoid duplicate bank manager dialogs/creation screens where
  subject→type hierarchy already owns them. Preserve flashcard collection
  creation/study/manage and export workspace capability.
- Progress: subject progress summary/bank progress and link to existing study
  tools; avoid duplicated detailed statistics calculation; route to Statistics
  / subject stats where appropriate.
- Ensure no unrelated subject's sources are exposed; preserve context across
  navigation.

## Must not change
- Workspace export format/behavior, source ownership, group semantics,
  assistant functions, existing routes/deep links, visual identity.
- Do not delete Workspace assistant; no new backend/AI provider.

## Acceptance criteria
- All tabs functional and subject-scoped; generation shortcuts carry context
  into canonical flow; no duplicate full generation UI; sources/groups/
  assistant/progress preserved; no unrelated sources.

## Required tests / verification
- Update workspace_test for new routing/context; widget tests for tabs,
  source scoping, generation shortcut context, groups open banks, assistant
  preserved, progress/export intact.

## Dependencies
TASK_00, TASK_02, TASK_03, TASK_04, TASK_09.
