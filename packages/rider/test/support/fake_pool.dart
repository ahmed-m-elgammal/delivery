import 'package:rider/rider.dart';

import 'fake_orders.dart';

/// One pool order as rider_pool() sends it. No customer field.
Map<String, dynamic> poolCard({
  String id = 'o1',
  String number = 'MK-4821',
  String? readyAt = '2026-12-05T09:48:00+00:00',
  List<Map<String, dynamic>>? vendors,
  int? distance = 1250,
  int items = 2,
  int cash = 10000,
  int fee = 3125,
  bool feeCollected = false,
}) => {
  'order_id': id,
  'number': number,
  'ready_at': readyAt,
  'part_count': (vendors ?? [poolVendor()]).length,
  'item_count': items,
  'cash_piasters': cash,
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
