# Khiarati — Complete Screen Map

Generated during TASK_00 (Repository Audit and Complete Screen Map) from the
implementation at commit `3c7fa2adac12991f52a8db4e6913a12219781753` on `main`.
This is an inventory of what exists today; proposed placement is covered in
`docs/UX_DECISIONS.md` and the `tasks/TASK_*.md` files.

## 1. Entry points and routing

- `lib/main.dart` opens the local SQLite database, loads settings and the
  first-launch key check, then starts `KhiaratiApp`.
- `lib/app/app.dart` builds the Material 2 application (`useMaterial3: false`).
- `lib/app/router.dart` registers: `/` (shell), `/import`, `/prompt`, `/banks`,
  `/material/:materialId`, `/flashcards-collection/:bankId`,
  `/ai-generate`, `/ai-progress/:operationId`, `/settings`, `/bank/:bankId`.
- Most detail flows are also pushed imperatively with `AppPageRoute`, so the
  real navigation graph is wider than the GoRouter table.
- `lib/features/shell/shell_screen.dart` is the top-level shell with four
  kept-alive pages and a floating bottom bar: Home, Subjects (currently
  labelled Materials), Statistics, Settings. Horizontal swipe moves between
  them.
- Onboarding and key setup are startup overlays/routes, not shell tabs.

## 2. Independent screens

