import 'package:core/core.dart';

import 'rider_stop.dart';

/// One item line on a rider card.
class RiderOrderLine {
  const RiderOrderLine({
    required this.nameAr,
    required this.nameEn,
    required this.quantity,
    this.variantAr,
    this.variantEn,
    this.note,
    this.orderedGrams,
  });

  factory RiderOrderLine.fromJson(Map<String, dynamic> json) => RiderOrderLine(
    nameAr: (json['name_ar'] ?? '') as String,
    nameEn: (json['name_en'] ?? json['name_ar'] ?? '') as String,
    variantAr: json['variant_ar'] as String?,
    variantEn: json['variant_en'] as String?,
    note: json['note'] as String?,
    quantity: (json['quantity'] as num?)?.toInt() ?? 1,
    orderedGrams: _grams(json['ordered_grams']),
  );

  final String nameAr;
  final String nameEn;
  final String? variantAr;
  final String? variantEn;
  final String? note;
  final int quantity;

  /// How much of a weighed line the customer bought (order_items
  /// .ordered_grams, 0369). It is the amount times the quantity, so two 500 g
  /// bags are 1000 g. Null on a line sold by the piece, on a server older than
  /// 0380 that does not send it, and for any value that is not a positive
  /// number - the card then draws no amount rather than a zero, because a zero
  /// is a wrong weight, not a missing one. 0369 leaves the column null for a
  /// piece line and weight_options.grams is checked > 0, so nothing can write a
  /// zero today; [RiderOrderLine.fromJson] folds one anyway, the same way the
  /// dashboard's order-card.ts reads it, so the next writer of that column
  /// cannot put "0 g" on a packer's card.
  final int? orderedGrams;

  /// What one of them weighs: the amount the cart shows beside the same "2 x",
  /// and the number a rider picks the bag by.
  ///
  /// [orderedGrams] is the amount TIMES the quantity (0369 writes w.grams *
  /// l.qty), so a line of two 500 g bags carries 1000 and the caption under
  /// "2 x tomatoes" is 500 g, not a kilo. The division is exact by
  /// construction - both sides are integers and the total was multiplied from
  /// the unit - so nothing is rounded here. A stored total that does not divide
  /// by the count can only come from a hand-written row, and it reads as no
  /// amount rather than as a number that is not what one of them weighs; the
  /// cart's own reorder path (reorder_use_case.dart) refuses such a line on the
  /// same rule.
  int? get perUnitGrams {
    final total = orderedGrams;
    if (total == null || quantity <= 0) return null;
    return total % quantity == 0 ? total ~/ quantity : null;
  }
}

/// A grams count from the payload: a positive whole number, or null.
///
/// Absent, null, zero and negative all read null. A zero is a wrong weight and
/// not a missing one, so the card says nothing rather than "0 g".
int? _grams(Object? value) {
  final number = (value as num?)?.toInt();
  return number != null && number > 0 ? number : null;
}

/// A rider's delivery card: one vendor's bag of an order, as the backend's
/// rider_card_json returns it. Money is integer piasters.
class RiderOrder {
  const RiderOrder({
    required this.partId,
    required this.number,
    required this.status,
    required this.vendorNameAr,
    required this.vendorNameEn,
    required this.cashPiasters,
    required this.cashToCollectPiasters,
    required this.deliveryFeePiasters,
    required this.deliveryFeeCollected,
    required this.itemsPiasters,
    required this.lines,
    this.readyAt,
    this.branchName,
    this.branchAddress,
    this.branchPhones = const [],
    this.customerName,
    this.customerPhone,
    this.addressLine,
    this.addressFloor,
    this.addressApartment,
    this.addressLandmark,
    this.addressNote,
    this.branchLocation,
    this.customerLocation,
    this.orderId,
    this.orderStatus,
    this.orderCashPiasters,
    this.note,
    this.scheduledFor,
  });

