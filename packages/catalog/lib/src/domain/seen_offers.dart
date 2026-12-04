/// Remembers which offers this device has already shown, so a closed offer
/// stays closed across launches.
abstract interface class SeenOffers {
  Future<bool> hasSeen(String offerId);
  Future<void> markSeen(String offerId);
}

/// Forgets on restart. The default, and what tests use.
class InMemorySeenOffers implements SeenOffers {
  final Set<String> _ids = {};

  @override
  Future<bool> hasSeen(String offerId) async => _ids.contains(offerId);

  @override
  Future<void> markSeen(String offerId) async => _ids.add(offerId);
}
