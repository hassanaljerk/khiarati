import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/domain/entities/knowledge_map.dart';
import 'package:khiarati/domain/services/knowledge_map_parser.dart';
import 'package:khiarati/domain/services/knowledge_map_prompt.dart';

String _mapJson({
  int totalPages = 2,
  List<Object?>? pages,
}) =>
    jsonEncode(<String, Object?>{
      'totalPages': totalPages,
      'pages': pages ??
          <Object?>[
            <String, Object?>{
              'page': 1,
              'status': 'ok',
              'reason': '',
              'items': <Object?>[
                <String, Object?>{
                  'id': 'p1-i1',
                  'kind': 'definition',
                  'statement': 'A cell is the basic unit of life.',
                  'quote': 'الخلية وحدة بناء الكائن الحي.',
                  'importance': 5,
                },
              ],
            },
            <String, Object?>{
              'page': 2,
              'status': 'blank',
              'reason': 'Page is blank.',
              'items': <Object?>[],
            },
          ],
    });

void main() {
  const KnowledgeMapParser parser = KnowledgeMapParser();

  test('parses a complete map and keeps blank pages with reasons', () {
    final KnowledgeMapParseResult result = parser.parse(
      raw: _mapJson(),
      expectedStartPage: 1,
      expectedEndPage: 2,
    );
    expect(result.isValid, isTrue);
    final KnowledgeMap map = result.map!;
    expect(map.totalPages, 2);
    expect(map.pages, hasLength(2));
    expect(map.pages.first.status, KnowledgePageStatus.ok);
    expect(map.pages.first.items.single.kind, 'definition');
    expect(map.pages.last.status, KnowledgePageStatus.blank);
    expect(map.pages.last.reason, 'Page is blank.');
    expect(map.pagesRead, 2);
    expect(map.failedPages, 0);
    expect(map.quotes, <String>['الخلية وحدة بناء الكائن الحي.']);
  });

  test('rejects missing and duplicated pages instead of inventing them', () {
    final KnowledgeMapParseResult missing = parser.parse(
      raw: _mapJson(totalPages: 2, pages: <Object?>[
        <String, Object?>{
          'page': 1,
          'status': 'ok',
          'reason': '',
          'items': <Object?>[
            <String, Object?>{
              'id': 'p1-i1',
              'kind': 'concept',
              'statement': 'Statement',
              'quote': 'Quote',
              'importance': 3,
            },
          ],
        },
      ]),
      expectedStartPage: 1,
      expectedEndPage: 2,
    );
    expect(missing.isValid, isFalse);
    expect(missing.issues.join(' '), contains('missing page 2'));

    final KnowledgeMapParseResult duplicate = parser.parse(
      raw: _mapJson(totalPages: 2, pages: <Object?>[
        <String, Object?>{
          'page': 1,
          'status': 'ok',
          'reason': '',
          'items': <Object?>[
            <String, Object?>{
              'id': 'p1-i1',
              'kind': 'concept',
              'statement': 'Statement',
              'quote': 'Quote',
              'importance': 3,
            },
          ],
        },
        <String, Object?>{
          'page': 1,
          'status': 'blank',
          'reason': 'Duplicate.',
          'items': <Object?>[],
        },
      ]),
      expectedStartPage: 1,
      expectedEndPage: 2,
    );
    expect(duplicate.isValid, isFalse);
    expect(duplicate.issues.join(' '), contains('duplicated'));
  });

  test('rejects unreadable pages with items or without a reason', () {
    final KnowledgeMapParseResult noReason = parser.parse(
      raw: _mapJson(totalPages: 1, pages: <Object?>[
        <String, Object?>{
          'page': 1,
          'status': 'unreadable',
          'reason': '',
          'items': <Object?>[],
        },
      ]),
      expectedStartPage: 1,
      expectedEndPage: 1,
    );
    expect(noReason.isValid, isFalse);
    expect(noReason.issues.join(' '), contains('reason'));

    final KnowledgeMapParseResult invented = parser.parse(
      raw: _mapJson(totalPages: 1, pages: <Object?>[
        <String, Object?>{
          'page': 1,
          'status': 'unreadable',
          'reason': 'OCR required.',
          'items': <Object?>[
            <String, Object?>{
              'id': 'p1-i1',
              'kind': 'concept',
              'statement': 'Invented',
              'quote': 'Invented',
              'importance': 2,
            },
          ],
        },
      ]),
      expectedStartPage: 1,
      expectedEndPage: 1,
    );
    expect(invented.isValid, isFalse);
    expect(invented.issues.join(' '), contains('invented'));
  });

  test('prompt requests page range and PDF file without extracted text', () {
    final String pdfPrompt = KnowledgeMapPrompt.build(
      sourceKind: 'pdf',
      startPage: 3,
      endPage: 5,
      sourceTitle: 'book.pdf',
    );
    expect(pdfPrompt, contains('KNOWLEDGE MAP EXTRACTION'));
    expect(pdfPrompt, contains('Start page: 3'));
    expect(pdfPrompt, contains('End page: 5'));
    expect(pdfPrompt, contains('attached PDF'));
    expect(pdfPrompt, contains('Never invent content'));

    final String textPrompt = KnowledgeMapPrompt.build(
      sourceKind: 'text',
      startPage: 1,
      endPage: 2,
      sourceText: 'Page one text.\fPage two text.',
      sourceTitle: 'notes',
    );
    expect(textPrompt, contains('Page one text.'));
    expect(textPrompt, contains('Page two text.'));
    expect(textPrompt, contains('form-feed'));
  });
}
