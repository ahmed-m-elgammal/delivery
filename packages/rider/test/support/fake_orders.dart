import 'dart:async';

import 'package:rider/rider.dart';

/// A rider card as rider_card_json returns it.
Map<String, dynamic> card({
  String id = 'p1',
  String number = 'MK-4821',
  String status = 'ready',
  String? readyAt = '2026-12-05T09:48:00+00:00',

  /// The slot the order is for (0356). Null is an order for now, which is what
  /// most payloads are.
  String? scheduledFor,
  String vendorAr = 'مطعم النيل',
  String vendorEn = 'Nile Grill',
  int cash = 18500,
  int fee = 3125,
  bool feeCollected = false,

  /// Another part of the order is still in flight and the fee is not written:
  /// the server cannot name the total and sends null.
  bool totalUnknown = false,

  /// The server's own total, when it disagrees with cash plus fee (a discount,
  /// a different fee, a rounding). Pass it to pin a screen to the number the
  /// server sent: a client that summed cash and fee would print a different
  /// figure, which is the whole point of the case that uses it. It wins over
  /// [feeCollected] and [totalUnknown].
  int? totalPiasters,
  String branchName = 'Maadi',
  String? branchAddress = '9 Road 233',
  String? addressLine = '12 Street 9',

  /// The four parts of the door (0156). Null is what the server sends for an
  /// address saved before that migration and for a customer who left a part
  /// blank, so it is the default here too.
  String? addressFloor,
  String? addressApartment,
  String? addressLandmark,
  String? addressNote,

  /// The pins rider_card_json sends (0154). Null is what the server sends for a
  /// branch with no location, an order placed without a dropped pin, and any
  /// part that has already finished, so it is the default here too.
  Map<String, dynamic>? branchPin,
  Map<String, dynamic>? customerPin,

  /// The order this bag belongs to (0161). Null is what a server older than
  /// 0161 sends, and the app then keeps the bag as its own job rather than
  /// guessing. Two bags of one order pass the same id.
  String? orderId,

  /// The order's headline step, the least advanced open bag, worked out in SQL
  /// from status_steps.position (0161). Defaults to this bag's own step, which
  /// is what a single-bag order's headline is.
  String? orderStatus,

  /// What the rider collects for the whole order (0161). Null is what an older
  /// server sends and what a two-bag order sends while no single figure is
  /// honest.
  int? orderCash,
}) => {
  'part_id': id,
  'number': number,
  'order_id': orderId,
  'order_status': orderStatus ?? status,
  'order_cash_piasters': orderCash,
  'status': status,
  'ready_at': readyAt,
  'scheduled_for': scheduledFor,
  'vendor_name_ar': vendorAr,
  'vendor_name_en': vendorEn,
  'branch_name': branchName,
  'branch_address': branchAddress,
  'branch_location': branchPin,
  'branch_phones': ['+201000000001'],
  'customer_name': 'Mona',
  'customer_phone': '+201000000002',
  'address_line': addressLine,
  'address_floor': addressFloor,
  'address_apartment': addressApartment,
  'address_landmark': addressLandmark,
  'address_note': addressNote,
  'customer_location': customerPin,
  'payment_method': 'cash',
  'items_piasters': cash + 1000,
  'delivery_fee_piasters': fee,
  'delivery_fee_collected': feeCollected,
  'cash_piasters': cash,
  // what a server sends now that 0101 computes the field: the part's cash once
  // the fee is written, null while another part could be delivered first, else
  // the cash plus the fee net of its discount.
  'cash_to_collect_piasters':
      totalPiasters ??
      (feeCollected
          ? cash
          : totalUnknown
          ? null
          : cash + fee),
  'lines': [
    {'name_ar': 'كفتة', 'name_en': 'Kofta', 'quantity': 2},
  ],
};

/// The four money states 0101's rider_card_json can send, named for the state
/// rather than for the knob, so a test or a frame reads as the contract does.
///
/// The server picks one; the client prints it and never does the sums. Each is
/// a payload, not a rule: if 0101's case list changes, these change with it.

