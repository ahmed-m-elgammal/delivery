import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';

// Shared fixtures for the order tracking rule tests, so the rule groups can live
// in more than one file without copying them: one part with a status history,
// and the detail that holds it.

OrderPartTracking partTracking(
  List<String> codes, {
  List<OrderStatusStep>? flow,
  bool systemAccept = false,
}) {
  final at = DateTime(2025, 12, 3, 20);
  return OrderPartTracking(
    vendorNameEn: 'V',
    vendorNameAr: 'م',
    itemCount: 1,
    totalPiasters: 1000,
    flow: flow ?? deliveryFlow,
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

OrderTrackingDetail trackingDetail(List<OrderPartTracking> parts) =>
    OrderTrackingDetail(
      displayId: '1',
      vendorCount: parts.length,
      itemCount: parts.length,
      totalPiasters: 1000,
      etaEn: 'about 25 min',
      etaAr: 'حوالي 25 دقيقة',
      parts: parts,
      cancelWindowMin: 5,
    );
