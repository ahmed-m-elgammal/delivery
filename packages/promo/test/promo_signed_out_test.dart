import 'package:flutter_test/flutter_test.dart';
import 'package:promo/promo.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// `price_cart_promo` is granted to authenticated only (0044), so a session that
/// ended is refused by PostgREST before the function runs. Without this the cart
/// showed "we couldn't check that code" for a customer who only had to sign in
/// again.
void main() {
  test('a permission refusal is the signed-out reason', () {
    final answer = promoRefusalFor(
      const PostgrestException(
        message: 'permission denied for function price_cart_promo',
        code: '42501',
      ),
    );

    expect(answer?.refusal, 'not_signed_in');
  });

  test('an expired session is the signed-out reason', () {
    final answer = promoRefusalFor(
      const PostgrestException(message: 'JWT expired', code: 'PGRST301'),
    );

    expect(answer?.refusal, 'not_signed_in');
  });

  test('anything else is not turned into a reason here', () {
    expect(
      promoRefusalFor(const PostgrestException(message: 'boom', code: 'XX000')),
      isNull,
    );
    expect(promoRefusalFor(StateError('offline')), isNull);
  });
}
