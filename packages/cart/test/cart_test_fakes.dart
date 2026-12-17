import 'package:promo/promo.dart';
import 'package:promo/promo_testing.dart';

/// Promo pricing seam that counts calls (double-tap guard test).
class CountingPromoRepository implements PromoRepository {
  int calls = 0;

  @override
  Future<PromoPrice?> price({
    required String code,
    required List<PromoLine> lines,
    required int deliveryFeePiasters,
    int vendorDiscountPiasters = 0,
  }) {
    calls++;
    return const FakePromoRepository().price(
      code: code,
      lines: lines,
      deliveryFeePiasters: deliveryFeePiasters,
      vendorDiscountPiasters: vendorDiscountPiasters,
    );
  }
}
