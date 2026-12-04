import '../domain/offer.dart';
import '../domain/offer_repository.dart';

/// Decides what the home popup shows. Create one at app start and share it:
/// an offer is shown once per app open, so closing it keeps it closed until
/// the next launch (and a newer offer still shows).
class OfferPopupViewModel {
  OfferPopupViewModel(this._repository);

  final OfferRepository _repository;
  final Set<String> _shown = {};

  /// The newest live offer if it has not been shown since launch, else null.
  /// A failed read is a missing popup, never an error on the home screen.
  Future<Offer?> takeNext() async {
    try {
      final offer = await _repository.newestLive();
      if (offer == null || !_shown.add(offer.id)) return null;
      return offer;
    } on Object {
      return null;
    }
  }
}