| Screen / class | Implementation file | Purpose | Current entry points | Main actions and destinations |
| --- | --- | --- | --- | --- |
| Onboarding / `OnboardingScreen` | `lib/features/onboarding/onboarding_screen.dart` | First-use tour; can be replayed from Settings → About | Startup when `showOnboarding`; Settings About replay | Next/Finish/Skip calls `onDone`; replay pops |
| Key setup / `KeySetupScreen` | `lib/features/onboarding/key_setup_screen.dart` | One-time Gemini key entry | Startup when no key and setup not done | Open AI Studio URL, paste/save key; returns to app |
| Shell / `ShellScreen` | `lib/features/shell/shell_screen.dart` | Four-tab top-level container | `/` | Home, Materials/Subjects, Statistics, Settings tabs |
| Home / `HomeScreen` | `lib/features/home/home_screen.dart` | Start-of-session hub | Shell tab 0 | Daily review quiz, Error notebook via subject picker, `/import`, generation via `ChooseSubjectScreen`, `StudyToolsScreen`, resume unfinished generation, last bank → `BankStudyScreen`, unfinished bank tiles, new subject |
| Subjects list / `MaterialsScreen` | `lib/features/materials/materials_screen.dart` | Lists subjects (materials) with search/sort/progress | Shell tab 1, `/banks`, Statistics empty state | New subject (`NewSubjectScreen`), rename/delete dialogs, open `SubjectViewScreen` |
| Subject detail / `SubjectViewScreen` | `lib/features/subjects/subject_view_screen.dart` | Subject progress, sources, type grid, weak topics, other tools | Subjects list; `ChooseSubjectScreen` (currently wrongly opens this instead of generation) | Rename/delete subject, Generate Questions (`SourcePickScreen` without type), add/edit/delete source, open `KindBanksScreen`, weak-topic quiz, flashcards type banks, `SubjectStatsScreen`, `JsonManagementScreen`, `WorkspaceScreen` |
| Choose subject / `ChooseSubjectScreen` | `lib/features/subjects/choose_subject_screen.dart` | Subject chooser used by old generation start | Home Generate Questions | New subject; tapping subject currently opens `SubjectViewScreen` rather than generation type selection |
| New subject / `NewSubjectScreen` | `lib/features/subjects/new_subject_screen.dart` | Creates a material and picks an icon | Subjects list FAB/empty state, ChooseSubject FAB, Home empty state | Creates subject; currently always replaces with `SourcePickScreen` |
| Question type grid / `TypeGridScreen` | `lib/features/subjects/type_grid_screen.dart` | Choose one of seven generation types | `SourcePickScreen` when no kind is carried | Select type → `SetupScreen` |
| Sources picker / `SourcePickScreen` | `lib/features/subjects/source_pick_screen.dart` | Pick one or more sources of one subject or import a new source | `SubjectViewScreen` generate button, `KindBanksScreen` create/empty, NewSubject flow, `TypeGridScreen` predecessor | Toggle sources, import source (PDF/text bottom sheet), Next → `TypeGridScreen` or `SetupScreen` |
| Generation settings / `SetupScreen` | `lib/features/subjects/setup_screen.dart` | Bank name, sources, count, difficulty, language, translation direction; starts generation | `SourcePickScreen`; `TypeGridScreen` | Change sources sheet; Start generation validates/configures request → `GenerationProgressScreen` |
| Generation progress / `GenerationProgressScreen` | `lib/features/ai_generation/generation_progress_screen.dart` | Live incremental generation, stop/resume, completion/error, temporary metrics | `SetupScreen`, `AiGenerationScreen`, `/ai-progress/:operationId`, Home unfinished card, unfinished bank tile | Stop, retry/resume, open bank (currently navigates root/bank), close |
| AI generation screen / `AiGenerationScreen` | `lib/features/ai_generation/ai_generation_screen.dart` | Legacy one-screen AI settings flow (material, type, count, difficulty, language, text/PDF) | Workspace Tools/Assistant; `/ai-generate` | Create subject dialog, pick PDF, start generation → progress |
| Manual import / `ImportScreen` | `lib/features/import_questions/import_screen.dart` | Paste/validate/preview/commit JSON; destination bank/group and duplicate-name handling | Home import replaced by central entry, `/import`, BankStudy import icon/empty action, `PromptScreen` path | Open prompt library, choose destination/group, paste/clear/example, validate, preview, import, report, open group |
| Prompt library / `PromptScreen` | `lib/features/prompts/prompt_screen.dart` | Builds external prompt for chosen content type/settings; shows contracts/examples | `/prompt`, Settings tools, `ImportScreen` link, `NewSubject` historical | Select type/count/difficulty/language/source/title; copy prompt |
| JSON management / `JsonManagementScreen` | `lib/features/data_management/json_management_screen.dart` | Import/export/backup utility hub | Settings, Subject detail other tools | Import/export/bank-transfer flows and file actions |
| Workspace / `WorkspaceScreen` | `lib/features/workspace/workspace_screen.dart` | Six-tab subject workspace: Overview, Sources, Tools, Groups, Assistant, Progress | Subject detail other tools, `/material/:materialId` | Export workspace JSON; source text/PDF dialogs; legacy AI generation; bank manager; flashcard collection create/study/manage; assistant rows; smart review; progress summary |
| Material banks manager / `MaterialBanksScreen` | `lib/features/materials/material_banks_screen.dart` | Flat list of banks in a subject with create-bank dialog | Workspace Groups/Assistant/Progress | Create typed bank, open bank route, rename/delete |
| Bank study / `BankStudyScreen` | `lib/features/question_banks/bank_study_screen.dart` | Bank progress, quick study, browse, misc tools, curriculum, PDF lecture import, all modes, groups | `KindBanksScreen`, Home last/unfinished tiles, `/bank/:bankId`, Workspace | Import JSON (currently header icon), quick study, answer bank practice, browse, seven tool cards, chapter/lecture CRUD, add lecture from PDF, all study modes, groups |
| Browse questions / `BrowseQuestionsScreen` | `lib/features/question_banks/browse_questions_screen.dart` | Read-only question/answer/explanation list with search and bookmarking | BankStudy browse | Toggle bookmark, filter/search |
| Question picker / `QuestionPickerScreen` | `lib/features/question_banks/question_picker_screen.dart` | Multi-select questions for a group or lecture | Group/lecture editors | Select and return list |
| Group editor / `GroupEditorScreen` | `lib/features/question_banks/group_editor_screen.dart` | Create/edit/delete a study group, pick/reorder questions | `StudyGroupsSection` | Save, delete, pick questions, reorder/move, browse group |
| Lecture screen / `LectureScreen` | `lib/features/question_banks/lecture_screen.dart` | Lecture details, assigned questions, study lecture | BankStudy chapter/lecture tile | Add/remove questions, study lecture, edit/rename? (routes out) |
| Exam setup / `ExamSetupScreen` | `lib/features/exam/exam_setup_screen.dart` | Choose count/duration and start timed exam | BankStudy tools, StudyTools | Start `ExamScreen` (currently via direct push with result callback) |
| Exam / `ExamScreen` | `lib/features/exam/exam_screen.dart` | Timed exam player | Exam setup | Answer, finish → `ExamResultScreen` |
| Exam result / `ExamResultScreen` | `lib/features/exam/exam_result_screen.dart` | Exam score and review | ExamScreen | Done/review |
| Quiz / `QuizScreen` | `lib/features/quiz/quiz_screen.dart` | Shared MCQ study/exam/question review session with option shuffle, feedback, results, missed retry | BankStudy modes, Home daily review, Error notebook, weak topics, groups, lectures, StudyTools smart review, Exam result | Submit/next/exit/retry missed/done; updates learning history |
| Study tools / `StudyToolsScreen` | `lib/features/study_tools/study_tools_screen.dart` | Two-column grid of eight study tools | Home Study tools card | Subject picker then tool screens; Smart review quiz |
| Flashcards / `FlashcardsScreen` | `lib/features/study_tools/flashcards_screen.dart` | Flashcard practice (custom or generated from MCQs) | BankStudy tools, StudyTools, `/flashcards-collection/:bankId`, Workspace collection | Flip/rate known or forgot, open manager, restart/done |
| Flashcard manager / `FlashcardManagerScreen` | `lib/features/study_tools/flashcard_manager_screen.dart` | CRUD custom flashcards | FlashcardsScreen, Workspace | Add/edit/delete dialogs |
| True/False practice / `TrueFalseScreen` | `lib/features/study_tools/true_false_screen.dart` | True/false practice | BankStudy tools, StudyTools | Answer, next, open manager, restart |
| True/False manager / `TrueFalseManagerScreen` | `lib/features/study_tools/true_false_manager_screen.dart` | CRUD true/false statements | TrueFalseScreen | Add/edit/delete dialogs |
| Error notebook / `ErrorNotebookScreen` | `lib/features/study_tools/error_notebook_screen.dart` | Lists questions with historical wrong attempts and reviews them | BankStudy tools, StudyTools, Home mistakes shortcut (after subject picker) | Review one/all via QuizScreen |
| Notes / `NotesScreen` | `lib/features/study_tools/notes_screen.dart` | CRUD notes per subject or all subjects | BankStudy tools, StudyTools | Create/edit/delete dialogs |
| Bookmarks / `BookmarksScreen` | `lib/features/study_tools/bookmarks_screen.dart` | Lists bookmarked questions, study them | BankStudy tools, StudyTools | Study quiz, remove bookmark |
| Terms / `TermsScreen` | `lib/features/study_tools/terms_screen.dart` | Bilingual terminology CRUD | BankStudy tools, StudyTools | Create/edit/delete dialogs, open practice |
| Terms practice / `TermsPracticeScreen` | `lib/features/study_tools/terms_practice_screen.dart` | Spelling/direction practice for terminology | TermsScreen | Type answer, check, toggle direction, restart |
| Answer bank / `AnswerBankScreen` | `lib/features/study_tools/answer_bank_screen.dart` | CRUD short-answer/open questions for non-MCQ banks | BankStudy (answer-based), Workspace question banks | Edit/delete dialogs, practice |
| Answer practice / `AnswerPracticeScreen` | `lib/features/study_tools/answer_practice_screen.dart` | Typed/revealed short-answer practice | AnswerBankScreen | Check/show, next, records history |
| Lecture upload / `UploadScreen` | `lib/features/lecture_generation/upload_screen.dart` | Pick PDF, settings, generate lecture questions | BankStudy add lecture from PDF | Pick PDF, start, push `GenerationReviewScreen`, link to Settings |
| Generation review / `GenerationReviewScreen` | `lib/features/lecture_generation/generation_review_screen.dart` | Review/edit/delete generated lecture questions before save | UploadScreen | Edit dialog, delete, accept/save |
| Statistics / `StatisticsScreen` | `lib/features/statistics/statistics_screen.dart` | Scoped analytics: overall, subject/type breakdown, 7-day activity, trend, exam history | Shell tab 2, `/` swipe | Scope picker (subject picker), retry, empty-state actions |
| Subject statistics / `SubjectStatsScreen` | `lib/features/subjects/subject_stats_screen.dart` | Four-tile correct/wrong/accuracy/saved summary for one subject | Subject detail other tools | Read-only |
| Settings / `SettingsScreen` | `lib/features/settings/settings_screen.dart` | Appearance, language, learning rules, AI section, tools, backup/restore, JSON tools, danger zone, about | Shell tab 3, `/settings` | Option dialogs, Prompt route, backup copy/file, restore dialogs/preview, JSON management, reset dialog, onboarding replay |
| AI settings section / `AiSettingsSection` | `lib/features/settings/ai_settings_section.dart` | Provider/key/model/test controls inside Settings | Settings | Dialogs for provider/key/model, validate key/test model |

