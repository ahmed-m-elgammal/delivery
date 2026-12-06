import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/rider_order.dart';
import '../domain/rider_pool.dart';

/// Reads the open pool and claims an order through `rider_pool` and
/// `rider_claim` (0109). The functions check role, online flag and cap
/// themselves; this class only turns their refusals into exceptions.
class SupabaseRiderPool implements RiderPoolRepository {
  SupabaseRiderPool(this._client);

  factory SupabaseRiderPool.initialized() =>
      SupabaseRiderPool(Supabase.instance.client);

  final SupabaseClient _client;

  @override
  Future<RiderPoolSnapshot> load() async {
    try {
      final result = await _client.rpc<dynamic>('rider_pool');
      return RiderPoolSnapshot.fromJson(result as Map<String, dynamic>);
    } on PostgrestException catch (e) {
      throw _refusal(e);
    }
  }

  @override
  Future<List<RiderOrder>> claim(String orderId) async {
    try {
      final result = await _client.rpc<dynamic>(
        'rider_claim',
        params: {'p_order_id': orderId},
      );
      final parts = (result as Map<String, dynamic>)['parts'] as List? ?? [];
      return [
        for (final p in parts) RiderOrder.fromJson(p as Map<String, dynamic>),
      ];
    } on PostgrestException catch (e) {
      throw _refusal(e);
    }
  }

  /// The `rider_order:` family, mapped once. An unmapped code rethrows as the
  /// original exception: a new server code must look like a failure.
  Exception _refusal(PostgrestException e) {
    final m = e.message;
    if (m.contains('rider_order:already_taken')) {
      return const PoolTakenException();
    }
    if (m.contains('rider_order:too_many_active')) {
      return const PoolCapException();
    }
    if (m.contains('rider_order:not_online')) {
      return const PoolOfflineException();
    }
    if (m.contains('rider_order:vendor_rider')) {
      return const PoolVendorRiderException();
    }
    if (m.contains('rider_order:not_a_rider')) return const NotARiderException();
    if (m.contains('rider_order:not_signed_in')) {
      return const NotSignedInException();
    }
    return e;
  }
}
