# TASK_04 — Source Association and Reuse

## Objective
Ensure sources are consistently owned by subjects, reusable across generation
sessions/types, addable from device, and only exposed in the selected subject's
generation flow.

## Relevant files / screens
- `lib/data/repositories/bank_repository.dart` (`sourcesForMaterial`,
  `addSource`, `updateSource`, `deleteSource`, `materialById`)
- `lib/features/subjects/source_pick_screen.dart`,
  `source_picker_sheet.dart`, `subject_source_actions.dart`
- `lib/features/workspace/workspace_screen.dart` Sources tab
- `lib/features/subjects/subject_view_screen.dart` (secondary source access)
- `lib/domain/entities/material.dart` (`SubjectSource`)
- `lib/app/providers.dart` (`sourcesProvider`)
- tests: integration source/disk save, widget source pick

## Required behavior
- Sources always created with required `materialId`; never show another
  subject's sources in generation. Subject source library persists and is
  reusable across types/sessions without duplicate records for the same saved
  source selection.
- SourcePickScreen/SourcePickerSheet show selected subject's saved files and
  text sources; allow multi-select; allow adding PDF (stored copy, max size
  validation) or pasted text (required content) and auto-select new source.
- Provide source states: saved/ready (text, PDF file exists), missing file
  handling (existing validation message), preview; PDF remains sent natively
  (no text extraction for generation).
- Workspace Sources provides add/view/rename/replace/delete management for the
  subject; subject detail links to Workspace or contextual add instead of
  duplicating full list.
- No duplicate source records when adding/reusing; deleting source does not
  delete banks/questions/history.

## Must not change
- Existing storage location `material_sources` and DB table schema; no
  migration; no PDF extraction rewrite; no deletion of learning history.

## Acceptance criteria
- Selected subject's sources only; new source associated and reusable; adding
  source from device works via existing import mechanisms; saved states clear;
  no duplicate records; async/processing errors handled with retry/clear UI.

## Required tests / verification
- Widget tests: only selected subject sources shown; add source selects it and
  persists association; reuse source in another type; missing PDF validation.
- Repository/integration existing tests remain; add dedupe/ownership assertions.

## Dependencies
TASK_00, TASK_02, TASK_03.
