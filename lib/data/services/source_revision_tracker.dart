/// Process-local revision counter for PDF source rows. Any source replacement,
/// deletion or creation through [BankRepository] bumps the per-source revision
/// so in-flight extraction finalization can detect a replacement
/// synchronously right before saving cache/emitting Ready.
class SourceRevisionTracker {
  const SourceRevisionTracker._();

  static final Map<int, int> _revisions = <int, int>{};

  static int revisionOf(int sourceId) => _revisions[sourceId] ?? 0;

  static int markChanged(int sourceId) {
    final int next = (_revisions[sourceId] ?? 0) + 1;
    _revisions[sourceId] = next;
    return next;
  }
}
