import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/domain/entities/ai_generated_question.dart';
import 'package:khiarati/domain/entities/ai_generation_request.dart';
import 'package:khiarati/domain/entities/ai_question_type.dart';
import 'package:khiarati/domain/entities/question_difficulty.dart';
import 'package:khiarati/domain/services/ai_generated_questions_parser.dart';
import 'package:khiarati/domain/services/content_fingerprint.dart';
import 'package:khiarati/domain/services/page_processing.dart';
import 'package:khiarati/domain/services/question_deduplicator.dart';

void main() {
  const SourcePageExtractor extractor = SourcePageExtractor();
  const PageByPageProcessor processor = PageByPageProcessor();

  AiGeneratedQuestion question(
    String text, {
    String answer = 'Alpha',
  }) {
    return AiGeneratedQuestion(
      question: text,
      correctAnswer: answer,
      questionType: AiQuestionType.multipleChoice,
      difficulty: QuestionDifficulty.medium,
      options: const <String>['Alpha', 'Bravo', 'Gamma', 'Delta'],
      explanation: 'Grounded in the source.',
      learningObjective: 'Objective for $text',
    );
  }

  AiGeneratedQuestion pageQuestion(SourcePage page) {
    const List<String> tokens = <String>[
      'alpha',
      'bravo',
      'charlie',
      'delta',
      'echo',
      'foxtrot',
    ];
    final String token = tokens[(page.pageNumber - 1) % tokens.length];
    return AiGeneratedQuestion(
      question: 'What is the $token fact for page ${page.pageNumber}?',
      correctAnswer: 'Answer $token',
      questionType: AiQuestionType.multipleChoice,
      difficulty: QuestionDifficulty.medium,
      options: const <String>['Alpha', 'Bravo', 'Gamma', 'Delta'],
      explanation: 'Grounded in the source.',
      learningObjective: 'Identify $token on page ${page.pageNumber}',
    );
  }

  test('text extraction preserves page order, numbers, identity and blanks',
      () {
    final PageExtractionResult result = extractor.extractText(
      'Page one content.\f\fPage three content.',
      sourceTitle: 'Notes',
    );
    expect(result.pageCount, 3);
    expect(result.pages[0].pageNumber, 1);
    expect(result.pages[0].text, 'Page one content.');
    expect(result.pages[1].pageNumber, 2);
    expect(result.pages[1].isBlank, isTrue);
    expect(result.pages[2].pageNumber, 3);
    expect(result.pages[2].text, 'Page three content.');
    expect(
        result.pages
            .every((SourcePage p) => p.sourceId == result.sourceFingerprint),
        isTrue);
    expect(result.pages[0].reference, contains('#page:1'));
    expect(result.extractionVersion, SourcePageExtractor.extractionVersion);
  });

  test('PDF extraction detects pages, reads text and flags OCR-required pages',
      () {
    const String pdf = '''%PDF-1.4
1 0 obj << /Type /Catalog /Pages 2 0 R >> endobj
2 0 obj << /Type /Pages /Kids [3 0 R 5 0 R] /Count 2 >> endobj
3 0 obj << /Type /Page /Parent 2 0 R /Contents 4 0 R >> endobj
4 0 obj << /Length 24 >> stream
BT (First page text) Tj ET
endstream endobj
5 0 obj << /Type /Page /Parent 2 0 R /Contents 6 0 R >> endobj
6 0 obj << /Length 25 >> stream
BT (Second page text) Tj ET
endstream endobj
''';
    final PageExtractionResult result = extractor.extractPdf(
      Uint8List.fromList(utf8.encode(pdf)),
      sourceTitle: 'Lecture.pdf',
    );
    expect(result.pageCount, 2);
    expect(result.pages[0].pageNumber, 1);
    expect(result.pages[0].text, contains('First page text'));
    expect(result.pages[1].pageNumber, 2);
    expect(result.pages[1].text, contains('Second page text'));
    expect(result.pages[0].extractionError, isEmpty);
    expect(result.pages[1].extractionError, isEmpty);

    const String imageOnly = '''%PDF-1.4
1 0 obj << /Type /Page /Contents 2 0 R >> endobj
2 0 obj << /Length 4 >> stream
q Q
endstream endobj
''';
    final PageExtractionResult imageResult = extractor.extractPdf(
      Uint8List.fromList(utf8.encode(imageOnly)),
      sourceTitle: 'Scan.pdf',
    );
    expect(imageResult.pageCount, 1);
    expect(imageResult.pages.single.extractionError, contains('OCR required'));
  });

  test(
      'processor processes pages independently, skips blanks and records failures',
      () async {
    final PageExtractionResult extraction = extractor.extractText(
      'First page facts.\f\fThird page facts.',
      sourceTitle: 'Notes',
    );
    final List<int> calledPages = <int>[];
    final List<String> seenTexts = <String>[];
    final PageProcessingResult result = await processor.process(
      pages: extraction.pages,
      requestedCount: 5,
      existing: const <DedupeRecord>[],
      generatePage: (SourcePage page) async {
        calledPages.add(page.pageNumber);
        seenTexts.add(page.text);
        return <AiGeneratedQuestion>[pageQuestion(page)];
      },
    );
    expect(calledPages, <int>[1, 3]);
    expect(seenTexts, <String>['First page facts.', 'Third page facts.']);
    expect(result.totalPages, 3);
    expect(result.completedPages, 2);
    expect(result.skippedPages, 1);
    expect(result.failedPages, 0);
    expect(result.allPagesProcessed, isTrue);
    expect(result.accepted.length, 2);
    expect(result.accepted[0].sourcePage, 1);
    expect(result.accepted[1].sourcePage, 3);
    expect(result.pages[1].status, SourcePageStatus.skipped);
    expect(result.pages[1].skipReason, contains('Blank'));

    final List<SourcePage> withFailure = <SourcePage>[
      extraction.pages[0],
      const SourcePage(
        pageNumber: 2,
        text: '',
        sourceId: 'pdf:abc',
        extractionError: 'No extractable text on page 2 (OCR required).',
      ),
    ];
    final PageProcessingResult failedResult = await processor.process(
      pages: withFailure,
      requestedCount: 5,
      existing: const <DedupeRecord>[],
      generatePage: (SourcePage page) async => <AiGeneratedQuestion>[
        pageQuestion(page),
      ],
    );
    expect(failedResult.hasFailedPages, isTrue);
    expect(failedResult.allPagesProcessed, isFalse);
    expect(failedResult.pages[1].status, SourcePageStatus.failed);
    expect(failedResult.pages[1].error, contains('OCR required'));
  });

  test('cancellation leaves pending pages and resume skips completed pages',
      () async {
    final PageExtractionResult extraction = extractor.extractText(
      'Page one.\fPage two.\fPage three.',
    );
    bool cancelled = false;
    final List<int> firstRunPages = <int>[];
    final PageProcessingResult first = await processor.process(
      pages: extraction.pages,
      requestedCount: 10,
      existing: const <DedupeRecord>[],
      isCancelled: () => cancelled,
      generatePage: (SourcePage page) async {
        firstRunPages.add(page.pageNumber);
        if (page.pageNumber == 1) cancelled = true;
        return <AiGeneratedQuestion>[pageQuestion(page)];
      },
    );
    expect(first.cancelled, isTrue);
    expect(firstRunPages, <int>[1]);
    expect(first.pages[0].status, SourcePageStatus.pending);
    expect(first.pages[1].status, SourcePageStatus.pending);
    expect(first.pages[2].status, SourcePageStatus.pending);
    expect(first.accepted.length, 1);
    expect(first.allPagesProcessed, isFalse);

    cancelled = false;
    final List<int> resumePages = <int>[];
    final PageProcessingResult resumed = await processor.process(
      pages: extraction.pages,
      requestedCount: 10,
      existing: first.accepted
          .map(DedupeRecord.fromGenerated)
          .toList(growable: false),
      previousPages: first.pages,
      generatePage: (SourcePage page) async {
        resumePages.add(page.pageNumber);
        return <AiGeneratedQuestion>[pageQuestion(page)];
      },
    );
    expect(resumePages, <int>[1, 2, 3]);
    expect(resumed.allPagesProcessed, isTrue);
    expect(resumed.completedPages, 3);
    expect(resumed.accepted.map((AiGeneratedQuestion q) => q.sourcePage),
        <int>[2, 3]);
    expect(
      <String>{
        ...first.accepted.map((AiGeneratedQuestion q) => q.question),
        ...resumed.accepted.map((AiGeneratedQuestion q) => q.question),
      }.length,
      3,
    );
  });

  test('retryFailedOnly retries only failed pages and preserves completed ones',
      () async {
    final PageExtractionResult extraction = extractor.extractText(
      'Page one.\fPage two.',
    );
    int calls = 0;
    final PageProcessingResult initial = await processor.process(
      pages: extraction.pages,
      requestedCount: 10,
      existing: const <DedupeRecord>[],
      generatePage: (SourcePage page) async {
        calls++;
        if (page.pageNumber == 2) throw StateError('temporary OCR failure');
        return <AiGeneratedQuestion>[pageQuestion(page)];
      },
    );
    expect(calls, 2);
    expect(initial.pages[0].status, SourcePageStatus.completed);
    expect(initial.pages[1].status, SourcePageStatus.failed);
    expect(initial.allPagesProcessed, isFalse);

    final List<int> retriedPages = <int>[];
    final PageProcessingResult retried = await processor.process(
      pages: extraction.pages,
      requestedCount: 10,
      existing: <DedupeRecord>[
        DedupeRecord.fromGenerated(
          pageQuestion(
            const SourcePage(
              pageNumber: 1,
              text: 'Page one.',
              sourceId: 'text:test',
            ),
          ),
        ),
      ],
      previousPages: initial.pages,
      retryFailedOnly: true,
      generatePage: (SourcePage page) async {
        retriedPages.add(page.pageNumber);
        return <AiGeneratedQuestion>[pageQuestion(page)];
      },
    );
    expect(retriedPages, <int>[2]);
    expect(retried.allPagesProcessed, isTrue);
    expect(retried.pages[0].status, SourcePageStatus.completed);
    expect(retried.pages[1].status, SourcePageStatus.completed);
    expect(retried.accepted.single.sourcePage, 2);
  });

  test('cross-page duplicates are removed and page attribution is preserved',
      () async {
    final PageExtractionResult extraction = extractor.extractText(
      'Page one.\fPage two.',
    );
    final PageProcessingResult result = await processor.process(
      pages: extraction.pages,
      requestedCount: 10,
      existing: const <DedupeRecord>[],
      generatePage: (SourcePage page) async {
        if (page.pageNumber == 1) {
          return <AiGeneratedQuestion>[
            question('What is the basic unit of life?'),
          ];
        }
        return <AiGeneratedQuestion>[
          question('what is the basic unit of life?'),
          question('Which organelle produces ATP?', answer: 'Mitochondrion'),
        ];
      },
    );
    expect(result.accepted.length, 2);
    expect(result.rejectedDuplicates, 1);
    expect(result.accepted.map((AiGeneratedQuestion q) => q.sourcePage),
        <int>[1, 2]);
    expect(result.accepted.last.sourceReference, contains('#page:2'));
  });

  test('literal terminology validation uses the current page source only',
      () async {
    const AiGeneratedQuestionsParser parser = AiGeneratedQuestionsParser();
    const String pageOne = 'تستخدم الخلية Cell Membrane في تنظيم الدخول.';
    const String pageTwo = 'تحتوي الخلية النباتية على Cell Wall.';
    final PageExtractionResult extraction =
        extractor.extractText('$pageOne\f$pageTwo');
    final PageProcessingResult result = await processor.process(
      pages: extraction.pages,
      requestedCount: 5,
      existing: const <DedupeRecord>[],
      generatePage: (SourcePage page) async {
        final AiGenerationRequest request = AiGenerationRequest(
          materialId: 1,
          materialTitle: 'Biology',
          questionType: AiQuestionType.translationWriting,
          questionCount: 1,
          difficulty: QuestionDifficulty.medium,
          outputLanguage: 'ar',
          lectureTitle: 'Cells',
          sourceKind: 'text',
          sourceText: page.text,
          sourceLanguage: 'ar',
          targetLanguage: 'en',
        );
        final String answer =
            page.pageNumber == 1 ? 'Cell Membrane' : 'Cell Wall';
        final AiBatchParseResult parsed = parser.parse(
          raw: jsonEncode(<String, Object?>{
            'questions': <Map<String, Object?>>[
              <String, Object?>{
                'question': page.pageNumber == 1
                    ? 'ما المصطلح الإنجليزي الأول؟'
                    : 'أي مصطلح إنجليزي ظهر لاحقًا؟',
                'source_language': 'ar',
                'target_language': 'en',
                'correct_answer': answer,
                'accepted_answers': <String>[answer],
                'learning_objective': page.pageNumber == 1
                    ? 'First page terminology'
                    : 'Second page terminology',
              },
            ],
          }),
          request: request,
        );
        return parsed.questions;
      },
    );
    expect(result.allPagesProcessed, isTrue);
    expect(result.accepted.length, 2);
    expect(result.accepted[0].correctAnswer, 'Cell Membrane');
    expect(result.accepted[0].sourcePage, 1);
    expect(result.accepted[1].correctAnswer, 'Cell Wall');
    expect(result.accepted[1].sourcePage, 2);
  });

  test('configurable concurrency is bounded and preserves page order/quality',
      () async {
    final PageExtractionResult extraction = extractor.extractText(
      'One.\fTwo.\fThree.\fFour.',
    );
    int active = 0;
    int maxActive = 0;
    final Stopwatch watch = Stopwatch()..start();
    final PageProcessingResult result =
        await const PageByPageProcessor(maxConcurrency: 2).process(
      pages: extraction.pages,
      requestedCount: 10,
      existing: const <DedupeRecord>[],
      generatePage: (SourcePage page) async {
        active++;
        if (active > maxActive) maxActive = active;
        await Future<void>.delayed(const Duration(milliseconds: 25));
        active--;
        return <AiGeneratedQuestion>[pageQuestion(page)];
      },
    );
    watch.stop();
    expect(maxActive, 2);
    expect(result.allPagesProcessed, isTrue);
    expect(result.completedPages, 4);
    expect(
      result.accepted.map((AiGeneratedQuestion q) => q.sourcePage).toList(),
      <int>[1, 2, 3, 4],
    );
    expect(result.accepted.length, 4);
    expect(watch.elapsedMilliseconds, greaterThanOrEqualTo(0));
    expect(const PageByPageProcessor(maxConcurrency: 99).maxConcurrency, 3);
    expect(const PageByPageProcessor(maxConcurrency: 0).maxConcurrency, 1);
  });

  test('D4: stop during page generation leaves page pending and resume dedupes',
      () async {
    final PageExtractionResult extraction = extractor.extractText(
      'Page one.\fPage two.',
    );
    bool cancelled = false;
    final PageProcessingResult stopped = await processor.process(
      pages: extraction.pages,
      requestedCount: 2,
      existing: const <DedupeRecord>[],
      isCancelled: () => cancelled,
      generatePage: (SourcePage page) async {
        if (page.pageNumber == 1) {
          cancelled = true;
          return <AiGeneratedQuestion>[pageQuestion(page)];
        }
        return <AiGeneratedQuestion>[pageQuestion(page)];
      },
    );
    expect(stopped.cancelled, isTrue);
    expect(stopped.pages[0].status, SourcePageStatus.pending);
    expect(stopped.pages[1].status, SourcePageStatus.pending);
    expect(stopped.accepted.length, 1);

    cancelled = false;
    final List<int> resumedPages = <int>[];
    final PageProcessingResult resumed = await processor.process(
      pages: extraction.pages,
      requestedCount: 2,
      existing: stopped.accepted
          .map(DedupeRecord.fromGenerated)
          .toList(growable: false),
      previousPages: stopped.pages,
      isCancelled: () => cancelled,
      generatePage: (SourcePage page) async {
        resumedPages.add(page.pageNumber);
        return <AiGeneratedQuestion>[pageQuestion(page)];
      },
    );
    expect(resumedPages, <int>[1, 2]);
    expect(resumed.allPagesProcessed, isTrue);
    expect(
        resumed.pages
            .every((SourcePage p) => p.status == SourcePageStatus.completed),
        isTrue);
    final Set<String> combined = <String>{
      ...stopped.accepted.map((AiGeneratedQuestion q) => q.question),
      ...resumed.accepted.map((AiGeneratedQuestion q) => q.question),
    };
    expect(combined.length, stopped.accepted.length + resumed.accepted.length);
    expect(combined.length, 2);
  });

  test('persisted count controls accepted progress and later page top-up',
      () async {
    final PageExtractionResult extraction = extractor.extractText(
      'Page one.\fPage two.',
    );
    final List<int> persistedCounts = <int>[];
    final PageProcessingResult result = await processor.process(
      pages: extraction.pages,
      requestedCount: 2,
      existing: const <DedupeRecord>[],
      generatePage: (SourcePage page) async => <AiGeneratedQuestion>[
        pageQuestion(page),
      ],
      onPagePersisted:
          (SourcePage page, List<AiGeneratedQuestion> accepted) async {
        // Page one was ignored by a DB dedupe conflict; it must not count
        // toward the requested total or prevent page two from contributing.
        final int persisted = page.pageNumber == 1 ? 0 : accepted.length;
        persistedCounts.add(persisted);
        return persisted;
      },
    );
    expect(persistedCounts, <int>[0, 1]);
    expect(result.accepted, hasLength(1));
    expect(result.accepted.single.sourcePage, 2);
    expect(
        result.pages
            .every((SourcePage p) => p.status == SourcePageStatus.completed),
        isTrue);
  });

  test('async PDF extraction yields to event loop while fingerprinting',
      () async {
    final Uint8List bytes = Uint8List(256 * 1024);
    for (int i = 0; i < bytes.length; i++) {
      bytes[i] = i & 0xff;
    }
    bool timerRan = false;
    final Future<PageExtractionResult> future = extractor.extract(
      sourceKind: 'pdf',
      sourceText: '',
      pdfBytes: bytes,
      sourceTitle: 'large.pdf',
    );
    Timer.run(() => timerRan = true);
    final PageExtractionResult result = await future;
    expect(timerRan, isTrue);
    expect(
      result.sourceFingerprint,
      ContentFingerprint.forPdfBytes(bytes),
    );
    expect(result.pages, isNotEmpty);
  });
}
