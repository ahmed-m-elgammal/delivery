import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/rider_order.dart';

/// Reads the rider's cards through the rider_orders function (0084). The
/// function checks the role itself; this class only maps its two refusals.
class SupabaseRiderOrders implements RiderOrdersRepository {
  SupabaseRiderOrders(this._client);

  factory SupabaseRiderOrders.initialized() =>
      SupabaseRiderOrders(Supabase.instance.client);

  final SupabaseClient _client;

  @override
  Future<RiderOrdersSnapshot> load() async {
    try {
      final result = await _client.rpc<dynamic>('rider_orders');
      return RiderOrdersSnapshot.fromJson(result as Map<String, dynamic>);
    } on PostgrestException catch (e) {
      if (e.message.contains('rider_order:not_a_rider')) {
        throw const NotARiderException();
      }
      if (e.message.contains('rider_order:not_signed_in')) {
        throw const NotSignedInException();
      }
      rethrow;
    }
  }
}
