import 'vendor.dart';

/// The kitchen's own two numbers, compared: how long it needs to cook this
/// order, and how long it has before the shutters come down.
///
/// Both are the card read's (`prep_time_min` and `closes_local`, 0365), so the
/// comparison costs no extra read. Nothing here refuses an order: Ali's rule
/// (29 Dec 2026) is to say it plainly and let the customer order - the shop is
/// the one that decides whether it can cook it - so this decides only whether
/// the line is drawn.
class PrepPastClose {
  const PrepPastClose({required this.prepMinutes, required this.minutesLeft});

  /// What the kitchen needs, from the card read.
  final int prepMinutes;

  /// How long the shop has before it shuts, in whole minutes.
  final int minutesLeft;

  /// The comparison for [vendor] at [now], or null when there is nothing to
  /// say. Null covers every case the line must stay away from: a shop that is
  /// already closed (its own refusal is the answer), a read with no closing
  /// time or no prep time (a line with a blank in it is worse than no line),
  /// a kitchen that finishes in time, and a clock already past the closing
  /// time, where "closes in 0" would be a number that reads as broken.
  static PrepPastClose? of(Vendor vendor, DateTime now) {
    if (vendor.isClosed) return null;
    final left = vendor.minutesUntilClose(now);
    if (left == null || left <= 0) return null;
    final prep = vendor.prepMinutes;
    if (prep <= 0 || prep <= left) return null;
    return PrepPastClose(prepMinutes: prep, minutesLeft: left);
  }
}
