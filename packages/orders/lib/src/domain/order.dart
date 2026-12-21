import 'order_placement.dart';

/// Payment methods the UI renders as localized labels.
/// How the customer pays. Cash on delivery is the only method where the rider
/// takes money at the door; everything else (the wallet today, Paymob, Fawry,
/// InstaPay and cards later) is paid before the rider arrives, which is what
/// [PaymentMethod.prepaid] says. The database decides which methods exist
/// (0248's payment_methods rows), so a new gateway is a row there and needs no
/// new value here.
enum PaymentMethod { cashOnDelivery, prepaid }

/// The order's payment method from `orders.payment_method` (0248 makes that
/// column a row in payment_methods, whose collects_at_door is true only for
/// cash). Cash is the only method the rider collects at the door, so anything
/// else is money that already arrived. A row that does not say (an older
/// server, a null) is read as cash, which is the safe direction: it never tells
/// a customer to keep money the rider is on his way to collect.
PaymentMethod paymentMethodFromCode(Object? code) {
  final value = code is String ? code.trim().toLowerCase() : '';
  return value.isEmpty || value == 'cash'
      ? PaymentMethod.cashOnDelivery
      : PaymentMethod.prepaid;
}

/// What checkout hands to the orders feature when the user places an
/// order (tasks 5.9). Money is integer piasters, never a float (the
/// repo money rule).
class PlacedOrder {
  const PlacedOrder({
    required this.vendorCount,
    required this.itemCount,
    required this.totalPiasters,
    required this.parts,
    this.lines = const [],
    this.promoCode,
    this.note = '',
    this.fulfilment = Fulfilment.delivery,
    this.idempotencyKey,
    this.addressId,
  });

  /// One part per vendor (schema-v1).
  final int vendorCount;

  /// Total line quantities across all parts.
  final int itemCount;

  /// Grand total after promo discounts, in integer piasters.
  final int totalPiasters;

  /// Per-vendor parts, so the orders feature can render the new
  /// order's tracking screen before the backend lands (tasks 5.12).
  final List<PlacedOrderPart> parts;

  /// What the server needs to price the order: one entry per item variant.
  /// The client never sends money (0035).
  final List<OrderLine> lines;

  /// A code the customer applied; the server decides whether it counts.
  final String? promoCode;

  /// The order-level special request in the customer's own words;
  /// empty when they left the field blank (Ali, 3 Dec).
  final String note;

  /// Delivered or collected (0045). Placement sends it, so the order the
  /// customer just made is the one the backend created.
  final Fulfilment fulfilment;

  /// One key per checkout attempt (0108). The same key on a retry is answered
  /// with the order it already placed instead of a second order and a second
  /// charge; null when the caller has none, which behaves as it did before.
  final String? idempotencyKey;

  /// The address the customer picked at checkout, or null for their default
  /// one. Checkout shows an address, so the order has to go to that same one.
  final String? addressId;
}

/// One vendor's slice of a placed order.
class PlacedOrderPart {
  const PlacedOrderPart({
    required this.vendorNameEn,
    required this.vendorNameAr,
    required this.itemCount,
    required this.totalPiasters,
  });

  /// Vendor names are backend content and arrive localized.
  final String vendorNameEn;
  final String vendorNameAr;
  final int itemCount;

  /// This vendor's items subtotal in integer piasters.
  final int totalPiasters;
}

/// The in-flight order card at the top of the home screen
/// (wireframe 1-home: "Order #1042 · Preparing" with a Track action).
class ActiveOrderSummary {
  const ActiveOrderSummary({
    required this.displayId,
    required this.statusCode,
    required this.vendorCount,
    required this.itemCount,
    required this.payment,
    this.totalPiasters,
    this.partsDelivered = 0,
    this.bagsArriving = 0,
  });

  /// Human-facing order number, no hash (the widget adds it).
  final String displayId;

  /// The step code the backend set (`orders.derived_status`, a
  /// `status_steps.code`). The label comes from that step's text key, so
  /// a dashboard that renames or adds a step needs no app change
  /// (schema-v1 section 4, MVVM audit A10).
  final String statusCode;
  final int vendorCount;
  final int itemCount;
  final PaymentMethod payment;

  /// Integer piasters, never a float (the repo money rule). Set on the
  /// orders screen, whose meta line shows the total; null on home,
  /// where the meta line shows the payment method instead.
  final int? totalPiasters;

