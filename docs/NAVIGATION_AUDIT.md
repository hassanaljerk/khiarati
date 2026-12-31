# Khiarati — Navigation Audit

Audit for TASK_00 on `main` at `3c7fa2adac12991f52a8db4e6913a12219781753`.
No screen was modified before this document was written.

## 1. Baseline

- Branch: `main`; working tree clean at audit start.
- Flutter/Java/Gradle are not installed in Termux, so no local Flutter
  analyze/test/build can be performed. CI is available only after a push, and
  this task's safety rules forbid pushing without explicit authorization.
- Existing verified baseline from the previous cycle: Verify Tests run
  `52733504782` passed 555 tests on `3c7fa2a`; Build & Release run
  `52734180590` built a signed APK and skipped release publishing.
- Database schema version 9, 19 tables; existing migrations are additive.

## 2. Confirmed findings

| ID | Area | Finding | Impact |
| --- | --- | --- | --- |
| UX-01 | Home | Home is a mix of Today cards (Daily review, Error notebook, Import, Generate), a separate Study Tools card and Last Activity/unfinished bank lists. No overall progress summary at the top. Import is a primary Home entry even though manual JSON belongs under Generate Questions. | Home is not the approved concise navigation hub; duplicate generation/import entry points. |
| UX-02 | Home | The four required primary entries are not shown as one balanced 2×2 grid; Study Tools is visually a separate full-width card rather than one of four equal entries. | Hierarchy inconsistent; hard to scan. |
| UX-03 | Home/Generation | Generate Questions opens `ChooseSubjectScreen`; tapping a subject opens `SubjectViewScreen`, not the AI generation type/source/settings flow. Existing subject shortcuts also open `SourcePickScreen` with no type. | Users leave the generation workflow and land on a management screen; context is lost. |
| UX-04 | Generation | AI flow order is Sources → Type → Settings when opened from subject/new-subject; required order is Subject → Type → Sources → Settings. `NewSubjectScreen` always jumps to SourcePick. | Wrong sequence and repeated navigation. |
| UX-05 | Generation | Output language in `SetupScreen` and `AiGenerationScreen` defaults to interface locale with only Arabic/English; there is no `Same as Source` option/default. | Violates binding output-language rule. |
| UX-06 | Subjects | Subjects list is labelled “Materials” in navigation/English, and the subject detail contains a large Generate Questions button plus the source list, weak topics, flashcard shortcut, JSON tools and workspace link beside the question types. | Subject detail mixes studying, source management and generation; duplicate generation entry points. |
| UX-07 | Subject banks | `KindBanksScreen` uses a labelled “Create New” FAB and empty-state “Create New” button that lead to SourcePick; that is allowed only as an appropriately contextual create action, but the labelling does not clearly say it creates questions for this subject+type. | Ambiguous action; risk of extra overlaps. |
| UX-08 | Question types | Subject detail shows seven generation types and puts Flashcards under “Other learning tools” with a bank list; the app actually supports eight subject kinds including flashcards. | Inconsistent subject→type→bank hierarchy for flashcards. |
| UX-09 | Manual JSON | Manual JSON is split across `ImportScreen` (paste/validate/import) and `PromptScreen` (prompt generation/copy), and prompt is also reachable from Settings. There is no single manual flow started from Generate Questions → Manual JSON → pick type → prompt+JSON. Import destination does not preserve a selected question type; manual creation defaults to multiple choice. | Confusing split workflow, wrong destination type possible, no single canonical entry. |
| UX-10 | Mistakes | Home Error notebook opens a flat `SubjectPickerScreen` over banks, and `ErrorNotebookScreen` lists any question with historical `incorrectAttempts > 0`. There is no subject-first grouping, no filtering out resolved mistakes, no mistake percentage, and no green/red progress bar. | Violates Mistakes Notebook hierarchy and active-mistake lifecycle. |
| UX-11 | Mistakes lifecycle | `QuestionStats.consecutiveIncorrect` already resets to 0 on a correct answer, providing active-unreviewed semantics without schema change, but UI ignores it. | Resolved mistakes remain visible forever. |
| UX-12 | Daily review | Home Daily review directly starts a quiz or shows a snackbar; it has no dedicated destination with loading/empty/error content. | Not a discoverable separate destination and weak empty state. |
| UX-13 | Statistics | Statistics screen exists as a dedicated tab with overall, metrics, breakdowns, activity/trend and exam history. It is missing explicit total study time/today/week, questions answered today/total, number of study sessions (exam history only) if data exists; Home had detailed stats only as unfinished cards? Home currently excludes detailed stats. | Need to verify available stored timing data and add real metrics only; cannot fabricate study time. |
| UX-14 | Study tools | Existing StudyToolsScreen is exactly two columns at mobile widths and RTL-mirrored (TASK_18); eight tools preserved. | Keep as-is; only ensure no duplicates are introduced. |
| UX-15 | Bank study | `BankStudyScreen` mixes primary study, browse, seven tool cards, chapters/lectures, add lecture PDF, import icon in header, six modes and study groups all at one level; import/edit PDF are administrative actions mixed with study. | Needs purpose-based sections without removing features. |
| UX-16 | Workspace | Six tabs exist. Tools tab opens legacy `AiGenerationScreen` directly; Assistant tab also opens it; banks appear in Groups tab and in `MaterialBanksScreen`; Progress tab duplicates Statistics/SubjectStats; sources duplicate Subject detail. | Duplicate generation/management entry points; Workspace feels like a second Home. |
| UX-17 | Sources | Source CRUD is implemented in `subject_source_actions.dart`; sources are scoped by `materialId`; SourcePickScreen/SourcePickerSheet show only selected subject's sources. Subject detail and Workspace both expose source management. | Ownership is correct; entry points should be consolidated around subject context. |
| UX-18 | Error/empty states | Home has hardcoded English 'Error'/'Could not load your library.'; new screens must use ARB and both languages. | Localization rule violation. |
| UX-19 | Accessibility/navigation | Several tool cards/actions use `Navigator.push` and refresh caches; deep links exist for `/bank/:id`, `/material/:id`, `/import`, `/prompt`, `/ai-generate`. Keep routes compatible. | Avoid breaking routes; preserve context on push/pop. |
| UX-20 | Dialogs | Screens use direct `AlertDialog`/`showDialog` patterns with inconsistent labels/confirmation usage; harmless actions (e.g., rename) use dialogs appropriately; destructive deletes use confirmation in most places. Need standardize remaining new flows. | Inconsistent UX and untranslated strings risk. |

