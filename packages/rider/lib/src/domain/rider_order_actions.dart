import 'rider_order.dart';
import 'rider_refusal.dart';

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

/// The statuses a rider may hand an order back from (0155). Before pickup the
/// bag is still on the counter and nobody has paid for a trip: placed, accepted
/// and preparing are here because an admin can put a rider on an order before
/// the kitchen has finished it (0053), and ready is the ordinary case.
const dropAllowedStatuses = {'placed', 'accepted', 'preparing', 'ready'};

/// The bag was not at the step the rider's screen showed: someone moved it.
class WrongStepException implements Exception {
  const WrongStepException();
}

/// The bag is not assigned to this rider (or no longer is).
class NotYourOrderException implements Exception {
  const NotYourOrderException();
}

/// The order is past pickup: the cash is in his hands and the ledger is about
/// to be written, so handing it back is a support call and the server refuses
/// (0155). A bag still at ready is refused here too when another bag of the
/// same order has already been picked up.
class AfterPickupException implements Exception {
  const AfterPickupException();
}

/// Moves a bag to its next step, or hands the order back.
abstract interface class RiderOrderActions {
  /// Returns the card as it is after the step. Throws [WrongStepException],
  /// [NotYourOrderException] or [NotARiderException] when the backend refuses.
  Future<RiderOrder> advance(String partId, String action);

  /// Hands the whole order back to the pool before pickup (0155). The server
  /// releases every open bag this rider holds on the order in one transaction,
  /// so one call from one bag's screen returns all of them. Throws
  /// [AfterPickupException], [NotYourOrderException] or [NotARiderException]
  /// when the backend refuses.
  Future<void> drop(String partId);

  /// Records that the customer refused the food at the door (0214), with the
  /// reason the rider picked. The part ends as refused, which is what lets him
  /// end his shift (0188) and take the next order, and the money follows the
  /// reason map rather than landing on him.
  ///
  /// Throws [WrongStepException], [NotYourOrderException],
  /// [RefusalAlreadyRecordedException] or [RefusalReasonNotAllowedException]
  /// when the backend refuses.
  Future<void> refuse(String partId, String reasonCode);
}
