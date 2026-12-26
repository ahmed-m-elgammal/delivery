import 'home_data.dart';

/// The home read as it last arrived, with the moment it arrived, kept on the
/// phone so a customer with no signal still sees the shops they saw an hour ago
/// (idea 11, 26 Dec 2026).
///
/// Only the shops and the address line are kept. Promos and the order cards are
/// left out on purpose: an offer that has expired and a live order that has
/// moved on are worse than a blank space, and the screen that draws this says
/// how old it is rather than pretending to be fresh.
class CachedHome {
  const CachedHome({required this.data, required this.at, this.addressLine});

  final HomeData data;

  /// The separately loaded delivery address line, when the composition root
  /// has one. The live catalog read does not own this field.
  final String? addressLine;

  /// When the read that produced [data] landed.
  final DateTime at;

  /// How old the cache is at [now]; never negative, because a phone whose clock
  /// went backwards has not seen the future.
  Duration ageAt(DateTime now) {
    final age = now.difference(at);
    return age.isNegative ? Duration.zero : age;
  }
}

/// Where the last home read is kept. Device only: it holds the shops the
/// customer could already see, and nothing about them leaves the phone.
abstract interface class HomeCache {
  /// The last read, or null when nothing has been kept yet.
  Future<CachedHome?> read();

  /// Keeps this read as the newest one.
  Future<void> write(HomeData data, DateTime at, {String? addressLine});

  /// Forgets it, for a sign-out that must not leave the last customer's town on
  /// the phone.
  Future<void> clear();
}
