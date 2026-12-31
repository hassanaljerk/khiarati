# TASK_09 — Study Tools and Bank Study Screen

## Objective
Preserve all Study Tools and Bank Study features while organizing Bank Study
by purpose and keeping Study Tools as a two-column mobile grid.

## Relevant files / screens
- `lib/features/study_tools/study_tools_screen.dart`
- `lib/features/question_banks/bank_study_screen.dart`
- `lib/core/widgets/...`, `lib/features/study_tools/*`,
  `lib/features/question_banks/*`
- `lib/l10n/app_en.arb`, `lib/l10n/app_ar.arb`
- `test/widget/study_tools_grid_test.dart`,
  `test/widget/default_study_mode_test.dart`,
  `test/widget/statistics_and_session_lifecycle_test.dart`

## Required behavior
- Study Tools: exactly two columns on mobile/narrow and wider phone widths,
  preserve all 8 tools, RTL mirroring, tool labels without ellipsis, colors,
  icons, radii, scrolling, touch targets, and navigation callbacks. No visual
  identity/design change.
- Bank Study: prioritize Quick study (primary study action) and organize
  remaining functions visibly into purpose groups:
  1. Main study and practice: progress header, Quick study, default mode,
     answer practice when relevant, Browse questions, study mode list.
  2. Review and learning support: Flashcards, Error notebook, True/False,
     Terminology, Timed exam, Bookmarks, Notes.
  3. Bank content and organization: Chapters/lectures, Study groups.
  4. Import and content management: Import questions, Add lecture from PDF.
- Move import icon / add PDF action out of the primary study header/hero area
  into the management section (still reachable). Preserve all existing tools,
  mode behaviors/counts, chapter/lecture CRUD, groups, quiz routes and data.
- No duplicate tool actions; clear section headings localized.

## Must not change
- Any existing bank study feature, data, route, study mode, progress math,
  chapter/lecture/group behavior, visual identity or Material 2 config.
- No removal of tools to make grid simpler.

## Acceptance criteria
- Study Tools exact two columns at mobile widths, all tools preserved; Bank
  Study primary study prominent and all functions grouped and accessible.

## Required tests / verification
- Existing study_tools_grid_test passes; add/update narrow/RTL tests if needed.
- Widget tests Bank Study sections/actions reachable (import, PDF, browse,
  tools, modes, groups, chapters).
- No overflow at narrow widths (widget test surface sizes).

## Dependencies
TASK_00, TASK_02, TASK_06 (active mistakes semantics for tool).
