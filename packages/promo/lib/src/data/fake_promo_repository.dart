import 'package:core/core.dart';

import '../domain/promo_code.dart';
import '../domain/promo_repository.dart';

/// Pre-backend promo validation with two fixture codes: JAYLAK20
/// (20% off delivery, matching the home promo card) and MARKETAK50
/// (50 EGP off the items).
class FakePromoRepository implements PromoRepository {
  const FakePromoRepository();

  static const codes = [
    PromoCode(
      code: 'JAYLAK20',
      type: PromoDiscountType.percentOffDelivery,
      value: 20,
      descriptionEn: '20% off delivery',
      descriptionAr: 'خصم 20% على التوصيل',
    ),
    PromoCode(
      code: 'MARKETAK50',
      type: PromoDiscountType.fixedOffItems,
      value: 5000,
      descriptionEn: '50 EGP off your order',
      descriptionAr: 'خصم 50 ج.م على طلبك',
    ),
  ];

  @override
  Future<PromoCode?> validate(String code) {
    final normalized = code.trim().toUpperCase();
    PromoCode? match;
    for (final candidate in codes) {
      if (candidate.code == normalized) match = candidate;
    }
    return Future.delayed(AppDuration.medium, () => match);
  }
}
