# Khiarati prompt for ChatGPT (copy‑paste)

Use this prompt to turn your study material into a Khiarati‑importable payload.
It produces output the app accepts without editing.

---

## 1. The prompt

> You are generating multiple‑choice questions for a mobile study app from the
> attached material.
>
> Return **only a single JSON object** — no explanation, no Markdown code fences,
> no comments. Use exactly this schema:
>
> ```
> {
>   "format": "KHIARATI_MCQ_V1",
>   "title": "<short bank title>",
>   "language": "<ar or en, matching the source>",
>   "description": "<optional>",
>   "questions": [
>     {
>       "id": "<stable unique id, e.g. topic-001>",
>       "question": "<the question>",
>       "options": ["<choice 1>", "<choice 2>", "<choice 3>", "<choice 4>"],
>       "correctAnswerIndex": <0-based index of the correct option>,
>       "explanation": "<one or two sentences, only if the source supports it>",
>       "difficulty": "<easy|medium|hard>",
>       "topic": "<short topic label>"
>     }
>   ]
> }
> ```
>
> Rules:
> 1. Keep each question in the **source language**; never translate the material.
> 2. Give every question a **stable, unique `id`**.
> 3. Provide **at least two** `options`; any number is allowed.
> 4. `correctAnswerIndex` must point to the correct option; never guess. If the
>    source does not clearly establish the answer, omit that question.
> 5. Write an `explanation` only when it is supported by the source.
> 6. Keep the material's terminology exact.
>
> Generate as many questions as the material supports.

---

## 2. What to attach

Attach or paste your lecture notes, slides, a chapter, or images of a page. The
material is the source of truth: Khiarati will store exactly what ChatGPT sends.

## 3. How to bring it into Khiarati

1. Copy the JSON object ChatGPT returns.
2. Open Khiarati → **Import questions**.
3. Tap **Paste from clipboard** (or paste manually).
4. Tap **Validate** and check the preview (valid / invalid / duplicates, topics,
   examples).
5. Tap **Import**. The bank is ready to study immediately.

> Tip: the import screen's **Insert example** button fills the editor with a
> valid template if you want to see the shape first.

## 4. Common validation messages

| Message | Meaning |
| --- | --- |
| “The format must be KHIARATI_MCQ_V1” | The `format` field is wrong or missing. |
| “A stable question id is required.” | A question has no `id`. |
| “The correct answer index is missing or out of range.” | `correctAnswerIndex` is absent or does not point to a real option. |
| “At least two answer choices are required.” | `options` has fewer than two entries. |
| “Duplicate question id …” | Two questions share an `id`; keep ids unique. |

See [`json-protocol.md`](json-protocol.md) for the complete specification.
