import 'rider_order.dart';

/// The step a rider can take next on a bag, or null when there is none.
/// ready -> picked_up -> on_the_way -> delivered (the order flow, 0005).
String? nextRiderAction(String status) => switch (status) {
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
