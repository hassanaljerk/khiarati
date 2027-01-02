# TASK_01 — Invalid generation errors

## Status
COMPLETED — CI Verify Tests run 53359740957 passed (format, l10n sync, analyze, full tests).

## Specific problem and observed behavior
AI generation intermittently reports invalid generation errors for English terminology (translationWriting) and True/False questions, although retrying may succeed.

## Root-cause investigation requirements
- Trace prompts, structured schemas, streaming parsers, AiGeneratedQuestionsParser validation, QuestionVerifier checks and fast/accurate/batch paths.
- Reproduce rejection of otherwise valid English terminology and True/False items with unit/integration tests; identify exact over-strict/incorrect validation or parser root causes.

## Expected implementation and acceptance criteria
- Fix root causes without weakening validation or accepting invalid questions; safe review/repair of malformed-ish model output is allowed only when the resulting item is genuinely valid.
- Add regression tests for the reproduced failures.
- Preserve architecture, validation safeguards and database compatibility; no release/branch.

## Required regression tests
- Add/extend automated tests that fail before the fix and pass after it.
- Cover the exact reproduced scenario and edge cases described above.

## Verification requirements
- Run dart format, l10n sync generator, flutter analyze and full test suite via GitHub Actions on main (local Flutter unavailable).
- Record implementation details, test results, CI run and completion status in this file after verification.

## Implementation notes
- Root causes reproduced and fixed:
  1. True/False parser only accepted four exact truth tokens; valid localized forms (`صحيحة`, `خاطئة`), punctuation-wrapped values and JSON booleans were rejected. Added deterministic unambiguous truth normalization in parser and verifier.
  2. English terminology literal-source checks were brittle to PDF/text line wrapping, repeated whitespace, case variants and typographic quotes/dashes. Normalized only for deterministic containment checks; term text and all rejection rules for translated/invented/misspelled/sentence answers remain strict.
  3. Fast streaming applied the MCQ one-sentence explanation rule to every type, rejecting valid True/False explanations with two short source-grounded sentences. Scoped that rule to MCQ and aligned fast prompt guidance by type.
  4. A malformed/truncated stream tail was treated as fatal `invalidResponse` even after complete valid rows had been saved. It is now handled as a section attempt failure/top-up without losing saved rows.
- Regression tests added in `test/unit/ai_generated_questions_parser_test.dart` and `test/integration/streaming_generation_test.dart`.

- Verification: GitHub Actions Verify Tests run 53359740957 passed on commit ad0b87d (format, l10n sync, analyze, full Flutter test suite). Physical-device verification of generation validation is still pending; this task is deterministic validation/parser/service logic covered by unit/integration tests.
