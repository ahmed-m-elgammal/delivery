/// What a promo code takes off (tasks 5.9/5.10 fixture set).
enum PromoDiscountType {
  /// Percent off the delivery fee (fixture JAYLAK20, matching the home
  /// promo card).
  percentOffDelivery,

  /// Fixed amount off the items subtotal (fixture MARKETAK50).
  fixedOffItems,
}

/// A validated promo code. Description strings are backend-rendered
/// verbatim: digits appear exactly as the dashboard entered them, no
/// Arabic-Indic conversion (51996583).
class PromoCode {
  const PromoCode({
    required this.code,
    required this.type,
    required this.value,
    required this.descriptionEn,
    required this.descriptionAr,
  });

  /// The code as the customer types it (case-insensitive match).
  final String code;

  final PromoDiscountType type;

  /// Percent (1-100) for percentOffDelivery, piasters for
  /// fixedOffItems. Integer only (the repo money rule).
  final int value;

  final String descriptionEn;
  final String descriptionAr;

  /// Description in the active locale, verbatim.
  String description(String languageCode) =>
      languageCode == 'ar' ? descriptionAr : descriptionEn;

  /// Discount in integer piasters against the given cart amounts.
  /// Percent rounds nearest, half up (the agreed money rounding).
  int discountPiasters({
    required int itemsSubtotalPiasters,
    required int deliveryPiasters,
  }) {
    return switch (type) {
      PromoDiscountType.percentOffDelivery =>
        (deliveryPiasters * value + 50) ~/ 100,
      PromoDiscountType.fixedOffItems =>
        value < itemsSubtotalPiasters ? value : itemsSubtotalPiasters,
    };
  }
}
