import 'package:promo/promo.dart';
import 'package:promo/promo_testing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const repository = FakePromoRepository();

  group('FakePromoRepository', () {
    test('returns the matching code case-insensitively', () async {
      final promo = await repository.validate(' jaylak20 ');
      expect(promo?.code, 'JAYLAK20');
      expect(promo?.type, PromoDiscountType.percentOffDelivery);
      expect(promo?.value, 20);
    });

    test('returns null for an unknown code', () async {
      expect(await repository.validate('NOPE'), isNull);
    });
  });

  group('PromoCode.discountPiasters', () {
    const percent = PromoCode(
      code: 'JAYLAK20',
      type: PromoDiscountType.percentOffDelivery,
      value: 20,
      descriptionEn: '20% off delivery',
      descriptionAr: 'خصم 20% على التوصيل',
    );
    const fixed = PromoCode(
      code: 'MARKETAK50',
      type: PromoDiscountType.fixedOffItems,
      value: 5000,
      descriptionEn: '50 EGP off your order',
      descriptionAr: 'خصم 50 ج.م على طلبك',
    );

    test('percent off delivery rounds nearest, half up', () {
      // 20% of 1499 piasters = 299.8 -> 300.
      expect(
        percent.discountPiasters(
          itemsSubtotalPiasters: 0,
          deliveryPiasters: 1499,
        ),
        300,
      );
      // 20% of 1500 = 300 exactly.
      expect(
        percent.discountPiasters(
          itemsSubtotalPiasters: 0,
          deliveryPiasters: 1500,
        ),
        300,
      );
    });

    test('fixed off items is capped at the items subtotal', () {
      expect(
        fixed.discountPiasters(
          itemsSubtotalPiasters: 9000,
          deliveryPiasters: 1500,
        ),
        5000,
      );
      expect(
        fixed.discountPiasters(
          itemsSubtotalPiasters: 4000,
          deliveryPiasters: 1500,
        ),
        4000,
      );
    });

    test('description is locale-verbatim with no digit conversion', () {
      expect(percent.description('en'), '20% off delivery');
      expect(percent.description('ar'), 'خصم 20% على التوصيل');
    });
  });
}
