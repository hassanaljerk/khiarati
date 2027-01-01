/// Atomic question-slot accounting for parallel Fast-mode streams.
///
/// A slot is either reserved by one in-flight request, consumed by a question
/// that was actually saved, or still available. `saved + reserved` never
/// exceeds [requested], so parallel streams can never save more questions than
/// the student asked for even when several streams finish out of order.
class GenerationSlotLedger {
  GenerationSlotLedger({required this.requested, int initialSaved = 0})
      : assert(requested >= 0),
        saved = initialSaved < 0
            ? 0
            : (initialSaved > requested ? requested : initialSaved);

  final int requested;
  int saved;
  int reserved = 0;

  int get available {
    final int value = requested - saved - reserved;
    return value < 0 ? 0 : value;
  }

  int get outstandingReserved => reserved;

  /// Reserves up to [wanted] still-available slots and returns how many were
  /// granted. The caller must eventually consume or release exactly that many.
  int reserve(int wanted) {
    if (wanted <= 0) return 0;
    final int granted = wanted < available ? wanted : available;
    reserved += granted;
    return granted;
  }

  /// Releases unused reservations after a shortfall, rejection, cancellation or
  /// failure so another top-up request can use those slots.
  void release(int count) {
    if (count <= 0) return;
    reserved = count >= reserved ? 0 : reserved - count;
  }

  /// Converts one reservation into one saved question.
  bool consumeReserved() {
    if (reserved <= 0 || saved >= requested) return false;
    reserved--;
    saved++;
    return true;
  }
}