## 3. Dialogs, bottom sheets, menus and overlays

| Type / object | Owner | Purpose |
| --- | --- | --- |
| Rename subject dialog | `MaterialsScreen`, `SubjectViewScreen` | Rename material |
| Delete subject confirmation | `MaterialsScreen`, `SubjectViewScreen` | Destructive delete |
| New subject screen (pushed) | `MaterialsScreen`, `ChooseSubjectScreen`, Home | Create subject with icon grid |
| New bank dialog | `MaterialBanksScreen` | Title + question type |
| Rename/delete bank dialogs | `KindBanksScreen`, `MaterialBanksScreen` | Bank maintenance |
| Source picker bottom sheet | `pickAndAddSource` (`subject_source_actions.dart`) | Choose PDF or text source |
| Add/edit text source dialog | `subject_source_actions.dart` | Title + content validation |
| Source rename/preview/delete/replace dialogs | `subject_source_actions.dart` | Manage subject sources; PDF info only |
| Source selection sheet | `source_picker_sheet.dart` | Smooth-sheet multi-select sources for Setup |
| Add chapter/lecture/edit/delete dialogs | `BankStudyScreen` | Curriculum maintenance |
| Group create/edit screen; picker; delete confirm | `StudyGroupsSection`, `GroupEditorScreen` | Groups |
| Import group selection sheet | `ImportScreen` | Choose study group target |
| Duplicate bank dialog | `ImportScreen` | Use existing vs create new |
| Import report/preview inline states | `ImportScreen` | Validation/commit feedback |
| Quiz exit confirmation | `QuizScreen` | Leave session |
| Flashcard/TrueFalse/Notes/Terms edit + delete dialogs | Study tool managers | CRUD |
| Answer question edit/delete dialogs | `AnswerBankScreen` | CRUD |
| Lecture generation edit dialog | `GenerationReviewScreen` | Edit generated question |
| Settings option picker dialog | `SettingsScreen` | Theme/language/threshold/default mode |
| Restore input + preview dialogs | `SettingsScreen` | Backup restore |
| Reset confirmation dialog | `SettingsScreen` | Destructive reset |
| AI provider/key/model dialogs | `AiSettingsSection` | Configure Gemini |
| Workspace new flashcard collection / source dialogs | `WorkspaceScreen` | Create collection/edit legacy source |
| Prompt copy snackbar / common app snackbars | `AppButton`, screens | Feedback |