  factory RiderOrder.fromJson(Map<String, dynamic> json) => RiderOrder(
    partId: json['part_id'] as String,
    number: (json['number'] ?? '') as String,
    status: (json['status'] ?? '') as String,
    readyAt: AppInstant.parse(json['ready_at']),
    scheduledFor: AppInstant.parse(json['scheduled_for']),
    vendorNameAr: (json['vendor_name_ar'] ?? '') as String,
    vendorNameEn:
        (json['vendor_name_en'] ?? json['vendor_name_ar'] ?? '') as String,
    branchName: json['branch_name'] as String?,
    branchAddress: json['branch_address'] as String?,
    branchLocation: RiderPin.fromJson(json['branch_location']),
    branchPhones: [
      for (final p in (json['branch_phones'] as List? ?? const []))
        if (p is String) p,
    ],
    customerName: json['customer_name'] as String?,
    customerPhone: json['customer_phone'] as String?,
    addressLine: json['address_line'] as String?,
    addressFloor: json['address_floor'] as String?,
    addressApartment: json['address_apartment'] as String?,
    addressLandmark: json['address_landmark'] as String?,
    addressNote: json['address_note'] as String?,
    customerLocation: RiderPin.fromJson(json['customer_location']),
    itemsPiasters: (json['items_piasters'] as num?)?.toInt() ?? 0,
    deliveryFeePiasters: (json['delivery_fee_piasters'] as num?)?.toInt() ?? 0,
    deliveryFeeCollected: json['delivery_fee_collected'] == true,
    cashPiasters: (json['cash_piasters'] as num?)?.toInt() ?? 0,
    orderId: json['order_id'] as String?,
    note: json['note'] as String?,
    orderStatus: json['order_status'] as String?,
    orderCashPiasters: (json['order_cash_piasters'] as num?)?.toInt(),
    cashToCollectPiasters: (json['cash_to_collect_piasters'] as num?)?.toInt(),
    lines: [
      for (final l in (json['lines'] as List? ?? const []))
        RiderOrderLine.fromJson(l as Map<String, dynamic>),
    ],
  );

  final String partId;
  final String number;

  /// The slot a scheduled order is for (0356), on the device's clock. Null is
  /// an order for now, which is every order placed before the picker existed.
  final DateTime? scheduledFor;

  /// The order this bag belongs to (0161). Null on a server older than that
  /// migration: the app then cannot prove two bags are one order, so it keeps
  /// showing them as separate jobs rather than guessing.
  final String? orderId;

  /// The order's headline step, the least advanced bag still open, worked out
  /// in SQL from `status_steps.position` (0161). The app only localizes it; it
  /// never orders the steps itself, because the order is data (rule 6).
  final String? orderStatus;

  /// The customer's note for the whole order (`orders.note`, 0232), sent from
  /// 0234. Null when they wrote none, and on a server older than 0234 - which
  /// is why the card draws only what it got.
  final String? note;

  /// What the rider asks for at the door for the whole order (0161): every bag
  /// of it still open, plus the order's one delivery fee unless the ledger
  /// already wrote it. Null on an older server, and the job card then prints
  /// the figure only when the order is a single bag.
  final int? orderCashPiasters;

  /// Flow step code. `rider_orders` also returns parts still at placed,
  /// accepted or preparing (a rider can be assigned at any step), so this is
  /// not limited to ready, picked_up and on_the_way.
  final String status;
  final DateTime? readyAt;
  final String vendorNameAr;
  final String vendorNameEn;
  final String? branchName;
  final String? branchAddress;
  final List<String> branchPhones;
  final String? customerName;
  final String? customerPhone;
  final String? addressLine;

  /// The four parts of the door the customer typed at checkout (0156), sent
  /// from the order's own copy: the floor, the flat, the building beside it
  /// and the customer's note. Each is null when the customer left it blank,
  /// when the address was saved before 0156, or on a pickup order - so the
  /// card draws only what it got and never an empty line.
  final String? addressFloor;
  final String? addressApartment;
  final String? addressLandmark;
  final String? addressNote;

  /// The branch's own pin, when the branch has one (vendor_branches.location).
  /// A branch location is not private, so the card sends it whether or not the
  /// delivery is still open.
  final RiderPin? branchLocation;

  /// The customer's dropped pin (orders.address_location). Null when the order
  /// was placed without one, and null once the part has finished: 0154 sends
  /// it only while the delivery is still the rider's to run.
  final RiderPin? customerLocation;

  final int itemsPiasters;

  /// The order's delivery fee, after discounts. Collected once for the whole
  /// order, not per bag: it is never part of [cashPiasters].
  final int deliveryFeePiasters;

  /// True once the fee was written to the ledger for this order, by whichever
  /// part was delivered first (0028). After that no part carries it again.
  final bool deliveryFeeCollected;

  /// Cash for this bag only: items minus discounts, no delivery fee.
  final int cashPiasters;

