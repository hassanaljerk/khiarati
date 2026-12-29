import 'dart:convert';
import 'dart:io';

import 'package:khiarati/domain/entities/ai_generated_question.dart';
import 'package:khiarati/domain/entities/ai_generation_request.dart';
import 'package:khiarati/domain/entities/ai_question_type.dart';
import 'package:khiarati/domain/entities/question_difficulty.dart';
import 'package:khiarati/domain/services/ai_generated_questions_parser.dart';
import 'package:khiarati/domain/services/page_processing.dart';
import 'package:khiarati/domain/services/prompt_templates.dart';
import 'package:khiarati/domain/services/question_deduplicator.dart';

Future<void> main() async {
  const SourcePageExtractor extractor = SourcePageExtractor();
  final String source = List<String>.generate(
    10,
    (int i) => 'Page ${i + 1} explains concept number ${i + 1} in detail.',
  ).join('\f');
  final Stopwatch extractWatch = Stopwatch()..start();
  final PageExtractionResult extraction = extractor.extractText(source);
  extractWatch.stop();

  Future<Map<String, Object?>> runProcessor(int concurrency) async {
    final PageByPageProcessor configured =
        PageByPageProcessor(maxConcurrency: concurrency);
    final Stopwatch watch = Stopwatch()..start();
    int firstAcceptedMs = -1;
    int requests = 0;
    int maxActive = 0;
    int active = 0;
    final PageProcessingResult result = await configured.process(
      pages: extraction.pages,
      requestedCount: 20,
      existing: const <DedupeRecord>[],
      generatePage: (SourcePage page) async {
        requests++;
        active++;
        if (active > maxActive) maxActive = active;
        await Future<void>.delayed(const Duration(milliseconds: 15));
        active--;
        if (firstAcceptedMs < 0) {
          firstAcceptedMs = watch.elapsedMilliseconds;
        }
        final int n = page.pageNumber;
        return <AiGeneratedQuestion>[
          AiGeneratedQuestion(
            question: 'What is the unique concept $n on page $n?',
            correctAnswer: 'Answer $n',
            questionType: AiQuestionType.multipleChoice,
            difficulty: QuestionDifficulty.medium,
            options: const <String>['Alpha', 'Bravo', 'Gamma', 'Delta'],
            explanation: 'Grounded in page $n.',
            learningObjective: 'Identify concept $n',
          ),
        ];
      },
    );
    watch.stop();
    return <String, Object?>{
      'concurrency': configured.maxConcurrency,
      'duration_ms': watch.elapsedMilliseconds,
      'first_accepted_ms': firstAcceptedMs,
      'requests': requests,
      'max_active': maxActive,
      'accepted': result.accepted.length,
      'requested': 20,
      'completed_pages': result.completedPages,
      'skipped_pages': result.skippedPages,
      'failed_pages': result.failedPages,
      'all_processed': result.allPagesProcessed,
    };
  }

  final Map<String, Object?> serial = await runProcessor(1);
  final Map<String, Object?> parallel = await runProcessor(2);

  const AiGeneratedQuestionsParser parser = AiGeneratedQuestionsParser();
  const AiGenerationRequest request = AiGenerationRequest(
    materialId: 1,
    materialTitle: 'Benchmark',
    questionType: AiQuestionType.multipleChoice,
    questionCount: 4,
    difficulty: QuestionDifficulty.medium,
    outputLanguage: 'en',
    lectureTitle: 'Benchmark',
    sourceKind: 'text',
    sourceText: 'The cell is the basic unit of life.',
  );
  final String raw = jsonEncode(<String, Object?>{
    'questions': <Map<String, Object?>>[
      for (int i = 1; i <= 4; i++)
        <String, Object?>{
          'question': 'Which option is supported for item $i?',
          'options': <String>['Alpha', 'Bravo', 'Gamma', 'Delta'],
          'correct_answer': 'Alpha',
          'explanation': 'The source supports Alpha.',
          'learning_objective': 'Objective $i',
        },
    ],
  });
  final Stopwatch parseWatch = Stopwatch()..start();
  int parsed = 0;
  for (int i = 0; i < 100; i++) {
    parsed += parser.parse(raw: raw, request: request).questions.length;
  }
  parseWatch.stop();

  final Stopwatch promptWatch = Stopwatch()..start();
  String prompt = '';
  for (int i = 0; i < 100; i++) {
    prompt = const PromptTemplateLibrary().buildExternalPrompt(
      contentType: PromptContentType.multipleChoice,
      questionCount: 4,
      outputLanguage: 'en',
      difficulty: QuestionDifficulty.medium,
      lectureTitle: 'Benchmark',
      sourceText: 'The cell is the basic unit of life.',
    );
  }
  promptWatch.stop();

  final Map<String, Object?> report = <String, Object?>{
    'extraction_pages': extraction.pageCount,
    'extraction_ms': extractWatch.elapsedMilliseconds,
    'serial': serial,
    'parallel': parallel,
    'parse_100_batches_items': parsed,
    'parse_100_batches_ms': parseWatch.elapsedMilliseconds,
    'prompt_100_builds_ms': promptWatch.elapsedMilliseconds,
    'prompt_chars': prompt.length,
    'token_proxy_chars_div_4': (prompt.length / 4).ceil(),
    'live_gemini_metrics':
        'unavailable (no live API key in verification environment)',
  };
  stdout.writeln(const JsonEncoder.withIndent('  ').convert(report));
}