/// The fee is already ledgered for this order, so this part's cash is all the
/// rider collects.
Map<String, dynamic> cardFeeLedgered({int cash = 18500}) =>
    card(cash: cash, feeCollected: true);

/// Fee already ledgered and the part's items net to nothing once the vendor
/// and promo discounts are applied: a real zero, and the client prints it as a
/// figure rather than as "the server does not know yet". The food line says 0
/// too, because that is what the part's cash is.
Map<String, dynamic> cardZero({int fee = 3125}) =>
    card(cash: 0, fee: fee, totalPiasters: 0, feeCollected: true);

/// Nothing else in flight, fee not ledgered: this part's delivery writes the
/// fee, so the total is the cash plus the fee.
Map<String, dynamic> cardOnlyPartLeft({int cash = 18500, int fee = 3125}) =>
    card(cash: cash, fee: fee);

/// Another platform part of this order is still on a normal step, so whichever
/// is delivered first carries the fee and the server sends no total.
Map<String, dynamic> cardOtherPartInFlight({int cash = 18500}) =>
    card(cash: cash, totalUnknown: true);

Map<String, dynamic> payload(
  List<Map<String, dynamic>> orders, {
  String serverTime = '2026-12-05T10:00:00+00:00',
  bool? hasActivePart,
}) => {
  'orders': orders,
  'server_time': serverTime,
  'has_active_part': ?hasActivePart,
};

/// Answers from a script: each call takes the next step (a payload or an error).
class FakeOrders implements RiderOrdersRepository {
  FakeOrders(this._steps);

  final List<Object> _steps;
  int calls = 0;

  @override
  Future<RiderOrdersSnapshot> load() async {
    final step = _steps[calls < _steps.length ? calls : _steps.length - 1];
    calls++;
    if (step is Map<String, dynamic>) return RiderOrdersSnapshot.fromJson(step);
    throw step;
  }
}

/// Answers the first call at once, then holds every later call until the test
/// completes it, so two refresh paths can be in flight together.
class GatedOrders implements RiderOrdersRepository {
  GatedOrders(this._first);

  final Map<String, dynamic> _first;
  final pending = <Completer<RiderOrdersSnapshot>>[];
  int calls = 0;

  @override
  Future<RiderOrdersSnapshot> load() {
    calls++;
    if (calls == 1) return Future.value(RiderOrdersSnapshot.fromJson(_first));
    final c = Completer<RiderOrdersSnapshot>();
    pending.add(c);
    return c.future;
  }
}

/// Answers the first call, then never answers again (a socket that hangs).
class HangingOrders implements RiderOrdersRepository {
  HangingOrders(this._first);

  final Map<String, dynamic> _first;
  int calls = 0;

  @override
  Future<RiderOrdersSnapshot> load() {
    calls++;
    if (calls == 1) return Future.value(RiderOrdersSnapshot.fromJson(_first));
    return Completer<RiderOrdersSnapshot>().future;
  }
}

class FakeActions implements RiderOrderActions {
  FakeActions(this._steps, {this.dropStep});

  final List<Object> _steps;

  /// What rider_drop_order answers: null is the server taking the order back,
  /// anything else is thrown at the caller.
  final Object? dropStep;

  /// What order_part_outcome answers for a refusal: null is the server taking
  /// it, anything else is thrown at the caller.
  Object? refuseStep;

  final taken = <String>[];
  final dropped = <String>[];
  final refusals = <String>[];

  @override
  Future<RiderOrder> advance(String partId, String action) async {
    final step =
        _steps[taken.length < _steps.length ? taken.length : _steps.length - 1];
    taken.add('$partId:$action');
    if (step is Map<String, dynamic>) return RiderOrder.fromJson(step);
    throw step;
  }

  @override
  Future<void> drop(String partId) async {
    dropped.add(partId);
    final step = dropStep;
    if (step != null) throw step;
  }

  @override
  Future<void> refuse(String partId, String reasonCode) async {
    refusals.add('$partId:$reasonCode');
    final step = refuseStep;
    if (step != null) throw step;
  }
}
