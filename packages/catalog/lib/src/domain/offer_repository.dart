import 'offer.dart';

/// Where the home popup reads the newest live offer from.
abstract interface class OfferRepository {
  /// The newest offer that is switched on and inside its dates, or null.
  Future<Offer?> newestLive();
}
