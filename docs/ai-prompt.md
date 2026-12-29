# Khiarati AI prompt library

Khiarati embeds a complete, internal prompt library for every supported content
type:

1. Multiple Choice Questions
2. True / False
3. Fill in the Blank
4. Open-ended Questions and Answers
5. English Terminology Extraction
6. Definitions
7. Understanding and Analysis
8. Flashcards

The single source of truth is `lib/domain/services/prompt_templates.dart`
(`PromptTemplateLibrary`). It contains shared global instructions, specialized
type modules, validation requirements, examples, JSON output contracts and
Gemini response schemas. Internal Gemini generation (`AiPromptEngine`) and the
external copy-prompt screen (`PromptScreen`) both build from this library; the
copy screen injects the selected content type, requested count, output language,
difficulty, lecture/exercise title, optional pasted source content and the exact
JSON output contract. Both internal and external MCQ prompts include the same
shared global rules and specialized MCQ rules; external MCQ copy remains
importable KQ2, and the other content types use their actual parser JSON
contracts.

English Terminology Extraction is specialized: it extracts only English
terminology literally present in the original Arabic source, never translates
or invents English terms, preserves exact spelling and complete multi-word
terminology, and verifies every term against the source.

The canonical copy-ready prompt is always generated and shown inside the app by
opening **Import → Question generation prompt** or **Settings → Tools**.

## KQ2 field dictionary

| Key | Meaning |
| --- | --- |
| `f` | Format identifier: `KQ2` |
| `n` | Question bank name |
| `l` | Language: `ar` or `en` |
| `q` | Questions array |
| `i` | Unique question ID |
| `t` | Question text |
| `o` | Answer options |
| `a` | Exact correct answer |
| `e` | Educational explanation |

The parser, validation rules and legacy `KHIARATI_MCQ_V1` compatibility are
documented in `docs/json-protocol.md`. The obsolete no-explanation /
with-explanation prompt variants have been removed.
