import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/promo_price.dart';
import '../domain/promo_repository.dart';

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
    final result = await _client.rpc(
      'price_cart_promo',
      params: {
        'p_code': code,
        'p_items': [for (final line in lines) line.toJson()],
        'p_delivery_fee': deliveryFeePiasters,
        'p_vendor_discount': vendorDiscountPiasters,
      },
    );
    return PromoAnswer.fromJson(
      code,
      (result as Map).cast<String, dynamic>(),
    );
  }
}
