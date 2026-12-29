import 'package:rider/rider.dart';

import 'fake_orders.dart';

/// The order the SQL test uses: 100.00 of food plus the order's one 31.25 fee.
/// supabase/tests/0109_rider_claim_pool.sql asserts cash_piasters = 13125 for
/// it, so the card has to print 131.25 EGP. Change the server figure and these
/// three constants move with it; the screen test prints the same literal.
const int poolFoodCashPiasters = 10000;
const int poolFeePiasters = 3125;
const int poolCollectPiasters = poolFoodCashPiasters + poolFeePiasters;

/// The one-piaster fee case: 4000 of food plus a 1 piaster fee is 4001
/// piasters, the figure supabase/tests/0109_rider_claim_pool_edges.sql asserts
/// for that order. A card that dropped the fee would print 40.00 here, so the
/// one piaster is what lets that test fail.
const int poolOnePiasterFood = 4000;
const int poolOnePiasterFee = 1;
const int poolOnePiasterCollect = poolOnePiasterFood + poolOnePiasterFee;

/// One pool order as rider_pool() sends it. No customer field.
///
/// [foodCash] is the waiting bags only, the way items_total sums them. The
/// payload's 'cash_piasters' is what the rider collects at the door: 0109 adds
/// the order's one delivery fee unless the ledger already wrote it, so the fake
/// adds it the same way. A fixture that sent food-only cash is the shape that
/// made the card's words disagree with its number.
Map<String, dynamic> poolCard({
  String id = 'o1',
  String number = 'MK-4821',
  String? readyAt = '2026-12-05T09:48:00+00:00',
  bool needsPreparation = true,
  List<Map<String, dynamic>>? vendors,
  int? distance = 1250,
  int items = 2,
  String? scheduledFor,
  int foodCash = poolFoodCashPiasters,
  int fee = poolFeePiasters,
  bool feeCollected = false,
}) => {
  'order_id': id,
  'number': number,
  'ready_at': readyAt,
  'scheduled_for': scheduledFor,
  'needs_preparation': needsPreparation,
  'part_count': (vendors ?? [poolVendor()]).length,
  'item_count': items,
  'cash_piasters': feeCollected ? foodCash : foodCash + fee,
  'delivery_fee_piasters': fee,
  'delivery_fee_collected': feeCollected,
  'distance_m': distance,
  'vendors': vendors ?? [poolVendor()],
  'server_time': '2026-12-05T10:00:00+00:00',
};

Map<String, dynamic> poolVendor({
  String ar = 'مطعم النيل',
  String en = 'Nile Grill',
  String branch = 'Maadi',
}) => {
  'vendor_name_ar': ar,
  'vendor_name_en': en,
  'branch_name': branch,
  'branch_address': '9 Road 233',
  'distance_m': 1250,
};

Map<String, dynamic> poolPayload({
  List<Map<String, dynamic>>? orders,
  bool online = true,
  int active = 0,
  int max = 1,
}) => {
  'online': online,
  'active_claims': active,
  'max_active_claims': max,
  'orders': orders ?? [poolCard()],
  'server_time': '2026-12-05T10:00:00+00:00',
};

class FakePool implements RiderPoolRepository {
  FakePool(this.payloads);

  final List<Map<String, dynamic>> payloads;
  Exception? loadThrows;
  Exception? claimThrows;
  int loads = 0;
  final List<String> claimed = [];

  @override
  Future<RiderPoolSnapshot> load() async {
    loads++;
    final f = loadThrows;
    if (f != null) throw f;
    final i = loads - 1 < payloads.length ? loads - 1 : payloads.length - 1;
    return RiderPoolSnapshot.fromJson(payloads[i]);
  }

  @override
  Future<List<RiderOrder>> claim(String orderId) async {
    final f = claimThrows;
    if (f != null) throw f;
    claimed.add(orderId);
    return [RiderOrder.fromJson(card(id: 'p-$orderId'))];
  }
}
