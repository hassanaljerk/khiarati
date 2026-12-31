# TASK_02 — Subjects and Consistent Subject/Bank Hierarchy

## Objective
Establish `Subjects → Subject detail → Question type → Matching banks → Study`
consistently and remove misplaced generation/import actions from bank lists.

## Relevant files / screens
- `lib/features/materials/materials_screen.dart`
- `lib/features/subjects/subject_view_screen.dart`
- `lib/features/subjects/kind_banks_screen.dart`
- `lib/features/subjects/subject_style.dart`, `subject_widgets.dart`
- `lib/features/subjects/new_subject_screen.dart`
- `lib/l10n/app_en.arb`, `lib/l10n/app_ar.arb`
- `test/widget/generation_wizard_test.dart`, new subject/navigation tests

## Required behavior
- Subjects list: title “Subjects”, search/sort/progress preserved, small
  contextual “+” create action, no generation settings/bank management.
  Creating from Subjects opens subject detail (not generation) after create.
- Subject detail: header/progress + question type grid for all supported
  `SubjectKind`s (including Flashcards via `kSubjectKinds`); tapping opens
  `KindBanksScreen`. Subject-scoped management actions remain reachable
  (Workspace/Sources/Statistics/JSON) via a compact secondary section without
  a large Generate Questions entry or inline generation controls. Sources
  management should remain accessible via Workspace and contextual
  source-add when generating.
- Kind banks: filter `materialBanksProvider(materialId)` by
  `SubjectKind.fromBank(bank) == kind` only; no other subject/type ever shown.
  Bank tap opens `BankStudyScreen` directly (or resumes incomplete generation).
  Empty state uses “Create Questions” and carries material+kind into
  `SourcePickScreen`. If banks exist, show only a small `+` icon action
  (with localized tooltip) to add questions for this subject+type, not multiple
  create controls. Preserve rename/delete via overflow menu.
- New subject screen supports destination context so Subjects creation returns
  to subject detail while generation creation continues to type selection.

## Must not change
- Subject/material ownership, data, bank ordering, progress calculations,
  rename/delete behavior, `KindBanksScreen` direct bank study route.
- No new question types; use existing 8 kinds only.
- No mixed subject/type filtering; no removal of management features (keep
  reachable through Workspace/other tools).

## Acceptance criteria
- Subject list clear with one add action; subject detail shows types only as
  primary hierarchy; bank list filters subject AND type; empty state carries
  context; no generation/import UI inside normal bank listing.
- All existing features still reachable from correct destination.

## Required tests / verification
- Widget tests: subject bank list excludes other subject/type banks; empty
  state action opens SourcePickScreen with material+kind; bank opens study
  screen; subject detail shows all supported types; new subject from
  Subjects vs generation destinations; Home/Subjects RTL.
- Update generation_wizard_test for new order (type before sources).

## Dependencies
TASK_00, TASK_01 (Home entry), TASK_03 (generation flow context).
