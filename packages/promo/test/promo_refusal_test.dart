import 'package:flutter_test/flutter_test.dart';
import 'package:promo/promo.dart';
import 'package:promo/promo_testing.dart';

/// `price_cart_promo` refuses a code with its reason (0029, 0044): not_found,
/// not_in_period, already_used, exhausted, invalid, or not_signed_in. The cart
/// threw every one of them away while reading the reply, so the customer read
/// one sentence for six different problems.
///
/// These are the reasons the reply can carry, kept from the reply to the screen.
void main() {
  const lines = [PromoLine(vendorId: 'v1', lineTotalPiasters: 20000)];

  for (final reason in const [
    'not_found',
    'not_in_period',
    'already_used',
    'exhausted',
    'invalid',
    'not_signed_in',
  ]) {
    test('a refused answer keeps its reason: $reason', () {
      final answer = PromoAnswer.fromJson('NOPE', {
        'valid': false,
        'error': reason,
      });

      expect(answer.price, isNull);
      expect(answer.refusal, reason);
    });
  }

  test('a valid answer carries the amounts and no reason', () {
    final answer = PromoAnswer.fromJson('welcome10', {
      'valid': true,
      'discount_products': 2000,
      'discount_delivery': 0,
      'discount_total': 2000,
    });

    expect(answer.refusal, isNull);
    expect(answer.price?.code, 'WELCOME10');
    expect(answer.price?.discountTotalPiasters, 2000);
  });

  test('the fake backend refuses an unknown code with a reason', () async {
    final answer = await const FakePromoRepository().price(
      code: 'NOPE',
      lines: lines,
      deliveryFeePiasters: 2500,
    );

    expect(answer.price, isNull);
    expect(answer.refusal, 'not_found');
  });
}
