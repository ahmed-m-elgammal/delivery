import 'promo_price.dart';

/// Promo pricing seam: the cart asks the backend what a code is worth, so
/// no discount is ever computed on the client.
abstract interface class PromoRepository {
  /// Prices [code] against this cart. Returns null when the code cannot be
  /// used; the backend's reason is deliberately not distinguished (0029).
  Future<PromoPrice?> price({
    required String code,
    required List<PromoLine> lines,
    required int deliveryFeePiasters,
    int vendorDiscountPiasters = 0,
  });
}
