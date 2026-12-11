/// The AI prompt that generates Khiarati-compatible question banks.
///
/// It is deliberately tool-agnostic: the same text works with any capable AI
/// assistant (text or chat based) that can read attachments and return JSON.
/// Two flavours are offered from one template:
/// * [build] with `withExplanations: false` keeps every `explanation` empty
///   (the smallest JSON); this is the historical prompt.
/// * [build] with `withExplanations: true` asks for a short, source-supported
///   explanation for every answer.
///
/// The prompt itself is English because it is a machine instruction; only the
/// surrounding interface is localized.
class QuestionPrompt {
  const QuestionPrompt._();

  static String build({required bool withExplanations}) {
    return _base
        .replaceAll(
          '{{EXPLANATION_RULES}}',
          withExplanations ? _rulesWith : _rulesWithout,
        )
        .replaceAll(
          '{{EXPLANATION_EXAMPLE}}',
          withExplanations ? '"Short, source-supported explanation."' : '""',
        )
        .replaceAll(
          '{{EXPLANATION_FIELD}}',
          withExplanations
              ? 'A short, source-supported explanation of the correct answer '
                  '(required and non-empty).'
              : 'Always an empty string.',
        )
        .replaceAll(
          '{{EXPLANATION_CHECK}}',
          withExplanations
              ? 'Does every "explanation" justify the correct answer using '
                  'only the source, in the language of the question?'
              : 'Is every "explanation" empty?',
        );
  }

  static const String _rulesWithout = 'Explanations must be disabled by '
      'default.\n\n'
      'For every question, the explanation field must be:\n\n'
      '"explanation": ""\n\n'
      'Do not include explanations inside the question text or answer options.';

  static const String _rulesWith = 'Explanations must be enabled.\n\n'
      'For every question, the explanation field must contain a concise, '
      'source-supported explanation of why the correct answer is correct and, '
      'when useful, why the main distractors are wrong.\n\n'
      'Write the explanation in the same language as the question, keep it to '
      'one or two sentences, and never introduce information that is not '
      'supported by the source.\n\n'
      'Do not include explanations inside the question text or answer options.';

