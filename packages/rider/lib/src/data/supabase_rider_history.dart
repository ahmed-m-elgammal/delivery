import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/rider_history.dart';
import '../domain/rider_order.dart';

/// Reads the rider's finished deliveries through rider_order_history (0148).
/// The function checks the role itself; this class only maps its two refusals.
class SupabaseRiderHistory implements RiderHistoryRepository {
  SupabaseRiderHistory(this._client);

  factory SupabaseRiderHistory.initialized() =>
      SupabaseRiderHistory(Supabase.instance.client);

  final SupabaseClient _client;

  @override
  Future<RiderHistoryPage> load({int limit = 20, int? before}) async {
    try {
      final result = await _client.rpc<dynamic>(
        'rider_order_history',
        params: {'p_limit': limit, 'p_before': before},
      );
      return RiderHistoryPage.fromJson(result as Map<String, dynamic>);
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
