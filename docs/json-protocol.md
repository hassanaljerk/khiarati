# Khiarati JSON import protocol — `KHIARATI_MCQ_V1`

Khiarati imports multiple-choice questions from a single JSON object. The
protocol identifier is **`KHIARATI_MCQ_V1`** and must appear verbatim in the
`format` field. No other value is accepted.

The payload is produced by an AI assistant from the student's study material and
pasted into the **Import questions** screen. There is no network step: parsing,
validation and storage all happen on the device.

---

## 1. Canonical shape

```json
{
  "format": "KHIARATI_MCQ_V1",
  "title": "Human Anatomy - Chapter 1",
  "language": "en",
  "description": "Introduction to human anatomy",
  "questions": [
    {
      "id": "anatomy-q001",
      "question": "Which organ pumps blood throughout the body?",
      "options": ["Liver", "Heart", "Kidney", "Lung"],
      "correctAnswerIndex": 1,
      "explanation": "The heart pumps blood through the circulatory system.",
      "difficulty": "easy",
      "topic": "Cardiovascular System"
    }
  ]
}
```

An Arabic bank is identical except for the language code and the text:

```json
{
  "format": "KHIARATI_MCQ_V1",
  "title": "اللغة العربية - النحو",
  "language": "ar",
  "questions": [
    {
      "id": "ar-q001",
      "question": "ما هو المبتدأ في جملة «الطالبُ مجتهدٌ»؟",
      "options": ["الطالبُ", "مجتهدٌ", "جملة كاملة"],
      "correctAnswerIndex": 0,
      "explanation": "المبتدأ هو الاسم الذي نبدأ به الجملة الاسمية.",
      "difficulty": "easy",
      "topic": "الجملة الاسمية"
    }
  ]
}
```

Mixed-language banks are allowed: the `language` field is descriptive metadata;
each question keeps whatever script it was written in and is never translated.

---

## 2. Top-level fields

| Field | Required | Type | Notes |
| --- | --- | --- | --- |
| `format` | yes | string | Exactly `KHIARATI_MCQ_V1`. |
| `title` | yes | string | Bank name shown in the library. Non-empty. |
| `questions` | yes | array | At least one question. |
| `language` | no | string | `ar`, `en`, or another code. Defaults to `en`. |
| `description` | no | string | Optional bank description. |

## 3. Question fields

| Field | Required | Type | Notes |
| --- | --- | --- | --- |
| `id` | yes | string or int | Stable identity **within the bank**. Used for duplicate detection. |
| `question` | yes | string | The prompt. Non-empty. |
| `options` | yes | array of strings | At least two, each non-empty. Any count ≥ 2 is accepted. |
| `correctAnswerIndex` | yes\* | integer | 0-based index into `options`. Must be in range. |
| `correctAnswer` | yes\* | string | Alternative to the index: exact text of the correct option. |
| `explanation` | no | string | Shown after answering. |
| `topic` | no | string | Free text; shown as a chip and grouped in the preview. |
| `difficulty` | no | string | `easy`, `medium` (or `intermediate`), `hard` (or `difficult`). |

\* Provide **either** `correctAnswerIndex` **or** `correctAnswer`. If both are
present the index wins. If neither resolves to a valid option the question is
rejected — the app never guesses a correct answer.

The option order in the JSON is the **canonical** order. The app shuffles the
display order during study so a generator that always puts the correct answer
first cannot be memorised by position; `correctAnswerIndex` always refers to the
order written here.

---

## 4. Validation rules

The importer reports every finding and never silently accepts a broken question.

Fatal (the whole payload is refused, nothing is imported):

- the text is not valid JSON;
- the top-level value is not an object;
- `format` is missing or is not `KHIARATI_MCQ_V1`;
- `title` is missing or empty;
- `questions` is missing, empty, or not an array.

Per question (the question is refused, the rest still import):

- `id` missing/empty, or duplicated within the payload (the first occurrence is
  kept, later ones are reported as duplicates);
- `question` missing or empty;
- `options` missing or fewer than two entries, or any option empty/non-string;
- `correctAnswerIndex` missing, not an integer, or out of range, and no valid
  `correctAnswer` fallback.

Warning (the question is imported, with a note):

- `difficulty` is present but not one of the recognised labels — it is stored as
  unspecified.

## 5. Import preview

Before committing, the app shows: the bank title, description, language, the
number of questions detected, how many are valid/invalid/duplicate, the distinct
topics, and the first two example questions. The import button is enabled only
when at least one question is valid.

The interface also asks for an **import destination**: the current bank (or a
new bank when opened from Home), or an existing **study group**. Choosing a
group shows how many questions will be new, how many already exist in the bank,
how many will be added to the group, and how many are already members. This
choice is interface state only — it is never written into the JSON and does not
change the protocol. Questions are still stored once in the bank; the group
receives membership rows in the same database transaction.

## 6. Duplicate policy on re-import

Question identity is the pair **(bank, `id`)**:

- A new `id` is inserted.
- A repeat `id` with **identical** content is skipped; nothing changes.
- A repeat `id` whose content changed is updated **in place**. Its row id — and
  therefore all of its learning history — is preserved. If the question wording
  or the correct answer changed, mastery is revoked but the attempt history
  remains, so the student must earn mastery again.
- Questions with the same text but a different `id` are kept as **separate**
  questions; the app never assumes they are duplicates.
- Questions from previous imports that are absent from the new payload are left
  untouched.

## 7. Practical guidance for the AI assistant

Ask the AI for output that is *only* a JSON object:

> Generate multiple-choice questions from the attached material as a single JSON
> object using the KHIARATI_MCQ_V1 format: a `title`, a `language` code, and a
> `questions` array where each item has a stable `id`, the `question` text, an
> `options` array, a `correctAnswerIndex`, and an `explanation` when the source
> supports one. Do not wrap the JSON in Markdown fences. Do not translate the
> source content.

The importer also strips a single surrounding ```` ```json ... ``` ```` fence if
present, but JSON without fences is preferred and validated the same way.

## 8. Nothing is invented

The importer stores exactly what the payload contains. It never fabricates an
answer, never fills a missing explanation, and never translates content. If the
source does not clearly establish a correct answer, that question should be left
out of the payload by the AI rather than guessed.
