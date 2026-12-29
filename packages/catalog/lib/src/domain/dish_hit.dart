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
    this.imageKey,
    this.soldByWeight = false,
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

  /// True when [pricePiasters] is the price of one kilo, not of a bag (0378).
  /// The card prints the unit beside it, because the same number means two
  /// different things and the row is where the customer reads it.
  final bool soldByWeight;
  final bool isOpen;

  /// The dish photo the vendor uploaded, when there is one the app can load
  /// (`menus/<vendor>/<file>`). Null on a build with no photo service and on a
  /// row the search function did not carry a photo for: the card then draws
  /// the shared placeholder in the same slot.
  final String? imageKey;

  String name(String languageCode) => languageCode == 'ar' ? nameAr : nameEn;

  String vendorName(String languageCode) =>
      languageCode == 'ar' ? vendorNameAr : vendorNameEn;
}
