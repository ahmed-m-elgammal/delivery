import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';

// Fixtures for the refused line's tests, shared by the sentence tests and the
// screen tests so neither file copies them.

OrderPartTracking shop(
  String name, {
  required List<String> codes,
  int total = 1000,
  OrderPartRefusal? refusal,
}) => OrderPartTracking(
  vendorNameEn: name,
  vendorNameAr: name,
  itemCount: 1,
  totalPiasters: total,
  flow: deliveryFlow,
  acceptedAt: codes.contains('accepted') ? DateTime(2025, 12, 3, 20, 1) : null,
  events: [
    for (var i = 0; i < codes.length; i++)
      OrderStepEvent(
        code: codes[i],
        at: DateTime.now().add(Duration(seconds: i)),
      ),
  ],
  refusal: refusal,
);

/// The shop said no: a rejection writes an event and no decision row (0212
/// only writes a decision for a refusal at the door).
OrderPartTracking rejectedShop(String name, {int total = 12000}) =>
    shop(name, codes: ['placed', 'rejected'], total: total);

/// The customer refused the food at the door: the shop accepted and cooked it.
OrderPartTracking refusedShop(
  String name, {
  int total = 12000,
  int chargedFood = 0,
}) => shop(
  name,
  codes: ['placed', 'accepted', 'refused'],
  total: total,
  refusal: OrderPartRefusal(
    reasonCode: 'changed_mind',
    foodPiasters: 8000,
    feePiasters: 2500,
    payerFood: chargedFood > 0 ? 'customer' : 'vendor',
    payerFee: 'vendor',
  ),
);

/// An ending that is neither: a cancel leaves the food not coming, and this
/// build has no sentence for it beyond the neutral one.
OrderPartTracking cancelledShop(String name, {int total = 12000}) =>
    shop(name, codes: ['placed', 'cancelled'], total: total);
