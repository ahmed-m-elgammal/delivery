import '../domain/offer.dart';
import '../domain/offer_repository.dart';
import '../domain/seen_offers.dart';

/// Decides what the home popup shows. Create one at app start and share it:
/// an offer shows once per device. Closing it keeps it closed for good, and a
/// newer offer still shows.
class OfferPopupViewModel {
  OfferPopupViewModel(this._repository, {SeenOffers? seen})
    : _seen = seen ?? InMemorySeenOffers();

  final OfferRepository _repository;
  final SeenOffers _seen;

  /// The newest live offer if this device has not shown it yet, else null.
  /// A failed read is a missing popup, never an error on the home screen.
  Future<Offer?> takeNext() async {
    try {
      final offer = await _repository.newestLive();
      if (offer == null || await _seen.hasSeen(offer.id)) return null;
      await _seen.markSeen(offer.id);
      return offer;
    } on Object {
      return null;
    }
  }
}
