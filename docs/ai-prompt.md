# Khiarati prompt for any AI assistant (copy-paste)

Use this prompt to turn your study material into a Khiarati-importable payload.
It is tool-agnostic and works with any capable AI assistant that can read your
files and return JSON — text or chat based, whichever you use. The canonical,
copy-ready text lives **inside the app**: open
**Import → Question generation prompt** (or **Settings → Tools**). It is
generated from `lib/domain/services/question_prompt.dart`, so the app, the
parser and this document describe the same protocol.

## Two variants

| Variant | `explanation` field | Use it when |
| --- | --- | --- |
| **No explanations** | always `""` | you want the smallest JSON and the fastest review |
| **With explanations** | a short, source-supported note | you want feedback after answering |

Everything else is identical in both variants.

## What the prompt requires

- Direct, non-repetitive questions built **only** from the uploaded source.
- Comprehensive coverage of chapters, notes, tables, names, dates and terms.
- Exactly four options, exactly one correct, no "all of the above", distractors
  that are plausible and similar in length.
- The correct index spread evenly across `0`, `1`, `2` and `3`; when the options
  are reordered, `correctAnswerIndex` must be updated.
- `difficulty` of `easy`, `medium` or `hard`, and a `topic` for every question.
- Batches of complete JSON with continuous ids (never restarting numbering).
- A short coverage report outside each JSON batch.

The app accepts only the schema in `docs/json-protocol.md`.
