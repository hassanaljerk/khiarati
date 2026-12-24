# Task for OpenCode (run from Termux, repository: Khiarati)

> Status note (2026-12-24): this is a planned/partially-started redesign brief,
> not a description of shipped features. The current app does **not** implement
> Subjects → Chapters → Lectures, flashcards, error notebook, notes, bookmarks,
> True/False practice, timed exams, terminology spelling, smart revision/readiness,
> or PDF/Gemini generation. Only the custom non-Material-3 theme work and
> floating navigation foundation are present in the current tree; treat the rest
> as planned work.

Read `AGENTS.md` and `TASKS.md` first. Work on a new branch `redesign-ui`. Never create a new app.
There is no local Flutter: push and use GitHub Actions for analyze, test and APK. Do not claim success before CI is green.

## The screen images are the reference
Open and look at every PNG in `docs/design/` before writing code. After each screen, compare your
layout with its PNG (spacing, shapes, colours, floating elements) and fix differences. `*Dark.png` shows dark mode.
If your model cannot read images, stop and tell the user. The HTML files hold the exact sizes and colours.

## Step 1: apply what is already written (not yet compiled)
Copy these from the extracted zip into the repository, then `dart format`, commit, push, fix CI errors:
- lib/core/theme/app_theme.dart (no Material 3, light and dark)
- lib/core/widgets/floating_nav_bar.dart (new)
- lib/features/shell/shell_screen.dart
- lib/features/quiz/quiz_screen.dart
- test/widget/app_widgets_test.dart
- pubspec.yaml (IBM Plex Sans Arabic, lucide_icons_flutter)
- assets/fonts/ and docs/design/

## Step 2: build the remaining screens, one commit each, keeping CI green
Visual reference: `docs/design/*.png` (and `*.dc.html`; numbers and texts are samples).
1. Subjects > chapters > lectures (additive DB migration only; existing banks and history must survive).
2. Flashcards, error notebook, notes, bookmarks.
3. True/False practice; timed exam and results.
4. English/Arabic terminology writing: per-letter green/red by position, then the correct spelling.
5. Smart revision, weak topics, mastery and readiness (reuse smart_review and learning_engine).
6. PDF import and Gemini generation: per-student key in flutter_secure_storage, connection test,
   changeable provider, review and edit before saving.

## Design rules
- No Material 3. RTL first. Borderless surfaces.
- Only the bottom bar and answer options (and subject tool tiles) float.
- Question box: square-cornered (radius 8) and dark; options are capsules.
- Every percentage has a progress bar. Support light and dark in every screen.
- Libraries follow the Khatwa app (Riverpod 3, go_router, freezed, http): migrate in a separate commit.
  Take libraries and the font only, not Khatwa code or branding. Update AGENTS.md accordingly.
