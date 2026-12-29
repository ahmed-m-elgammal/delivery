import 'promo_price.dart';

/// Promo pricing seam: the cart asks the backend what a code is worth, so
/// no discount is ever computed on the client.
abstract interface class PromoRepository {
  /// Prices [code] against this cart. A refused code comes back with the
  /// backend's reason (0029, 0044), so the cart can say why it did not work.
  Future<PromoAnswer> price({
    required String code,
    required List<PromoLine> lines,
    required int deliveryFeePiasters,
    int vendorDiscountPiasters = 0,
  });
}
