import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';

// Shared fixtures for the order tracking rule tests, so the rule groups can live
// in more than one file without copying them: one part with a status history,
// and the detail that holds it.

// Tells the fixture apart from "the caller passed null": order_parts.accepted_at
// can be set on a part with no accepted event in the read, or null on a part
// that has one, and both are worth a test.
const Object _derived = Object();

OrderPartTracking partTracking(
  List<String> codes, {
  List<OrderStatusStep>? flow,
  bool systemAccept = false,
  Object? acceptedAt = _derived,
  DateTime? cancellableUntil,
  // an ordinary fixture is a known non-auto shop; unknown is a failure state
  // and a test has to ask for it by passing null
  bool? autoConfirm = false,
}) {
  final at = DateTime(2025, 12, 3, 20);
  return OrderPartTracking(
    vendorNameEn: 'V',
    vendorNameAr: 'م',
    itemCount: 1,
    totalPiasters: 1000,
    flow: flow ?? deliveryFlow,
    // the server's column, not the event list: a part is accepted when
    // accepted_at is set, which is what 0120's rule reads
    acceptedAt: identical(acceptedAt, _derived)
        ? (codes.contains('accepted') ? at.add(const Duration(minutes: 1)) : null)
        : acceptedAt as DateTime?,
    cancellableUntil: cancellableUntil,
    autoConfirm: autoConfirm,
    events: [
      for (var i = 0; i < codes.length; i++)
        OrderStepEvent(
          code: codes[i],
          at: at.add(Duration(minutes: i)),
          // the server accepted this part at placement (0119, 0166)
          actorRole: systemAccept && codes[i] == 'accepted'
              ? OrderActorRoles.system
              : '',
        ),
    ],
  );
}

OrderTrackingDetail trackingDetail(
  List<OrderPartTracking> parts, {
  DateTime? scheduledFor,
}) => OrderTrackingDetail(
      displayId: '1',
      vendorCount: parts.length,
      itemCount: parts.length,
      totalPiasters: 1000,
      etaEn: 'About 25 min',
      etaAr: 'حوالي 25 دقيقة',
      parts: parts,
      cancelWindowMin: 5,
      scheduledFor: scheduledFor,
    );