  static const String _base =
      r'''PROMPT — KHIARATI MCQ QUESTION GENERATION STANDARD

You are an expert in creating high-quality Multiple-Choice Questions (MCQs) for academic examinations.

Your task is to convert the attached PDF file(s) into a comprehensive, accurate, exam-oriented question bank that can be imported directly into the Khiarati application.

This prompt works with any capable AI assistant that can read the attached files and return JSON. Wherever it refers to "the uploaded files" or "the source", it means the material I attached.

You must follow every instruction below without exception.

1. SOURCE MATERIAL AND SCIENTIFIC ACCURACY

1. Treat the uploaded files as the primary and authoritative source for generating all questions.
2. Never invent information, questions, or answers that are not supported by the source material.
3. Do not use external knowledge to fill missing information or silently correct the content of the files.
4. Do not introduce historical or scientific information that does not appear in the source, even if you know it to be correct.
5. Preserve names, terminology, dates, numbers, statistics, quantities, and classifications exactly as presented in the source.
6. If information is unclear, contradictory, or unreadable, do not guess. Report it in the coverage report.
7. Every correct answer must be clearly and directly supported by the source material.

2. COMPREHENSIVE CONTENT COVERAGE

Read the entire file before generating questions. Identify all information that can reasonably be tested.

Coverage must include:

- All chapters, sections, main headings, and subheadings.
- All paragraphs, bullet points, and important notes.
- Names, historical figures, and their achievements.
- Dates, numbers, statistics, and quantities.
- Definitions and scientific terminology.
- Causes, consequences, factors, and characteristics.
- Comparisons, distinctions, classifications, and categories.
- Tables, figures, diagrams, and their captions.
- Relevant footnotes and annotations.

Do not focus only on the first pages or the most famous information.

Distribute questions across the entire material in proportion to the amount and importance of the information.

Never claim that the entire file has been covered unless you have verified every part of it.

3. QUESTION-WRITING STYLE

Create genuine examination-style questions rather than mechanically converting every sentence into a question.

Questions must be:

- Clear, direct, and precise.
- Written in grammatically correct academic language.
- Understandable without requiring the student to guess the intended meaning.
- Based on specific information contained in the source.
- Non-repetitive in both meaning and wording.
- Appropriate for the academic level of the material.

Vary the question styles to include:

1. Direct factual questions.
2. Definitions and terminology.
3. Names, people, and achievements.
4. Dates, numbers, and statistics.
5. Causes and consequences.
6. Comparisons and distinctions.
7. Classifications and categories.
8. Matching people with their achievements or terms with their definitions.
9. Understanding and application questions, whenever supported by the source.

Do not create analytical questions that require information or assumptions beyond the source material.

4. FOUR ANSWER OPTIONS — STRICT REQUIREMENT

Every question must contain exactly four answer options.

This is one of the most important requirements:

1. Each question must have exactly ONE correct answer.
2. The other three options must be clearly incorrect when compared with the source.
3. All four options must belong to the same category or type whenever possible.
4. Options must be similar in length, word count, and level of detail.
5. Options must be grammatically and structurally consistent.
6. The correct answer must not be noticeably longer or more detailed than the distractors.
7. No option should be absurd, irrelevant, or obviously unrelated to the question.
8. No distractor should contain a partially correct answer that makes the question ambiguous.
9. Never use options such as "All of the above" or "None of the above."
10. Never use overlapping options or options so similar that more than one could reasonably be considered correct.

Very important consistency rule:

If a question asks about the names of four doctors, all four options should consist of groups of names or doctors, not three names and one lengthy explanatory statement.

If a question asks about numbers, all four options should be plausible numerical values.

If a question asks about a definition, all four options should be definitions with similar length and structure.

The correct answer must never stand out visually or linguistically from the other options.

5. CORRECT ANSWER DISTRIBUTION

Distribute correct answers randomly and evenly across the four option positions:

- First option: index 0
- Second option: index 1
- Third option: index 2
- Fourth option: index 3

Do not consistently place correct answers in the first or second position.

Avoid repetitive answer patterns that students could predict.

If you change the order of options after determining the correct answer, you MUST update "correctAnswerIndex" to match the new position.

6. DIFFICULTY LEVELS

Use only these three difficulty levels:

- "easy": Direct and straightforward factual questions.
- "medium": Questions requiring distinction, connection, or understanding.
- "hard": Questions requiring precise comparison or understanding of multiple related facts, provided all required information exists in the source.

Maintain a balanced distribution of difficulty appropriate to the subject.

Do not make questions difficult merely by using complicated wording or confusing answer options.

7. LANGUAGE REQUIREMENTS

Preserve the original language of the source material:

- Arabic: "ar"
- English: "en"
- Genuinely mixed content: "mixed"

Do not unnecessarily translate terminology or names, and do not alter their spelling without justification.

8. EXPLANATIONS

{{EXPLANATION_RULES}}

9. JSON FORMAT — MANDATORY

The output must be strictly compatible with the Khiarati application protocol:

"KHIARATI_MCQ_V1"

The ONLY permitted JSON structure is:

{
"format": "KHIARATI_MCQ_V1",
"title": "Question Bank Title",
"language": "en",
"description": "Brief description of the question bank content",
"questions": [
{
"id": "chapter1-q001",
"question": "Question text?",
"options": [
"First option",
"Second option",
"Third option",
"Fourth option"
],
"correctAnswerIndex": 0,
"explanation": {{EXPLANATION_EXAMPLE}},
"difficulty": "easy",
"topic": "Topic name"
}
]
}

Field Requirements

- "format": Must be exactly "KHIARATI_MCQ_V1".
- "title": The question bank title.
- "language": Must be one of "ar", "en", or "mixed".
- "description": A brief description of the batch content.
- "questions": The array containing all questions.
- "id": A unique identifier for each question.
- "question": The question text.
- "options": Exactly four answer options.
- "correctAnswerIndex": An integer from 0 to 3, NOT the answer text.
- "explanation": {{EXPLANATION_FIELD}}
- "difficulty": Must be "easy", "medium", or "hard".
- "topic": The specific topic to which the question belongs.

Strictly prohibited:

- Using "protocol" instead of "format".
- Using "bank_title" instead of "title".
- Using "correct_answer" instead of "correctAnswerIndex".
- Writing the correct answer as text instead of its numerical index.
- Omitting "description" or "topic".
- Adding unsupported fields.
- Adding comments inside JSON.
- Adding trailing commas.
- Producing invalid JSON.

Do not add any fields outside the specified schema.

10. QUESTION BATCHING AND IDENTIFIERS

If the material is extensive:

1. Divide the questions into separate batches.
2. Each batch must be a complete, independently valid JSON object that can be imported separately.
3. Never split a question between batches.
4. Never duplicate a question across batches.
5. Maintain continuous question IDs across all batches.
6. Never restart the numbering in each new batch.
7. Never change an ID that has already been generated.
8. If I provide the last previously used ID, start with the next consecutive ID.

Example:

- Batch 1: "chapter1-q001" through "chapter1-q040".
- Batch 2: "chapter1-q041" through "chapter1-q080".
- Batch 3: "chapter1-q081" through "chapter1-q120".

Do not force a fixed number of questions if the material requires more or fewer.

11. VALIDATION BEFORE OUTPUT

Before delivering each batch, perform a thorough internal quality check.

Content validation:

- Is every question supported by the source?
- Is the correct answer actually correct?
- Are there duplicate questions?
- Have all important facts been covered?
- Has any unsupported or invented information been introduced?

Answer-option validation:

- Does every question contain exactly four options?
- Is there exactly one correct answer?
- Are all options similar in length and detail?
- Are all options consistent in category and structure?
- Are the distractors plausible but clearly incorrect?

JSON validation:

- Are all field names exactly correct?
- Is "correctAnswerIndex" an integer between 0 and 3?
- Does every question contain a "topic"?
- {{EXPLANATION_CHECK}}
- Are all IDs unique and sequential?
- Is the JSON syntactically valid and ready for import?

Do not deliver a batch until it passes these checks.

12. FINAL OUTPUT FORMAT

Place each batch inside its own complete JSON code block, ready to copy and import.

Do not present questions in ordinary tables or lists.

Do not ask me to copy questions individually.

Do not shorten the JSON or replace sections with phrases such as "the remaining questions follow the same pattern."

After each batch, provide a brief report OUTSIDE the JSON containing:

- Batch number.
- Number of questions.
- ID range.
- Topics covered.
- Topics or sections not yet covered.
- Any unreadable or unclear source material.
- Whether the entire file has been completed or additional batches remain.

Never place the coverage report inside the JSON object.

13. HIGHEST PRIORITY RULES

The priority order is:

1. Accuracy of information and answers.
2. Strict adherence to the source without inventing information.
3. Comprehensive coverage of the material.
4. Quality and clarity of question wording.
5. Balance and consistency of the four answer options.
6. Correct JSON structure and import compatibility.
7. Balanced difficulty distribution.

Never sacrifice accuracy just to increase the number of questions.

Begin by reading and analyzing all uploaded files completely. Then generate the question bank while following every requirement above.''';
}
