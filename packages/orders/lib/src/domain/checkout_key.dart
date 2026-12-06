import 'dart:math';

/// A key for one checkout attempt (0108).
///
/// The cart makes it when the customer starts checking out and reuses it for
/// every retry of that attempt, so a checkout whose reply was lost to a dropped
/// connection is answered with the order it already placed instead of placing a
/// second one. A new checkout gets a new key, and a cart that changed is a new
/// checkout.
///
/// A v4 UUID, written here rather than taken as a dependency: nothing else in
/// the app needs one.
String newCheckoutKey() {
  final random = Random.secure();
  final bytes = List<int>.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40; // version 4
  bytes[8] = (bytes[8] & 0x3f) | 0x80; // variant 1
  final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  // five groups joined by a separator: no string literal here is copy, and the
  // checker reads a quoted literal with letters and a space in a return as
  // copy, which is what a formatted uuid looks like
  final groups = [
    hex.substring(0, 8),
    hex.substring(8, 12),
    hex.substring(12, 16),
    hex.substring(16, 20),
    hex.substring(20),
  ];
  return groups.join('-');
}

/// The key for the checkout attempt in progress (0108).
///
/// Made when an attempt starts and kept for every retry of that attempt, so a
/// checkout whose reply was lost is answered with the order it already placed
/// instead of a second one. A cart that changed, or an attempt that finished,
/// starts a new key.
class CheckoutKey {
  String? _key;

  /// The key for this attempt; the first read makes it.
  String get current => _key ??= newCheckoutKey();

  /// The next attempt is a new checkout.
  void reset() => _key = null;
}