## 4. Special states (loading, empty, error, interrupted)

| Area | Loading | Empty | Error | Interrupted / recovery |
| --- | --- | --- | --- | --- |
| Shell pages | `AppSkeletonList` / `AppSkeleton` | Per-screen `EmptyState` | `EmptyState` + retry | N/A |
| Home | skeleton when statistics/materials loading | Last activity empty card with new subject action | error empty state (hardcoded English strings currently) | Unfinished generation card resumes progress |
| Subjects list | skeleton cards | `materialsEmptyTitle` + create button | error empty state + retry | N/A |
| Subject detail | materials skeleton; per-section source skeleton | no-source hint; zero bank counts; type cards still shown | materials/source errors | refresh invalidates caches |
| Kind banks | skeleton | no-bank card with create action | error empty state + retry | incomplete bank opens generation progress |
| Source pick | skeleton | no-sources empty state | error empty state + retry | import adds source and selects it |
| Setup | n/a | inline validation errors (name/count/source/PDF) | inline error card | `alreadyRunning` reopens progress |
| Generation progress | skeleton; timer refresh | missing operation empty state | failed status, fatal error, resume/retry | stop/resume; saved batches preserved |
| Import | validating/importing button labels | paste-empty snackbar / issues report | validation error banner, issues card, failed body | preview/report flow |
| Bank study | skeleton | no questions hint; empty chapters; groups empty; mode counts disabled | error empty state + retry | incomplete bank handled upstream; mode counts |
| Study tools | n/a | no data states in individual tools | error + retry in individual tools | N/A |
| Statistics | skeleton | no questions / no attempts empty states with ZERO action bug? see E-024 | error + retry | refresh |
| Workspace | skeleton | empty hints per tab | error + retry | refresh invalidates |
| Error notebook | skeleton | empty mistakes state | error + retry | review updates history |

