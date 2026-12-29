import 'package:core/core.dart';

import '../domain/promo_price.dart';
import '../domain/promo_repository.dart';

/// Pre-backend promo pricing with two fixture codes: JAYLAK20 (20% off
/// delivery, matching the home promo card) and MARKETAK50 (50 EGP off the
/// items).
///
/// This stands in for the backend, so it returns the same shape the real
/// one does. It does the arithmetic only so a demo build has numbers; the
/// cart still just displays what it gets back.
class FakePromoRepository implements PromoRepository {
  const FakePromoRepository();

  static const deliveryCode = 'JAYLAK20';
  static const itemsCode = 'MARKETAK50';

  @override
  Future<PromoAnswer> price({
    required String code,
    required List<PromoLine> lines,
    required int deliveryFeePiasters,
    int vendorDiscountPiasters = 0,
  }) {
    final normalized = code.trim().toUpperCase();
    PromoAnswer? result;
    if (normalized == deliveryCode) {
      // 20% of the fee, rounded nearest half up (the agreed money rounding)
      final discount = (deliveryFeePiasters * 20 + 50) ~/ 100;
      result = PromoAnswer.priced(
        PromoPrice(
          code: normalized,
          discountProductsPiasters: 0,
          discountDeliveryPiasters: discount,
          discountTotalPiasters: discount,
        ),
      );
    } else if (normalized == itemsCode) {
      final items = lines.fold(0, (sum, line) => sum + line.lineTotalPiasters);
      final discount = 5000 < items ? 5000 : items;
      result = PromoAnswer.priced(
        PromoPrice(
          code: normalized,
          discountProductsPiasters: discount,
          discountDeliveryPiasters: 0,
          discountTotalPiasters: discount,
        ),
      );
    }
    // the backend's own word for a code that does not exist (0029), so a demo
    // build refuses the way the real one does
    return Future.delayed(
      AppDuration.medium,
      () => result ?? const PromoAnswer.refused('not_found'),
    );
  }
}
