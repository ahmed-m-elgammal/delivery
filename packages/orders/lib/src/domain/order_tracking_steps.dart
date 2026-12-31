/// The vocabulary a tracking screen is built from: who wrote an order event,
/// the step codes the app must recognize in every flow, the flows the config
/// names, and one row of `status_steps`, one event, one refusal decision.
///
/// Split out of order_tracking.dart (tasks.md 0.34). order_tracking.dart
/// re-exports this file, so every name here is still reachable from
/// `package:orders/orders.dart` and from the imports that already existed.
library;

/// Who wrote an order event (`order_events.actor_role`). The app only needs to
/// tell a decision the vendor made from one the server made for it.
abstract final class OrderActorRoles {
  /// The server itself: `place_order` accepts a part whose items need no
  /// preparation at placement (0119, 0166), and the customer's cancel window
  /// survives that (0120). An `accepted` event with this role is not the vendor
  /// taking the order.
  static const system = 'system';
}

/// Codes the app itself must recognize in every flow (schema-v1
/// default steps). Everything else is rendered from the config.
abstract final class OrderStepCodes {
  /// First step of every flow.
  static const placed = 'placed';

  /// The vendor accepted: customer cancel closes (rules-v1 6.1).
  static const accepted = 'accepted';

  /// The rider has the food in his bag (0242). From here a cancel writes no
  /// money at all, so the server refuses a whole-order cancel.
  static const pickedUp = 'picked_up';

  /// The rider is on his way to the door (0242), the other half of the same
  /// line: the bag and the cash are his from pickup on.
  static const onTheWay = 'on_the_way';

  /// The customer refused the food at the door (0212). Terminal, like the
  /// vendor's reject: nothing advances a refused part (0379).
  static const refused = 'refused';
}

/// The flows the config names (`flows.code`, 0005).
abstract final class OrderFlows {
  /// The customer collects from the branch instead of a rider coming.
  static const pickup = 'pickup';
}

/// A step's kind (`status_steps.kind`).
enum OrderStepKind { normal, cancel, reject }

/// One row of `status_steps` for the part's flow.
class OrderStatusStep {
  const OrderStatusStep({
    required this.code,
    required this.position,
    required this.textKey,
    this.kind = OrderStepKind.normal,
    this.isTerminal = false,
  });

  final String code;

  /// Order within the flow (`position`).
  final int position;

  /// Customer text key, localized in the app (`text_key`).
  final String textKey;

  final OrderStepKind kind;

  /// Final step of the flow (`is_terminal`).
  final bool isTerminal;
}

/// A step a vendor part has reached (`order_events`).
class OrderStepEvent {
  const OrderStepEvent({
    required this.code,
    required this.at,
    this.actorRole = '',
  });

  final String code;

  /// When it happened; the view formats it via AppDateFormat.
  final DateTime at;

  /// Who wrote the event (`order_events.actor_role`), empty when the read did
  /// not carry one. Only [OrderActorRoles.system] changes a rule here.
  final String actorRole;
}

/// What a refused part's decision says to the customer (0212, 0217): the reason
/// code in their own words, and what it cost them. The amounts and the payers
/// are the ones stamped on the decision when it was made, so a policy change
/// tomorrow does not rewrite what today cost.
class OrderPartRefusal {
  const OrderPartRefusal({
    required this.reasonCode,
    this.feePiasters = 0,
    this.foodPiasters = 0,
    this.returnablePiasters = 0,
    this.payerFee,
    this.payerFood,
    this.payerReturnable,
  });

  final String reasonCode;
  final int feePiasters;
  final int foodPiasters;
  final int returnablePiasters;
  final String? payerFee;
  final String? payerFood;
  final String? payerReturnable;

  /// What the customer was charged: only the cost lines the map puts on them.
  int get chargedPiasters =>
      (payerFee == 'customer' ? feePiasters : 0) +
      (payerFood == 'customer' ? foodPiasters : 0) +
      (payerReturnable == 'customer' ? returnablePiasters : 0);
}
