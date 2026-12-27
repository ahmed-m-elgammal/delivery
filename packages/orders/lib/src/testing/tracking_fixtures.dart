import '../domain/order.dart';
import '../domain/order_tracking.dart';

// Every part built here is a known non-auto shop: `autoConfirm: false` is
// stated on each one so a fixture never means "the read could not say". Null is
// a failure state, and a fixture that silently took it would leave the cancel
// open on frames that are about a shop which answered.

/// Pre-backend seed of the default delivery flow (schema-v1 section
/// 4 default steps, text keys are MY PICK names). Replaced by the
/// `status_steps` rows once the backend lands.
const deliveryFlow = [
  OrderStatusStep(code: 'placed', position: 0, textKey: 'order_step_placed'),
  OrderStatusStep(
    code: 'accepted',
    position: 1,
    textKey: 'order_step_accepted',
  ),
  OrderStatusStep(
    code: 'preparing',
    position: 2,
    textKey: 'order_step_preparing',
  ),
  OrderStatusStep(code: 'ready', position: 3, textKey: 'order_step_ready'),
  OrderStatusStep(
    code: 'picked_up',
    position: 4,
    textKey: 'order_step_picked_up',
  ),
  OrderStatusStep(
    code: 'on_the_way',
    position: 5,
    textKey: 'order_step_on_the_way',
  ),
  OrderStatusStep(
    code: 'delivered',
    position: 6,
    textKey: 'order_step_delivered',
    isTerminal: true,
  ),
  OrderStatusStep(
    code: 'cancelled',
    position: 7,
    textKey: 'order_step_cancelled',
    kind: OrderStepKind.cancel,
    isTerminal: true,
  ),
  OrderStatusStep(
    code: 'rejected',
    position: 8,
    textKey: 'order_step_rejected',
    kind: OrderStepKind.reject,
    isTerminal: true,
  ),
];

List<OrderStepEvent> _events(DateTime base, Map<String, int> minutes) => [
  for (final entry in minutes.entries)
    OrderStepEvent(
      code: entry.key,
      at: DateTime(base.year, base.month, base.day, base.hour, entry.value),
    ),
];

/// Wireframe 4-tracking: Abu Tarek delivered, Zaghloul on the way, so
/// the headline is the slower part. Cancel is closed (both accepted).
OrderTrackingDetail wireframeTracking() {
  final base = DateTime(2025, 12, 2, 20);
  return OrderTrackingDetail(
    displayId: '1042',
    vendorCount: 2,
    itemCount: 3,
    // the door's money: the two bags' items (160 + 81.25), the delivery fee
    // and the order's own discount, which is the total the screen shows
    totalPiasters: 26250,
    itemsTotalPiasters: 24125,
    deliveryFeePiasters: 2625,
    discountPiasters: 500,
    paymentMethod: 'cash',
    etaEn: 'About 25 min',
    etaAr: 'حوالي 25 دقيقة',
    cancelWindowMin: 5,
    parts: [
      OrderPartTracking(
        autoConfirm: false,
        vendorNameEn: 'Abu Tarek Restaurant',
        vendorNameAr: 'مطعم أبو طارق',
        itemCount: 2,
        totalPiasters: 16000,
        flow: deliveryFlow,
        acceptedAt: DateTime(base.year, base.month, base.day, base.hour, 4),
        events: _events(base, {
          'placed': 2,
          'accepted': 4,
          'preparing': 6,
          'ready': 19,
          'picked_up': 24,
          'on_the_way': 26,
          'delivered': 41,
        }),
      ),
      OrderPartTracking(
        autoConfirm: false,
        vendorNameEn: 'Zaghloul Market',
        vendorNameAr: 'زغلول ماركت',
        itemCount: 2,
        totalPiasters: 8125,
        flow: deliveryFlow,
        acceptedAt: DateTime(base.year, base.month, base.day, base.hour, 4),
        events: _events(base, {
          'placed': 2,
          'accepted': 4,
          'preparing': 6,
          'ready': 19,
          'picked_up': 24,
          'on_the_way': 24,
        }),
      ),
    ],
  );
}

