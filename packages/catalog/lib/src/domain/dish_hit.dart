/// One dish found by search: what to show on the result row, and the
/// vendor to open on tap. Money is integer piasters.
class DishHit {
  const DishHit({
    required this.itemId,
    required this.variantId,
    required this.vendorId,
    required this.nameEn,
    required this.nameAr,
    required this.vendorNameEn,
    required this.vendorNameAr,
    required this.pricePiasters,
    required this.isOpen,
  });

  final String itemId;

  /// The variant the price is for (the cheapest one you can buy).
  final String variantId;
  final String vendorId;
  final String nameEn;
  final String nameAr;
  final String vendorNameEn;
  final String vendorNameAr;
  final int pricePiasters;
  final bool isOpen;

  String name(String languageCode) => languageCode == 'ar' ? nameAr : nameEn;

  String vendorName(String languageCode) =>
      languageCode == 'ar' ? vendorNameAr : vendorNameEn;
}
