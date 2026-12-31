import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/domain/services/incremental_json_parser.dart';

void main() {
  test('emits each complete object as soon as its closing brace arrives', () {
    final IncrementalJsonArrayParser parser = IncrementalJsonArrayParser();
    expect(parser.feed('{"questions":['), isEmpty);
    expect(
      parser.feed('{"itemId":"p1-i1","page":1,"question":"A {brace}?"'),
      isEmpty,
    );
    final List<Map<String, Object?>> first =
        parser.feed(',"options":["A","B"]},');
    expect(first, hasLength(1));
    expect(first.single['itemId'], 'p1-i1');
    expect(first.single['question'], 'A {brace}?');

    final List<Map<String, Object?>> second = parser.feed(
      '{"itemId":"p1-i2","page":1,"question":"Second?"}]}',
    );
    expect(second, hasLength(1));
    expect(second.single['itemId'], 'p1-i2');
    expect(parser.arrayClosed, isTrue);
    expect(parser.error, isNull);
  });

  test('handles escaped quotes and nested values safely', () {
    final IncrementalJsonArrayParser parser = IncrementalJsonArrayParser();
    final String raw = jsonEncode(<String, Object?>{
      'questions': <Object?>[
        <String, Object?>{
          'itemId': 'p1-i1',
          'page': 1,
          'question': 'He said "hello \\ world"',
          'nested': <String, Object?>{
            'a': <int>[1, 2]
          },
        },
      ],
    });
    final List<Map<String, Object?>> rows = parser.feed(raw.substring(0, 20));
    expect(rows, isEmpty);
    final List<Map<String, Object?>> rest = parser.feed(raw.substring(20));
    expect(rest, hasLength(1));
    expect(rest.single['question'], 'He said "hello \\ world"');
  });

  test('broken or truncated stream keeps only complete objects', () {
    final IncrementalJsonArrayParser parser = IncrementalJsonArrayParser();
    final List<Map<String, Object?>> rows = parser.feed(
      '{"questions":[{"itemId":"p1-i1","page":1,"question":"Complete?"},'
      '{"itemId":"p2-i1","page":2,"question":"Trunc',
    );
    expect(rows, hasLength(1));
    expect(rows.single['itemId'], 'p1-i1');
    expect(parser.arrayClosed, isFalse);
    expect(parser.error, isNull);
  });

  test('supports cards array for flashcards', () {
    final IncrementalJsonArrayParser parser =
        IncrementalJsonArrayParser(arrayKey: 'cards');
    final List<Map<String, Object?>> rows = parser.feed(
      '{"cards":[{"itemId":"p1-i1","page":1,"front":"F","back":"B"}]}',
    );
    expect(rows, hasLength(1));
    expect(rows.single['front'], 'F');
  });
}