/// One vendor, one bag, one rider: the shape the cash-at-the-door card is for.
/// The breakdown is coherent - items 220 + delivery 26.25 - discount 5 = 241.25.
OrderTrackingDetail singleVendorTracking() {
  final base = DateTime(2025, 12, 3, 20);
  return OrderTrackingDetail(
    displayId: '1043',
    vendorCount: 1,
    itemCount: 3,
    totalPiasters: 24125,
    itemsTotalPiasters: 22000,
    deliveryFeePiasters: 2625,
    discountPiasters: 500,
    paymentMethod: 'cash',
    etaEn: 'About 25 min',
    etaAr: 'حوالي 25 دقيقة',
    cancelWindowMin: 5,
    parts: [
      OrderPartTracking(
        autoConfirm: false,
        vendorNameEn: 'Abu Tarek Restaurant',
        vendorNameAr: 'مطعم أبو طارق',
        itemCount: 3,
        totalPiasters: 22000,
        flow: deliveryFlow,
        flowCode: 'delivery_platform',
        acceptedAt: DateTime(base.year, base.month, base.day, base.hour, 4),
        events: _events(base, {
          'placed': 2,
          'accepted': 4,
          'preparing': 6,
          'ready': 19,
          'picked_up': 24,
          'on_the_way': 26,
        }),
      ),
    ],
  );
}

/// Every part delivered: the tracking screen shows its delivered beat.
OrderTrackingDetail deliveredTracking() {
  final base = DateTime(2025, 12, 2, 20);
  const deliveredAt = {
    'placed': 2,
    'accepted': 4,
    'preparing': 6,
    'ready': 19,
    'picked_up': 24,
    'on_the_way': 26,
    'delivered': 41,
  };
  final wireframe = wireframeTracking();
  return OrderTrackingDetail(
    displayId: wireframe.displayId,
    vendorCount: wireframe.vendorCount,
    itemCount: wireframe.itemCount,
    totalPiasters: wireframe.totalPiasters,
    itemsTotalPiasters: wireframe.itemsTotalPiasters,
    deliveryFeePiasters: wireframe.deliveryFeePiasters,
    discountPiasters: wireframe.discountPiasters,
    paymentMethod: wireframe.paymentMethod,
    cancelWindowMin: wireframe.cancelWindowMin,
    parts: [
      for (final part in wireframe.parts)
        OrderPartTracking(
          autoConfirm: false,
          vendorNameEn: part.vendorNameEn,
          vendorNameAr: part.vendorNameAr,
          itemCount: part.itemCount,
          totalPiasters: part.totalPiasters,
          flow: deliveryFlow,
          events: _events(base, deliveredAt),
        ),
    ],
  );
}

/// A just-placed order: every part has only its Placed event.
OrderTrackingDetail placedTracking(
  String displayId,
  PlacedOrder order,
  DateTime now,
) => OrderTrackingDetail(
  displayId: displayId,
  vendorCount: order.vendorCount,
  itemCount: order.itemCount,
  totalPiasters: order.totalPiasters,
  // a placed order's own lines: the items are the total here, because a
  // PlacedOrder carries no fee of its own
  itemsTotalPiasters: order.totalPiasters,
  paymentMethod: 'cash',
  etaEn: 'About 25 min',
  etaAr: 'حوالي 25 دقيقة',
  cancelWindowMin: 5,
  parts: [
    for (final part in order.parts)
      OrderPartTracking(
        autoConfirm: false,
        vendorNameEn: part.vendorNameEn,
        vendorNameAr: part.vendorNameAr,
        itemCount: part.itemCount,
        totalPiasters: part.totalPiasters,
        flow: deliveryFlow,
        events: [OrderStepEvent(code: 'placed', at: now)],
      ),
  ],
);

/// The tracking after the customer cancelled: parts that were not
/// delivered get the cancel step.
OrderTrackingDetail cancelledTracking(
  OrderTrackingDetail detail,
  DateTime now,
) => OrderTrackingDetail(
  displayId: detail.displayId,
  vendorCount: detail.vendorCount,
  itemCount: detail.itemCount,
  totalPiasters: detail.totalPiasters,
  itemsTotalPiasters: detail.itemsTotalPiasters,
  deliveryFeePiasters: detail.deliveryFeePiasters,
  discountPiasters: detail.discountPiasters,
  paymentMethod: detail.paymentMethod,
  etaEn: detail.etaEn,
  etaAr: detail.etaAr,
  cancelWindowMin: detail.cancelWindowMin,
  helpWhatsappNumber: detail.helpWhatsappNumber,
  parts: [
    for (final part in detail.parts)
      OrderPartTracking(
        autoConfirm: false,
        vendorNameEn: part.vendorNameEn,
        vendorNameAr: part.vendorNameAr,
        itemCount: part.itemCount,
        totalPiasters: part.totalPiasters,
        flow: part.flow,
        events: [
          ...part.events,
          OrderStepEvent(code: 'cancelled', at: now),
        ],
      ),
  ],
);
