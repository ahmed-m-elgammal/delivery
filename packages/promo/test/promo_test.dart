import 'package:promo/promo.dart';
import 'package:promo/promo_testing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const repository = FakePromoRepository();
  const lines = [PromoLine(vendorId: 'v1', lineTotalPiasters: 20000)];

  group('FakePromoRepository', () {
    test('prices a delivery code from the fee, case-insensitively', () async {
      final answer = await repository.price(
        code: ' jaylak20 ',
        lines: lines,
        deliveryFeePiasters: 1499,
      );
      expect(answer.price?.code, 'JAYLAK20');
      // 20% of 1499 = 299.8, rounded nearest half up
      expect(answer.price?.discountDeliveryPiasters, 300);
      expect(answer.price?.discountProductsPiasters, 0);
      expect(answer.price?.discountTotalPiasters, 300);
    });

    test('prices an items code from the lines, never above them', () async {
      final answer = await repository.price(
        code: 'MARKETAK50',
        lines: lines,
        deliveryFeePiasters: 2500,
      );
      expect(answer.price?.discountProductsPiasters, 5000);
      expect(answer.price?.discountTotalPiasters, 5000);

      final small = await repository.price(
        code: 'MARKETAK50',
        lines: const [PromoLine(vendorId: 'v1', lineTotalPiasters: 1200)],
        deliveryFeePiasters: 2500,
      );
      expect(small.price?.discountProductsPiasters, 1200);
    });

    test('refuses an unknown code with the reason the backend gives', () async {
      final answer = await repository.price(
        code: 'NOPE',
        lines: lines,
        deliveryFeePiasters: 2500,
      );
      expect(answer.price, isNull);
      expect(answer.refusal, 'not_found');
    });
  });

  group('PromoPrice.fromJson', () {
    test('reads the backend amounts, upper-casing the code', () {
      final price = PromoPrice.fromJson('welcome10', {
        'valid': true,
        'discount_products': 2000,
        'discount_delivery': 0,
        'discount_total': 2000,
      });
      expect(price?.code, 'WELCOME10');
      expect(price?.discountProductsPiasters, 2000);
      expect(price?.discountTotalPiasters, 2000);
    });

    test('a refused answer is null, with no amounts to read', () {
      expect(PromoPrice.fromJson('NOPE', {'valid': false, 'error': 'not_found'}), isNull);
    });
  });

  group('PromoLine', () {
    test('serializes the shape price_promo takes', () {
      expect(
        const PromoLine(vendorId: 'v1', lineTotalPiasters: 3400).toJson(),
        {'vendor_id': 'v1', 'line_total': 3400},
      );
    });
  });
}
