import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/order_placement.dart';
import 'orders_gateway.dart';

/// The only code that talks to Supabase for ordering, on the signed-in
/// session, so RLS decides what the customer can do. No secret key.
class SupabaseOrdersGateway implements OrdersGateway {
  SupabaseOrdersGateway(this._client);

  /// Uses the client the app already initialized at sign-in (the same one the
  /// auth gateway and the catalog read use).
  factory SupabaseOrdersGateway.initialized() =>
      SupabaseOrdersGateway(Supabase.instance.client);

  final SupabaseClient _client;

  @override
  Future<List<Map<String, dynamic>>> addresses() async {
    final rows = await _client
        .from('addresses')
        .select('id, line, phone, is_default')
        .filter('deleted_at', 'is', null)
        .order('is_default', ascending: false)
        .order('created_at');
    return (rows as List).cast<Map<String, dynamic>>();
  }

  @override
  Future<String> placeOrder({
    required String addressId,
    required List<Map<String, dynamic>> lines,
    String? promoCode,
  }) async {
    try {
      final id = await _client.rpc(
        'place_order',
        params: {
          'p_address_id': addressId,
          'p_lines': lines,
          'p_promo_code': (promoCode ?? '').trim().isEmpty ? null : promoCode,
        },
      );
      return id as String;
    } on PostgrestException catch (e) {
      throw _failure(e.message);
    }
  }

  @override
  Future<void> cancelOrder({
    required String orderId,
    String reason = '',
  }) async {
    try {
      await _client.rpc(
        'cancel_order',
        params: {
          'p_order_id': orderId,
          'p_reason': reason.trim().isEmpty ? null : reason.trim(),
        },
      );
    } on PostgrestException catch (e) {
      throw _failure(e.message);
    }
  }

  /// The server answers with `<function>:<code>` (0035, 0036) and the app maps
  /// the code to a localized line. Anything else keeps the raw message so it
  /// is not silently swallowed as a known code.
  Exception _failure(String message) {
    final code = message.trim();
    if (code.startsWith('place_order:') || code.startsWith('cancel_order:')) {
      return OrderFailure(code);
    }
    return OrderFailure(code);
  }
}
