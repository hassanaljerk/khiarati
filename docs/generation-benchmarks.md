# TASK 17 — Final Performance Benchmarks and Quality Verification

> **Correction (Generation v2 Phase 1, D8):** This is a **mocked local
> microbenchmark**, not a real Gemini performance or quality benchmark. The
> ~49% "speedup" measures only mocked `Future.delayed(15 ms)` scheduling in
> `PageByPageProcessor`; it says nothing about real Gemini latency, throughput
> or cost. The script accepted 10 of 20 requested items because it intentionally
> mocks one item per page, not because the pipeline cannot produce 20. The
> earlier E-013 classification of PDF failure as an environment limitation was
> also wrong: PDF extraction was a code defect (D1), fixed in Phase 1 by sending
> the PDF file itself (`inlineData`/`fileUri`). Real before/after Gemini
> measurement and a 30-question manual-review sample are planned for Phase 6.

Date: 2026-12-29. Environment: Termux on Android, Dart 3.14.3; Flutter
verification runs through GitHub Actions `Verify Tests` (Flutter 3.50.4,
JDK 17). The benchmark script is `tool/benchmark_generation.dart` and uses
deterministic mocked page generation (15 ms simulated request latency per page)
so request counts, concurrency and validation costs are reproducible without
live Gemini credentials.

## Reproducible before/after metrics

Command:

```text
dart --packages=.dart_tool/package_config.json tool/benchmark_generation.dart
```

Source: 10 form-feed-separated pages, 20 requested MCQ items, 10 page requests
(one bounded request per page), unique mocked results. The "before" baseline is
the TASK 11/14 serial page processor (`maxConcurrency: 1`); "after" is the
TASK 15 configurable bounded concurrency (`maxConcurrency: 2`).

| Metric | Serial baseline | Concurrent (2) | Result |
| --- | ---: | ---: | --- |
| Total duration (ms) | 244 | 124 | mocked scheduling only — **not real Gemini performance** |
| Time to first accepted page result (ms) | 31 | 18 | mocked scheduling only |
| Page extraction (10 pages, ms) | 4 | 4 | unchanged/reused |
| Request count | 10 | 10 | no extra requests |
| Max active requests | 1 | 2 | bounded concurrency honored |
| Accepted / requested | 10 / 20 | 10 / 20 | identical partial honesty |
| Completed / skipped / failed pages | 10 / 0 / 0 | 10 / 0 / 0 | all pages processed |
| MCQ parser validation (100 batches, 400 items) | — | 60 ms | deterministic validation |
| Prompt construction (100 builds) | — | 8 ms | shared template builder |
| Prompt payload proxy | — | 8,518 chars / ~2,130 tokens (`chars/4`) | rules/schemas retained |

Persisted page content reuse avoids repeated extraction for unchanged source
content/extraction version; changed content/version reprocesses safely. Live
Gemini latency, real token billing, device memory, physical Android runtime and
real PDF/OCR quality remain **unavailable** in this environment and are not
fabricated. The earlier hand-written PDF extractor tests used simplified PDFs;
native PDF requests now carry the actual PDF file instead of extractor text.

## Quality and compatibility verification

The GitHub Actions suite verifies formatting, localization sync, `flutter
analyze`, and all Flutter unit/widget/integration tests (531 tests at the last
TASK 16 run; final TASK 17 run recorded in `TASKS.md`/`ERRORS.md`). Covered:

- all eight content types and their actual parser/schema mappings;
- MCQ four-option, single-answer, duplicate/ambiguous-option, length-balance and
  explanation rules;
- literal English terminology substring/English-term validation and rejection of
  translated/invented/misspelled/non-literal terms;
- page boundaries, blank-page skips, OCR-required failures, page attribution,
  cancellation/resume/retry-failed and cross-page duplicate filtering;
- malformed JSON/schema rejection, rate-limit/backoff/timeout handling,
  progressive batch persistence and duplicate prevention;
- existing data/history preservation and migration compatibility tests.

No broad fixes were needed in TASK 17; it is a verification/benchmark pass over
TASK 02–16 behavior.
