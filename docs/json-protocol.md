# Khiarati JSON import protocol — KQ2 (with legacy KHIARATI_MCQ_V1)

Khiarati imports multiple-choice questions from a single JSON object. The
default, recommended format is the compact **KQ2** format (`"f": "KQ2"`).
Legacy **`KHIARATI_MCQ_V1`** payloads remain fully supported for backward
compatibility with previously generated payloads and existing banks.

The payload is produced by an AI assistant from the student's study material and
pasted into the **Import questions** screen. There is no network step: parsing,
validation and storage all happen on the device.

---

## 1. KQ2 canonical shape

```json
{
  "f": "KQ2",
  "n": "Human Anatomy",
  "l": "en",
  "q": [
    {
      "i": "1",
      "t": "Which organ pumps blood throughout the body?",
      "o": ["Liver", "Heart", "Lung", "Kidney"],
      "a": "Heart",
      "e": "The heart pumps blood throughout the body through the circulatory system."
    }
  ]
}
```

An Arabic bank is identical except for the language code and the text:

```json
{
  "f": "KQ2",
  "n": "اللغة العربية - النحو",
  "l": "ar",
  "q": [
    {
      "i": "1",
      "t": "ما هو المبتدأ في جملة «الطالبُ مجتهدٌ»؟",
      "o": ["الطالبُ", "مجتهدٌ", "جملة كاملة"],
      "a": "الطالبُ",
      "e": "المبتدأ هو الاسم الذي نبدأ به الجملة الاسمية."
    }
  ]
}
```

Mixed-language content is supported; each question keeps its own script and is
never translated.

## 2. KQ2 field dictionary

| Key | Meaning |
| --- | --- |
| `f` | Format identifier: `KQ2` |
| `n` | Question bank name (suggested name; editable before creation) |
| `l` | Language: `ar`, `en` (or `mixed` for mixed banks) |
| `q` | Questions array |
| `i` | Unique question ID within the bank |
| `t` | Question text |
| `o` | Answer options (at least two, normally four) |
| `a` | Exact text of the correct option |
| `e` | Educational explanation (required) |

Do not require unnecessary metadata: KQ2 has no `format`, `title`, `options`,
`correctAnswerIndex`, `difficulty` or `topic` fields. Extra unknown fields are
ignored rather than treated as data.

## 3. KQ2 validation rules

The importer reports every finding and never silently accepts a broken question.
Invalid questions are rejected with an error that names the affected question
(its 1-based position and id), while valid questions can still be reviewed and
imported.

Fatal (the whole payload is refused, nothing is imported):

- the text is not valid JSON;
- the top-level value is not an object;
- `f` is missing or is not exactly `KQ2`;
- `n` is missing or empty;
- `q` is missing, empty, or not an array.

Per question (the question is refused, the rest still import):

- `i` missing/empty, or duplicated within the payload after trimming
  surrounding whitespace (the first **valid** occurrence is kept, later valid
  ones are reported as duplicates; an invalid first occurrence does not block
  a later valid question with the same id);
- `t` missing, non-string or empty;
- `o` missing, non-list, fewer than two entries, any option non-string/empty,
  or a duplicated trimmed option (so exactly one choice can be correct);
- `a` missing, not a string, or not matching one option **exactly**
  (case-sensitive, no index or near-match fallback);
- `e` missing, non-string or empty — every KQ2 question must include an
  explanation;
- fields exceeding the import limits are rejected with a limit error.

A question item that is not a JSON object is reported as well.

### Limits

To keep parsing responsive and memory-bounded, imports enforce these limits
(`ImportLimits` in `lib/domain/services/import_validation.dart`):

- raw payload: 2 MiB;
- questions per payload: 2000;
- question id: 256 characters;
- bank/lecture title: 500 characters;
- question text: 20,000 characters;
- option text: 4,000 characters;
- explanation: 40,000 characters;
- topic: 2,000 characters;
- description: 40,000 characters.

Question ids are normalized by trimming leading/trailing whitespace before
duplicate detection and storage. Imported questions are also revalidated at the
persistence boundary (`ImportService.commit` and
`ImportService.saveGeneratedLecture`) so a malformed preview cannot bypass the
parser.

## 4. Import preview and bank naming

Before committing, the app shows: the bank name, language, the number of
questions detected, how many are valid/invalid/duplicate, distinct topics (when
present), and **every valid question** with its text, all options (correct one
marked), correct answer and explanation in the shared explanation card.

When the import creates a new bank, the `n` suggested name is shown in an
editable **Bank name** field. The user can keep or replace it; a non-empty name
is required. The final approved name is the one used when creating the bank.
Existing banks can also be renamed from the Banks list; renaming changes only
the title and never touches questions, question IDs, attempts, mastery or
learning history.

If a bank with the approved name already exists (case-insensitive), the app
warns and offers to import into the existing bank instead of accidentally
creating a duplicate, with an explicit option to create a new bank anyway.
Double-tapping Import cannot create two banks; the button is disabled while the
transaction runs and the preview closes after success.

The import destination may also be the current bank or an existing **study
group**. Choosing a group shows how many questions will be new, how many
already exist in the bank, how many will be added to the group, and how many are
already members. This choice is interface state only — it is never written into
the JSON. Questions are still stored once in the bank; the group receives
membership rows in the same database transaction.

## 5. Duplicate policy on re-import

Question identity is the pair **(bank, `i`/`id`)**:

- A new id is inserted.
- A repeat id with **identical** content is skipped; nothing changes.
- A repeat id whose content changed is updated **in place**. Its row id — and
  therefore all of its learning history — is preserved. If the question wording
  or the correct answer changed, mastery is revoked but the attempt history
  remains, so the student must earn mastery again.
- Questions with the same text but a different id are kept as **separate**
  questions; the app never assumes they are duplicates.
- Questions from previous imports that are absent from the new payload are left
  untouched.

No migration is required for KQ2: it stores into the same banks, questions,
options, question_stats and attempts tables as the legacy format. Existing
banks, answers, mastery history, study groups and backups are untouched.

## 6. Backward compatibility — legacy `KHIARATI_MCQ_V1`

Payloads with `"format": "KHIARATI_MCQ_V1"` are still parsed with the original
rules: `title`, optional `description`/`language`, a `questions` array with
`id`, `question`, `options` (≥ 2), `correctAnswerIndex` or `correctAnswer`,
optional `explanation`, `topic` and `difficulty`. Existing fixtures and tests
for legacy payloads remain in place. KQ2 is the default everywhere: the
embedded prompt, the Insert example button, documentation and new tests.

Legacy ids are trimmed for duplicate detection and storage. A malformed
`correctAnswerIndex` (non-integral/non-numeric) is rejected rather than silently
ignored; if both `correctAnswerIndex` and `correctAnswer` are supplied they
must identify the same option. Unknown `difficulty` values produce a warning
only for otherwise valid imported questions.

## 7. Nothing is invented

The importer stores exactly what the payload contains. It never fabricates an
answer, never fills a missing explanation, and never translates content. If the
source does not clearly establish a correct answer, that question should be left
out of the payload by the AI rather than guessed.

## 8. Prompt

The complete KQ2 generation prompt is embedded in the application
(`lib/domain/services/question_prompt.dart`), displayed verbatim in **Import →
Question generation prompt** / **Settings → Tools**, and copied in full by the
Copy prompt button. It is also reproduced in `docs/ai-prompt.md`.
