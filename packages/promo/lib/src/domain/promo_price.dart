/// What the backend says a promo code is worth against this cart, in
/// integer piasters. The client never computes a discount: these are the
/// backend's own numbers, so the cart and place_order cannot disagree
/// about a code (0044 `price_cart_promo`).
class PromoPrice {
  const PromoPrice({
    required this.code,
    required this.discountProductsPiasters,
    required this.discountDeliveryPiasters,
    required this.discountTotalPiasters,
  });

  /// The code as the customer typed it, upper-cased for display.
  final String code;

  /// Off the items subtotal, in integer piasters.
  final int discountProductsPiasters;

  /// Off the delivery fee, in integer piasters.
  final int discountDeliveryPiasters;

  /// The backend's total discount for this cart.
  final int discountTotalPiasters;

  /// The backend's answer, or null when the code cannot be used. A refused
  /// answer carries no amounts (0029: not_found, not_in_period,
  /// already_used, exhausted all look the same from here).
  static PromoPrice? fromJson(String code, Map<String, dynamic> json) {
    if (json['valid'] != true) return null;
    int amount(String key) => (json[key] as num?)?.toInt() ?? 0;
    return PromoPrice(
      code: code.trim().toUpperCase(),
      discountProductsPiasters: amount('discount_products'),
      discountDeliveryPiasters: amount('discount_delivery'),
      discountTotalPiasters: amount('discount_total'),
    );
  }
}

/// One vendor's share of the cart, in the shape `price_promo` takes:
/// vendor id and that part's line total in integer piasters.
class PromoLine {
  const PromoLine({required this.vendorId, required this.lineTotalPiasters});

  final String vendorId;
  final int lineTotalPiasters;

  Map<String, dynamic> toJson() => {
    'vendor_id': vendorId,
    'line_total': lineTotalPiasters,
  };
}
