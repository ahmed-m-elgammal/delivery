import 'rider_order.dart';

/// The step a rider can take next on a bag, or null when there is none.
/// ready -> picked_up -> on_the_way -> delivered (the order flow, 0005).
/// A part with nothing to prepare is accepted at placement (0123), so it can be
/// collected from 'accepted' without the vendor tapping ready. The mapping is by
/// status alone and that is safe here: a vendor accept writes accepted and
/// preparing in one statement (0106), so a part the vendor accepted is never
/// seen at 'accepted', and 'accepted' on a rider's screen only ever means the
/// system accepted it at placement.
String? nextRiderAction(String status) => switch (status) {
  'accepted' => 'picked_up',
  'ready' => 'picked_up',
  'picked_up' => 'on_the_way',
  'on_the_way' => 'delivered',
  _ => null,
};

/// The bag was not at the step the rider's screen showed: someone moved it.
class WrongStepException implements Exception {
  const WrongStepException();
}

/// The bag is not assigned to this rider (or no longer is).
class NotYourOrderException implements Exception {
  const NotYourOrderException();
}

/// Moves a bag to its next step.
abstract interface class RiderOrderActions {
  /// Returns the card as it is after the step. Throws [WrongStepException],
  /// [NotYourOrderException] or [NotARiderException] when the backend refuses.
  Future<RiderOrder> advance(String partId, String action);
}