  /// What the rider asks for at the door. No RPC sends
  /// `cash_to_collect_piasters` today, so on every real order this is null and
  /// the screens take their fallback. The field is forward-looking until a
  /// migration computes it: when one does, the figure is this part's cash plus
  /// the order's delivery fee when this part is the only one left to deliver,
  /// and the client still never adds the fee itself.
  ///
  /// In the meantime the card and the delivered confirmation print the food
  /// cash, which is exact, and a line naming the fee and the part that carries
  /// it, so the rider adds the two at the door rather than reading a total
  /// nobody computed. On a single-part order that is two lines where one
  /// 216.25 figure used to be. It is the price of not printing a total the
  /// server did not compute.
  ///
  /// Null also covers an order the server could not name even once it can: with
  /// two parts still in flight the ledger gives the fee to whichever part is
  /// delivered first (rules-v1 Q5, 0060, 0028), so no card can name its own
  /// total before then. Naming the carrier earlier would need a fee write at
  /// cancel time, which is a money-rules change and is not made.
  final int? cashToCollectPiasters;
  final List<RiderOrderLine> lines;

  String vendorName(String languageCode) =>
      languageCode == 'ar' ? vendorNameAr : vendorNameEn;

  /// Where the pickup opens in the device's maps app: the branch pin when the
  /// server sent one, the branch address searched when it did not. Null when
  /// the card has neither, so no button is drawn that opens nothing.
  Uri? get branchMapsLink =>
      riderStopLink(pin: branchLocation, address: branchAddress);

  /// Where the drop opens in the device's maps app, on the same rule.
  Uri? get customerMapsLink =>
      riderStopLink(pin: customerLocation, address: addressLine);

  /// How far apart the two stops are, straight line, in metres. Null when the
  /// card carries no pin for one of them, so a screen shows no distance rather
  /// than a guess.
  int? get stopsDistanceM =>
      riderStopsDistanceM(branchLocation, customerLocation);
}

/// The rider's open orders plus the server clock they were read at, so
/// "time since ready" does not depend on the phone's clock.
class RiderOrdersSnapshot {
  const RiderOrdersSnapshot({
    required this.orders,
    required this.serverTime,
    this.hasActivePart,
  });

  factory RiderOrdersSnapshot.fromJson(Map<String, dynamic> json) =>
      RiderOrdersSnapshot(
        orders: [
          for (final o in (json['orders'] as List? ?? const []))
            RiderOrder.fromJson(o as Map<String, dynamic>),
        ],
        hasActivePart:
            (json['has_active_part'] as bool?) ??
            (throw const FormatException(
              'rider_orders sent no has_active_part',
            )),
        serverTime:
            AppInstant.parse(json['server_time']) ??
            (throw const FormatException('rider_orders sent no server_time')),
      );

  final List<RiderOrder> orders;

  /// The server's own answer to "does this rider have an unfinished part"
  /// (`rider_has_active_part`, the rule `set_rider_online` and
  /// `request_my_account_deletion` apply). [RiderOrdersSnapshot.fromJson]
  /// refuses a payload that does not carry it, so a server that stops sending
  /// the field is a failed read and can never look like "nothing hidden". Null
  /// is what a snapshot built without it carries: not known, which is never the
  /// same as false.
  final bool? hasActivePart;

  /// The one client definition of "unfinished", shared by the online pill, log
  /// out and the deletion request. The server's answer when it sent one. With
  /// none, an open order in the list still proves it (true); an empty list
  /// proves nothing, because the list is narrower than the server's rule (it
  /// leaves out held parts and parts switched to a vendor's rider), so null.
  bool? get unfinished => hasActivePart ?? (orders.isNotEmpty ? true : null);

  /// The backend's clock when the list was read. A read without it is a
  /// failed read: the phone's own clock is never used for "time since ready".
  final DateTime serverTime;
}

/// The backend saw no signed-in session (rider_order:not_signed_in).
class NotSignedInException implements Exception {
  const NotSignedInException();
}

/// The backend refused the call because the account is not an approved rider.
class NotARiderException implements Exception {
  const NotARiderException();
}

/// Where a rider's orders come from.
abstract interface class RiderOrdersRepository {
  /// Throws [NotARiderException] for an account that is not an approved rider
  /// and [NotSignedInException] when there is no session.
  Future<RiderOrdersSnapshot> load();
}
