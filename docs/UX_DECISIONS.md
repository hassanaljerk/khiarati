# Khiarati — UX Decisions

These decisions govern the UI/UX reorganization (TASK_00–TASK_12) and are
binding implementation notes for the task files in `tasks/`.

## Hierarchy

1. **Top-level navigation remains the four-tab shell** (Home, Subjects,
   Statistics, Settings) plus pushed detail flows. No new router pattern is
   introduced; existing GoRouter paths remain valid.
2. **Home** is a concise hub only:
   - top: overall study progress using `StatisticsSnapshot.global.progressBreakdown`
     and the existing `LearningProgressSummary` widget (real data only);
   - main: exactly four equal primary cards in a 2-column, 2-row grid:
     Study Tools, Generate Questions, Mistakes Notebook, Daily Due Review;
   - bottom: Last Activity. The last bank is the most recently active bank
     from stored `BankOverview.updatedAt` (existing `overviews()` ordering).
     Tapping returns directly to the bank-type-appropriate study screen
     (`bankDestinationFor`). When any unfinished banks or unfinished AI
     generation operations exist, one compact Unfinished Work card shows their
     counts and opens `UnfinishedWorkScreen`, where every unfinished operation
     and bank is listed and resumable. This preserves discoverability of
     multiple unfinished items without restoring a long Home list; no detailed
     statistics, study-time charts, or generic Questions card appear on Home.
3. **Subjects hierarchy**:
   `Subjects → Subject detail → Question type → Banks for subject+type → Bank study`.
   - Subjects list is titled “Subjects” and has one small contextual “+”
     create action (and an empty-state create button).
   - Subject detail is focused on question types. All eight supported
     `SubjectKind`s (including Flashcards) are shown using the existing
     `kSubjectKinds` metadata. The large Generate Questions button and inline
     source list are removed from subject detail to avoid overlap; source
     management and subject tools remain available through Workspace and
     contextual actions. Question type taps open `KindBanksScreen`.
   - `KindBanksScreen` filters by `material.id` and `SubjectKind.fromBank`
     only. No generation/import controls appear in the list; empty-state
     action is labelled “Create Questions” and carries subject+type directly
     into `SourcePickScreen` (the canonical generation flow). If banks exist,
     a small `+` action with a clear tooltip is allowed to add questions for
     this subject+type. Bank selection opens `BankStudyScreen` directly.
