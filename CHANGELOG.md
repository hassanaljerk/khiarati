# Changelog

All notable changes to Khiarati are documented here. The format loosely follows
[Keep a Changelog](https://keepachangelog.com/); versions match the Android
release tags (`vMAJOR.MINOR.PATCH`).

## [Unreleased]

## [0.1.1] - 2026-12-11

### Added
- **Browse questions** — a read-only screen listing every question in a bank with
  the correct answer, explanation, difficulty, your last answer and your status,
  with search.
- **Review your answers** after a session — expand each result to compare your
  choice with the correct one.
- **Insert example** button on the import screen.
- `docs/chatgpt-prompt.md` — a copy-paste prompt for ChatGPT.
- Quiz session integration test.

### Changed
- Release APKs are now **release-signed** with Khiarati's own key
  (`CN=Khiarati`); the signing secrets are configured on the repository.

## [0.1.0] - 2026-12-10

### Added
- First release. Offline-first, bilingual (Arabic/English) multiple-choice study
  app.
- Import of `KHIARATI_MCQ_V1` JSON (paste → validate → preview → commit) with a
  full validation report.
- Learning engine: per-question history, mastery after N consecutive correct
  answers, incorrect answers revoke mastery but never erase history.
- Five review modes: Smart Retry, Full Review, Wrong Answers Only, All
  Questions, Mastered.
- Question banks (create, import, search, sort, rename, delete) with
  independent progress.
- Statistics: totals, mastery, accuracy, a 7-day activity chart, per-bank
  progress and most-missed questions.
- Settings: language, theme, mastery threshold, default mode, order, backup and
  restore, reset.
- Light and dark themes; Arabic (RTL) and English (LTR) interfaces.
- Original branding (logo, adaptive + legacy launcher icons) and bundled fonts.
- Android release pipeline (analyze, test, split-per-ABI APK, GitHub Release on
  tag).
