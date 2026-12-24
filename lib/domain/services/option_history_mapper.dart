/// A mapping from a question's previous option indexes to its new option
/// indexes after a re-import.
///
/// Options are matched by their text content, never by index alone, so
/// reordering options preserves the meaning of historical selected answers.
class OptionHistoryMapping {
  const OptionHistoryMapping({
    required this.oldToNew,
    required this.optionsChanged,
  });

  /// `oldToNew[oldIndex]` is the matching new index, or null when the old
  /// option text no longer exists in the new option list.
  final List<int?> oldToNew;

  /// True when option texts were added, removed, or modified (as a multiset);
  /// pure reordering keeps this false.
  final bool optionsChanged;

  /// Maps a stored option index, returning null when it cannot be mapped
  /// reliably (out of range, negative, or the old option text is gone).
  int? mapIndex(int? oldIndex) {
    if (oldIndex == null) return null;
    if (oldIndex < 0 || oldIndex >= oldToNew.length) return null;
    return oldToNew[oldIndex];
  }
}

/// Builds an [OptionHistoryMapping] between the previous and next option lists
/// of a question.
class OptionHistoryMapper {
  const OptionHistoryMapper();

  OptionHistoryMapping map({
    required List<String> previousOptions,
    required List<String> nextOptions,
  }) {
    final Map<String, List<int>> nextIndexesByText = <String, List<int>>{};
    for (int i = 0; i < nextOptions.length; i++) {
      nextIndexesByText.putIfAbsent(nextOptions[i], () => <int>[]).add(i);
    }

    final Map<String, int> consumedByText = <String, int>{};
    final List<int?> oldToNew = <int?>[];
    for (final String oldText in previousOptions) {
      final List<int>? candidates = nextIndexesByText[oldText];
      final int consumed = consumedByText[oldText] ?? 0;
      if (candidates != null && consumed < candidates.length) {
        oldToNew.add(candidates[consumed]);
        consumedByText[oldText] = consumed + 1;
      } else {
        oldToNew.add(null);
      }
    }

    return OptionHistoryMapping(
      oldToNew: oldToNew,
      optionsChanged: !_sameOptionMultiset(previousOptions, nextOptions),
    );
  }

  bool _sameOptionMultiset(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    final Map<String, int> counts = <String, int>{};
    for (final String text in a) {
      counts[text] = (counts[text] ?? 0) + 1;
    }
    for (final String text in b) {
      final int? remaining = counts[text];
      if (remaining == null || remaining <= 0) return false;
      counts[text] = remaining - 1;
    }
    return true;
  }
}