4. **Generate Questions**:
   - One primary Home entry opens `GenerateQuestionsScreen` with exactly two
     choices: **AI Question Generation** and **Manual JSON Generation**.
   - AI path: Subject (`ChooseSubjectScreen` in generation mode, includes
     existing subject selection and Add New Subject) → Question Type
     (`TypeGridScreen`, 8/7 generation types as supported; flashcards included
     where existing flow permits) → Sources (`SourcePickScreen`, only selected
     subject's sources; import available) → Settings (`SetupScreen`) →
     Generate (`GenerationProgressScreen`) → saved bank. Existing generation
     service remains the single backend; results remain validated incrementally
     and saved into the selected subject/type bank. Review/edit before save is
     preserved where already supported (lecture generation review); incremental
     generation saves validated batches transactionally as before.
   - New subjects created from generation carry the context forward to type
     selection; new subjects created from Subjects list open subject detail.
   - Contextual shortcuts from empty type bank lists and Workspace go through
     the same flow and preserve subject/type.
   - Translation/writing and all existing prompt/generation safeguards remain.
5. **Output language**:
   - Settings screen options: Same as Source (default), Arabic, English.
   - `Same as Source` keeps the explicit `source` choice in the generation
     prompt. Ordinary question types preserve source language and meaning,
     may reformulate without adding facts, and preserve bilingual English/
     Arabic terms exactly as they appear (never invent translations in either
     direction). English terminology extraction is a content-type exception:
     same-as-source applies to question/explanation wording, while
     `correct_answer` must remain the exact English term literally present in
     the source (Arabic-only, bilingual and English-only sources are covered);
     no translation, invented Arabic gloss, explanatory sentence or unrelated
     phrase is accepted. Parser validation rejects Arabic/mixed, sentence-like
     and overlong terminology answers. Existing explicit Arabic/English
     choices remain translation-capable.
   - Bank metadata cannot store `source` because bank transfer validation
     accepts `ar`, `en`, `mixed` or `unknown`. A pure `OutputLanguage` helper
     resolves new-bank metadata from actual local evidence (`ar`/`en`/`mixed`);
     native PDFs with no extracted text and other evidence-free sources stay
     `unknown` and are never coerced to English. The prompt explicitly tells
     the model to detect and follow the attached source language. Bank
     transfer export/import accepts `unknown` additively while existing
     `ar`/`en`/`mixed` documents keep working.
6. **Manual JSON**:
   - Starts at Generate Questions → Manual JSON Generation.
   - First screen selects only the question type (using real
     `PromptContentType` values); no AI source/settings.
   - Next screen combines the real prompt library prompt, copy action, a
     clearly labelled JSON paste area, validate, preview and import. It reuses
     `PromptScreen` building blocks and `ImportScreen` validation/commit
     logic; no generic prompts. Destination is resolved without silently
     choosing a subject: existing bank context (when opened contextually) is
     preserved; otherwise the import destination step asks for subject and
     creates/reuses the bank for the selected question type (or imports into
     an existing bank). Legacy KQ2/KHIARATI_MCQ_V1 validation stays strict.
   - The existing import architecture only validates/imports KQ2 and legacy
     multiple-choice payloads. Non-MCQ type prompts remain available to copy,
     but validation/import is disabled with an explicit localized notice so
     they can never silently become MCQ banks. `ImportService` requires an
     explicit `questionType` for material-scoped new banks and rejects
     non-MCQ/flashcard or mismatched destinations.
7. **Mistakes Notebook**:
   - Hierarchy: Mistakes → subjects with active unreviewed mistakes → subject's
     banks with active mistakes → existing `ErrorNotebookScreen` for that bank.
   - Active unreviewed mistake = question with `QuestionStats.consecutiveIncorrect > 0`.
     Wrong answer increments it, any later correct answer resets it to 0;
     cumulative `incorrectAttempts`/`attempts` remain untouched. No schema
     change.
   - Bank item displays bank name, green/red visual bar (green = resolved/
     completed share `(total - unreviewed)/total`, red = unreviewed share),
     mistake percentage as separate text `round(unreviewed/total*100)%`, and
     unreviewed count. The numerical study-progress percentage is not shown.
   - Ambiguity resolved explicitly: no stored “mistake percentage” metric
     exists; the safest consistent definition using existing data is active
     unreviewed mistakes ÷ total active questions in the bank. Historical
     mistake rate remains available in Statistics. This avoids mixing
     cumulative wrong attempts with active notebook state.
   - `ErrorNotebookScreen` itself uses the same active filter so resolved
     mistakes disappear after a correct review, while history remains.
8. **Daily Due Review**:
   - Dedicated `DailyReviewScreen` reachable from Home grid. Uses existing
     `dailyReviewProvider` / `SpacedRepetition` (no new algorithm). Shows due
     count, list/summary, loading/error/empty states, and starts the existing
     `QuizScreen` with `presetQuestions`. Distinct from Mistakes Notebook.
9. **Statistics**:
   - Remains the dedicated shell tab. Reuse `StatisticsRepository` values.
     Preserve all existing metrics and add only metrics grounded in stored
     data. `attempts.attempted_at` allows questions answered today; no study
     time/session duration store exists for all sessions, so do not fabricate
     study hours. Exam history (duration) is shown separately; the Today
     section's Completed Exams count is an exact scoped SQL count rather than
     the capped recent-history list. Document the unavailable all-session
     study-time metric in final report.
   - Organize into clear sections (Today, Overall, Performance, Trends,
     History) rather than one crowded view. Scope picker remains.
10. **Study Tools**: preserve the existing dedicated exact-two-column
    responsive grid (TASK_18), all eight tools, RTL/LTR and styling. No new
    entries/duplicates.
11. **Bank Study**: preserve every existing feature and route, but group them
    (bank routing uses `bank_routing.dart`: MCQ/True-False → `BankStudyScreen`,
    answer-based → `AnswerBankScreen`, flashcards → `FlashcardsScreen` with
    manager access; Home/subject lists/Workspace use the same helper; KQ2
    import remains available only for MCQ question banks):
    - Main study/practice: progress header, Quick study, default study mode
      actions, Answer practice when relevant, Browse questions;
    - Review & learning support: Flashcards, Error notebook, True/False,
      Terminology, Timed exam, Bookmarks, Notes;
    - Content & organization: Chapters/lectures, study groups;
    - Import & content management: Import JSON, Add lecture from PDF.
    Move import/PDF actions out of the primary header/above-the-fold study
    area into the management section; keep deep links working.
12. **Workspace**:
    - Preserve tabs and all capabilities, but make Tools and Assistant
      canonical contextual shortcuts into the central generation flow
      (`GenerateQuestionsScreen`/AI path with subject preselected) rather than
      a duplicate legacy generation form; keep Assistant capabilities and
      source/group/progress tabs.
    - Remove the duplicate bank manager view/entry where it conflicts with
      subject→type hierarchy: Workspace Groups/Progress bank tiles open
      subject detail/type banks or bank study; explicit “manage banks” goes to
      subject detail. Source tab remains subject-scoped and is the canonical
      place to manage sources (Subject detail links to Workspace).
    - Subject detail links to Workspace for management/tools/statistics.
    - Workspace remains the canonical source manager; refresh and return paths
      invalidate source/material/bank/statistics caches. Legacy source columns
      remain copied forward by schema v9 migration, but Workspace no longer
      falls back to stale legacy columns after the canonical source row is
      deleted.
13. **Dialogs/states**:
    - All new strings added to both `app_en.arb` and `app_ar.arb`; generated
      localization updated with `node tool/gen_l10n.mjs`.
    - Destructive actions keep confirmations; harmless selections use direct
      actions/sheets; loading/empty/error states use existing widgets; no
      hardcoded English in new/edited UI.
14. **Testing**:
    - Add pure tests for active-mistake filtering/percentage calculation and
      output-language resolution; widget/navigation/filtering tests for Home,
      Subjects filtering, Mistakes filtering, Study Tools columns, generation
      manual/AI entry. Because Flutter and CI push are unavailable locally,
      state exactly which verification is pending in task status and final
      report; do not claim local Flutter success.