  /// How many of the order's bags have arrived (`orders.parts_delivered`,
  /// 0162). The derived status is the earliest step among the bags still
  /// running, so on a multi-vendor order it says nothing about a bag that has
  /// already landed; this is what stops the active card hiding one.
  final int partsDelivered;

  /// How many bags this order will ever have arrive: every part except the
  /// ones on a terminal cancel or reject step. Not [vendorCount], which counts
  /// the kitchens the order came from even when one of them cancelled: a
  /// three-bag order with one bag cancelled must not promise "1 of 3" when only
  /// two bags will ever land. Zero when the caller did not say, and the card
  /// then falls back to [vendorCount].
  final int bagsArriving;
}

/// The "Your last order" info card on home. Order again is not on this
/// card; it lives on the Orders tab (Ali 52366683).
class LastOrderSummary {
  const LastOrderSummary({
    required this.vendorNameEn,
    required this.vendorNameAr,
    required this.itemCount,
    required this.totalPiasters,
    required this.deliveredOn,
  });

  /// Vendor names are backend content and arrive localized.
  final String vendorNameEn;
  final String vendorNameAr;
  final int itemCount;

  /// Integer piasters, never a float (the repo money rule).
  final int totalPiasters;

  /// Delivery date; the view formats it via AppDateFormat.
  final DateTime deliveredOn;

  /// Vendor name in the active locale.
  String vendorName(String languageCode) =>
      languageCode == 'ar' ? vendorNameAr : vendorNameEn;
}

/// One past order on the orders screen (wireframe 6-orders: vendor,
/// Delivered pill, date · items · total, optional note, Order again).
/// One line of a past order, enough to put it back in the cart: the
/// vendor and the item variant (the cart's product id) and the count.
class ReorderLine {
  const ReorderLine({
    required this.vendorId,
    required this.variantId,
    required this.quantity,
    this.optionIds = const [],
    this.unitPricePiasters,
  });

  final String vendorId;
  final String variantId;
  final int quantity;

  /// The choices the past line was bought with (order_items.options, 0164).
  final List<String> optionIds;

  /// What the line cost then (order_items.unit_price). The cart shows the menu
  /// as it is now, and the server prices the order again at checkout; this is
  /// only so a configured line does not go in at the bare variant's price.
  final int? unitPricePiasters;
}

class PastOrderSummary {
  const PastOrderSummary({
    required this.vendorNameEn,
    required this.vendorNameAr,
    required this.date,
    required this.itemCount,
    required this.totalPiasters,
    this.vendorCount = 1,
    this.statusCode = 'delivered',
    this.cancelReason,
    this.noteEn,
    this.noteAr,
    this.lines = const [],
  });

  /// Vendor names are backend content and arrive localized.
  final String vendorNameEn;
  final String vendorNameAr;

  /// The order's lines that can go back in the cart. Lines from before
  /// variants were recorded (0076) are left out, so an old order may be
  /// empty here and offers no Order again.
  final List<ReorderLine> lines;

  /// Order date; the view formats it via AppDateFormat.
  final DateTime date;
  final int itemCount;

  /// Integer piasters, never a float (the repo money rule).
  final int totalPiasters;

  /// How many vendors the order came from (`order_parts`, one per vendor).
  /// A multi-vendor order used to read as one kitchen's order: the row named
  /// the first vendor and printed the whole order total, so a two-vendor
  /// order looked like it all came from the first one. The row now says how
  /// many vendors it came from, and the total stays the order's own figure
  /// rather than a per-vendor one, because the delivery fee is charged once
  /// on the order and a platform promo can be spread across its parts.
  final int vendorCount;

  /// The step code the backend set (usually `delivered`, or `cancelled` /
  /// `rejected`); the pill's label comes from it.
  final String statusCode;

  /// Why the order was cancelled, as the admin typed it (`orders.cancel_reason`,
  /// written by admin_cancel_order). Free text, not localized, and null when
  /// nobody gave one: a customer's own cancel sends no reason.
  final String? cancelReason;

  /// Optional backend-rendered note, such as an unavailable-item
  /// refund; arrives localized like promo strings (51996583).
  final String? noteEn;
  final String? noteAr;

  /// Vendor name in the active locale.
  String vendorName(String languageCode) =>
      languageCode == 'ar' ? vendorNameAr : vendorNameEn;

  /// Note in the active locale, null when there is none.
  String? note(String languageCode) => languageCode == 'ar' ? noteAr : noteEn;
}
