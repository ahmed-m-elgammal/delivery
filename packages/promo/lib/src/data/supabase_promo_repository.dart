import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/promo_price.dart';
import '../domain/promo_repository.dart';
import 'promo_refusal_for.dart';

/// Prices promo codes on the backend (0044 `price_cart_promo`), on the
/// signed-in session, so RLS decides who is asking. No secret key.
class SupabasePromoRepository implements PromoRepository {
  SupabasePromoRepository(this._client);

  /// Uses the client the app already initialized at sign-in.
  factory SupabasePromoRepository.initialized() =>
      SupabasePromoRepository(Supabase.instance.client);

  final SupabaseClient _client;

  @override
  Future<PromoAnswer> price({
    required String code,
    required List<PromoLine> lines,
    required int deliveryFeePiasters,
    int vendorDiscountPiasters = 0,
  }) async {
    final Object? result;
    try {
      result = await _client.rpc(
        'price_cart_promo',
        params: {
          'p_code': code,
          'p_items': [for (final line in lines) line.toJson()],
          'p_delivery_fee': deliveryFeePiasters,
          'p_vendor_discount': vendorDiscountPiasters,
        },
      );
    } on PostgrestException catch (e) {
      // the function is granted to authenticated only (0044), so a session that
      // ended is refused before it runs: that is the signed-out reason, not a
      // code the customer typed wrong
      final refusal = promoRefusalFor(e);
      if (refusal != null) return refusal;
      rethrow;
    }
    if (result is! Map) return const PromoAnswer.refused('invalid');
    return PromoAnswer.fromJson(code, result.cast<String, dynamic>());
  }
}