## 3. Duplicate / misplaced entry points verified

1. **Generation**: Home card; Subject detail big button; `KindBanksScreen`
   FAB and empty-state button; Workspace Tools (8 tiles → legacy AI screen);
   Workspace Assistant rows; `/ai-generate` route directly. There is no single
   Generate Questions choice screen distinguishing AI vs Manual JSON.
2. **Manual JSON**: Home Import card; `/import`; BankStudy header import icon
   and empty state; Subject detail JSON tools; Settings JSON tools; Import
   screen prompt link; Prompt route in Settings. Manual JSON is not connected
   to a selected question type or subject destination.
3. **Sources**: Subject detail inline list and add button; Workspace Sources
   tab; Setup source picker sheet; SourcePickScreen. Ownership is safe, but
   subject management is duplicated.
4. **Mistakes**: Home Error notebook card; StudyTools Error notebook; BankStudy
   Errors tool card. Home must route to the new subject-first notebook; the
   BankStudy/StudyTools tools remain legitimate bank-scoped reviewers but
   should share active-unreviewed semantics.
5. **Banks management**: Workspace Groups tab shows bank list and opens
   `MaterialBanksScreen`; Subject detail type grid already lists server-side
   filtered banks through `KindBanksScreen`; stats tab shows bank progress.
6. **Statistics**: Shell Statistics tab with scope picker; SubjectStatsScreen
   reachable from Subject detail; Workspace Progress tab.

## 4. Verified preserved behavior/data contracts

- Every bank has a material; `BankRepository` creates a material if legacy
  caller passes null.
- `overviews()` already computes totals/mastery/attempted/chapters/lectures; can
  add active-unreviewed count with a correlated `question_stats.consecutive_incorrect > 0`
  query, without schema change.
- `StudyPlan`, `QuestionSelector`, `LearningEngine`, `SmartReview`,
  `SpacedRepetition` are pure and unit tested; do not rewrite their rules.
- `ErrorNotebookScreen` uses `StudyPlan` and `QuizScreen` with
  `presetQuestions`; filtering rule can be changed in the screen (or a shared
  pure predicate) while keeping history writes untouched.
- Routes used by tests/deep links: `/`, `/import`, `/prompt`, `/banks`,
  `/material/:id`, `/flashcards-collection/:bankId`, `/ai-generate`,
  `/ai-progress/:operationId`, `/settings`, `/bank/:bankId`.
- Existing widget tests cover generation wizard, workspace, study tools grid,
  home unfinished banks, statistics, materials sort, etc.; update tests to
  match approved behavior and add navigation/filtering tests.

## 5. Environment constraints affecting verification

- No Flutter/Dart analyzer for Flutter imports in Termux (`pkg install dart`
  only formats/parses pure Dart; it cannot resolve `package:flutter`).
- No physical Android device/emulator available (E-014 remains open).
- No push authorization in this prompt; CI cannot be triggered for these
  changes. All changes remain uncommitted on `main` per safety rules.