## 5. Navigation graph (current)

```mermaid
flowchart TD
  Start[App start] --> Key{Key setup needed?}
  Key -- yes --> KeyScreen[KeySetupScreen]
  Key -- no --> Onboard{Onboarding?}
  Onboard -- yes --> Tour[OnboardingScreen]
  Onboard -- no --> Shell
  KeyScreen --> Shell
  Tour --> Shell
  Shell --> Home
  Shell --> Subjects[MaterialsScreen / Subjects]
  Shell --> Stats[StatisticsScreen]
  Shell --> Settings[SettingsScreen]

  Home --> DailyReview[Daily review QuizScreen]
  Home --> ErrPick[SubjectPickerScreen] --> ErrorNotebook[ErrorNotebookScreen]
  Home --> Import[ImportScreen]
  Home --> Choose[ChooseSubjectScreen] --> SubjectDetail[SubjectViewScreen]
  Home --> Tools[StudyToolsScreen] --> PickTool[SubjectPickerScreen] --> ToolScreens
  Home --> Progress[GenerationProgressScreen]
  Home --> Bank[BarkStudyScreen]

  Subjects --> NewSubject[NewSubjectScreen] --> SourcePick[SourcePickScreen]
  Subjects --> SubjectDetail
  SubjectDetail --> KindBanks[KindBanksScreen] --> Bank
  SubjectDetail --> SourcePick
  SubjectDetail --> SubjStats[SubjectStatsScreen]
  SubjectDetail --> Workspace[WorkspaceScreen] --> MaterialBanks[MaterialBanksScreen] --> Bank
  SubjectDetail --> JsonTools[JsonManagementScreen]
  KindBanks --> SourcePick
  SourcePick --> TypeGrid[TypeGridScreen] --> Setup[SetupScreen] --> Progress
  SourcePick --> Setup
  Setup --> Progress

  Bank --> Browse[BrowseQuestionsScreen]
  Bank --> ErrorNotebook
  Bank --> ToolsInside[Flashcards/TrueFalse/Notes/Terms/Exam/Bookmarks]
  Bank --> Upload[UploadScreen] --> Review[GenerationReviewScreen]
  Bank --> Groups[GroupEditor/Lecture/QuestionPicker]
  Bank --> Quiz[QuizScreen]

  Import --> Prompt[PromptScreen]
  Settings --> Prompt
  Settings --> JsonTools
  Stats --> PickScope[SubjectPickerScreen]
```

The screening reveals duplicate entry points: Home → Import and Subject detail
→ Generate Questions/workspace AI tools; Workspace Tools/Assistant and
`AiGenerationScreen`; `KindBanksScreen` create actions and Subject detail
generate; `MaterialBanksScreen` and `WorkspaceScreen` banks tabs; source
management in Subject detail and Workspace; Error notebook in Home, StudyTools
and BankStudy; statistics in Shell Statistics, SubjectStatsScreen and
Workspace Progress; prompt library in Settings and Import.
