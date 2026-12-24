import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/domain/services/option_history_mapper.dart';

void main() {
  const OptionHistoryMapper mapper = OptionHistoryMapper();

  test('identical options map each index to itself', () {
    final OptionHistoryMapping mapping = mapper.map(
      previousOptions: <String>['A', 'B', 'C'],
      nextOptions: <String>['A', 'B', 'C'],
    );
    expect(mapping.oldToNew, <int?>[0, 1, 2]);
    expect(mapping.optionsChanged, isFalse);
  });

  test('reordered options map by text content', () {
    final OptionHistoryMapping mapping = mapper.map(
      previousOptions: <String>['A', 'B', 'C'],
      nextOptions: <String>['C', 'A', 'B'],
    );
    expect(mapping.oldToNew, <int?>[1, 2, 0]);
    expect(mapping.optionsChanged, isFalse);
  });

  test('modified, removed and added options are detected safely', () {
    final OptionHistoryMapping mapping = mapper.map(
      previousOptions: <String>['A', 'B', 'C'],
      nextOptions: <String>['A', 'C', 'D'],
    );
    expect(mapping.mapIndex(0), 0);
    expect(mapping.mapIndex(1), isNull);
    expect(mapping.mapIndex(2), 1);
    expect(mapping.optionsChanged, isTrue);
  });

  test('out-of-range and negative indexes cannot be mapped', () {
    final OptionHistoryMapping mapping = mapper.map(
      previousOptions: <String>['A', 'B'],
      nextOptions: <String>['B', 'A'],
    );
    expect(mapping.mapIndex(null), isNull);
    expect(mapping.mapIndex(-1), isNull);
    expect(mapping.mapIndex(2), isNull);
  });

  test('duplicate option texts map by occurrence and count changes', () {
    final OptionHistoryMapping same = mapper.map(
      previousOptions: <String>['A', 'A', 'B'],
      nextOptions: <String>['B', 'A', 'A'],
    );
    expect(same.oldToNew, <int?>[1, 2, 0]);
    expect(same.optionsChanged, isFalse);

    final OptionHistoryMapping removed = mapper.map(
      previousOptions: <String>['A', 'A'],
      nextOptions: <String>['A'],
    );
    expect(removed.oldToNew, <int?>[0, null]);
    expect(removed.optionsChanged, isTrue);
  });
}
