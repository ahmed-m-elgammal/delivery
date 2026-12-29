import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/promo_price.dart';

/// The refusal PostgREST sends in place of an answer, if it is one.
///
/// `price_cart_promo` is granted to authenticated only (0044), so a session that
/// ended never reaches the function: PostgREST answers 42501 for a permission
/// refusal and PGRST301 for an expired token. Both are the customer having to
/// sign in again, which is a reason the field can say. Everything else is left
/// to the caller, which says it could not check the code.
PromoAnswer? promoRefusalFor(Object error) {
  if (error is! PostgrestException) return null;
  if (error.code == '42501' || error.code == 'PGRST301') {
    return const PromoAnswer.refused('not_signed_in');
  }
  return null;
}
