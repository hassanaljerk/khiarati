import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/domain/services/source_text_document.dart';
import 'package:khiarati/domain/services/source_text_prompt.dart';

void main() {
  test('encodes pages in order with markers and no form-feed', () {
    final String encoded = SourceTextDocument.encode(
      fingerprint: 'pdf:3:abcd',
      pages: const <String>['First page\u000ccontinued', 'Second page'],
    );
    expect(encoded, contains('fingerprint="pdf:3:abcd"'));
    expect(encoded, contains('[Page 1]'));
    expect(encoded, contains('[Page 2]'));
    expect(encoded.contains('\u000c'), isFalse);
    final SourceTextDocument? decoded = SourceTextDocument.decodeReady(
      encoded,
      fingerprint: 'pdf:3:abcd',
    );
    expect(decoded, isNotNull);
    expect(decoded!.isReady, isTrue);
    expect(decoded.totalPages, 2);
    expect(decoded.pages[0], contains('First page'));
    expect(decoded.renderedText, contains('[Page 1]'));
    expect(decoded.renderedText, isNot(contains('khiarati-source-text')));
  });

  test('rejects stale fingerprint, missing page, duplicate page and ordering',
      () {
    final String encoded = SourceTextDocument.encode(
      fingerprint: 'pdf:3:aaaa',
      pages: const <String>['One', 'Two'],
    );
    expect(
      SourceTextDocument.decodeReady(encoded, fingerprint: 'pdf:3:bbbb'),
      isNull,
    );
    final String missing = encoded.replaceFirst('[Page 2]', '[Page 3]');
    expect(
      SourceTextDocument.decodeReady(missing, fingerprint: 'pdf:3:aaaa'),
      isNull,
    );
    final String duplicate = encoded.replaceFirst('[Page 2]', '[Page 1]');
    expect(
      SourceTextDocument.decodeReady(duplicate, fingerprint: 'pdf:3:aaaa'),
      isNull,
    );
    final String swapped = encoded
        .replaceFirst('[Page 1]', '[Page X]')
        .replaceFirst('[Page 2]', '[Page 1]')
        .replaceFirst('[Page X]', '[Page 2]');
    expect(
      SourceTextDocument.decodeReady(swapped, fingerprint: 'pdf:3:aaaa'),
      isNull,
    );
    final String withFormFeed = '$encoded\n\u000c';
    expect(
      SourceTextDocument.decodeReady(withFormFeed, fingerprint: 'pdf:3:aaaa'),
      isNull,
    );
  });

  test('blank page becomes explicit unreadable marker', () {
    final String encoded = SourceTextDocument.encode(
      fingerprint: 'pdf:1:00000001',
      pages: const <String>['   '],
    );
    final SourceTextDocument? decoded = SourceTextDocument.decodeReady(
      encoded,
      fingerprint: 'pdf:1:00000001',
    );
    expect(decoded, isNotNull);
    expect(decoded!.pages.single, SourceTextDocument.unreadable);
  });

  test('prompt requires range, total pages and unreadable markers', () {
    final String prompt = SourceTextPrompt.build(
      startPage: 11,
      endPage: 20,
      sourceTitle: 'biology.pdf',
      totalPagesHint: 35,
    );
    expect(prompt, contains('11 through 20'));
    expect(prompt, contains('totalPages'));
    expect(prompt, contains('[unreadable]'));
    expect(prompt, contains('form-feed'));
    expect(SourceTextPrompt.responseSchema['required'], contains('pages'));
  });

  test('range parser rejects duplicates, missing pages and changed total', () {
    const SourceTextParser parser = SourceTextParser();
    final SourceTextRangeResult ok = parser.parse(
      raw: jsonEncode(<String, Object?>{
        'totalPages': 3,
        'pages': <Object?>[
          <String, Object?>{'page': 1, 'text': 'one'},
          <String, Object?>{'page': 2, 'text': 'two'},
        ],
      }),
      startPage: 1,
      endPage: 2,
    );
    expect(ok.isValid, isTrue);
    expect(ok.pages[2], 'two');

    final SourceTextRangeResult duplicate = parser.parse(
      raw: jsonEncode(<String, Object?>{
        'totalPages': 3,
        'pages': <Object?>[
          <String, Object?>{'page': 1, 'text': 'one'},
          <String, Object?>{'page': 1, 'text': 'again'},
          <String, Object?>{'page': 2, 'text': 'two'},
        ],
      }),
      startPage: 1,
      endPage: 2,
    );
    expect(duplicate.isValid, isFalse);
    expect(duplicate.retryableCoverage, isTrue);

    final SourceTextRangeResult missing = parser.parse(
      raw: jsonEncode(<String, Object?>{
        'totalPages': 3,
        'pages': <Object?>[
          <String, Object?>{'page': 1, 'text': 'one'},
        ],
      }),
      startPage: 1,
      endPage: 2,
    );
    expect(missing.isValid, isFalse);
    expect(missing.retryableCoverage, isTrue);

    final SourceTextRangeResult changed = parser.parse(
      raw: jsonEncode(<String, Object?>{
        'totalPages': 4,
        'pages': <Object?>[
          <String, Object?>{'page': 1, 'text': 'one'},
        ],
      }),
      startPage: 1,
      endPage: 1,
      expectedTotalPages: 3,
    );
    expect(changed.isValid, isFalse);
    expect(changed.retryableCoverage, isFalse);
  });

  test('range parser flags malformed, out-of-range and empty page entries', () {
    const SourceTextParser parser = SourceTextParser();
    final SourceTextRangeResult malformed = parser.parse(
      raw: jsonEncode(<String, Object?>{
        'totalPages': 3,
        'pages': <Object?>[
          'not-an-object',
          <String, Object?>{'page': 'one', 'text': 'bad page id'},
          <String, Object?>{'page': 9, 'text': 'outside'},
          <String, Object?>{'page': 2, 'text': 123},
          <String, Object?>{'page': 1, 'text': '   '},
          <String, Object?>{'page': 3, 'text': 'valid third page'},
        ],
      }),
      startPage: 1,
      endPage: 3,
    );
    expect(malformed.isValid, isFalse);
    expect(malformed.retryableCoverage, isTrue);
    expect(malformed.issues.join(' '), contains('was not an object'));
    expect(malformed.issues.join(' '), contains('page must be an integer'));
    expect(malformed.issues.join(' '), contains('outside the requested range'));
    expect(malformed.issues.join(' '), contains('no text string'));
    expect(malformed.issues.join(' '), contains('was empty'));
    expect(malformed.issues.join(' '), contains('missing from the range'));
    expect(malformed.pages.keys, <int>[3]);

    // Isolate the non-object page branch: all expected pages are present, so
    // missing-page detection cannot be what marks this response retryable.
    final SourceTextRangeResult malformedEntryOnly = parser.parse(
      raw: jsonEncode(<String, Object?>{
        'totalPages': 2,
        'pages': <Object?>[
          <String, Object?>{'page': 1, 'text': 'one'},
          <String, Object?>{'page': 2, 'text': 'two'},
          'malformed-extra-entry',
        ],
      }),
      startPage: 1,
      endPage: 2,
    );
    expect(malformedEntryOnly.isValid, isFalse);
    expect(malformedEntryOnly.retryableCoverage, isTrue);
    expect(
      malformedEntryOnly.issues.join(' '),
      contains('was not an object'),
    );
    expect(malformedEntryOnly.pages.keys, <int>[1, 2]);

    final SourceTextRangeResult invalidTotals = parser.parse(
      raw: jsonEncode(<String, Object?>{
        'totalPages': 0,
        'pages': <Object?>[],
      }),
      startPage: 1,
      endPage: 1,
    );
    expect(invalidTotals.isValid, isFalse);
    expect(invalidTotals.retryableCoverage, isFalse);
    expect(
      invalidTotals.issues.join(' '),
      contains('totalPages must be a positive integer'),
    );
  });
}
