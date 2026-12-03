/// A menu section tab on the vendor page (wireframe 2-vendor: All,
/// Popular, Grills, Drinks, Sides).
class MenuSection {
  const MenuSection({
    required this.id,
    required this.nameEn,
    required this.nameAr,
  });

  final String id;
  final String nameEn;
  final String nameAr;

  /// Name in the active locale.
  String name(String languageCode) => languageCode == 'ar' ? nameAr : nameEn;
}

/// One product on the vendor page grid (wireframe 2-vendor: photo,
/// name, price, add button or Sold out).
class Product {
  const Product({
    required this.id,
    required this.nameEn,
    required this.nameAr,
    required this.sectionId,
    required this.pricePiasters,
    required this.descriptionEn,
    required this.descriptionAr,
    this.soldOut = false,
  });

  final String id;
  final String nameEn;
  final String nameAr;
  final String sectionId;

  /// Integer piasters, never a float (the repo money rule). Format with
  /// AppNumberFormat.egpFromPiasters, never ad hoc.
  final int pricePiasters;

  /// Description line under the name (Ali 52413705's reference rows).
  final String descriptionEn;
  final String descriptionAr;

  /// Sold out products show the badge and no add button.
  final bool soldOut;

  /// Name in the active locale.
  String name(String languageCode) => languageCode == 'ar' ? nameAr : nameEn;

  /// Description in the active locale.
  String description(String languageCode) =>
      languageCode == 'ar' ? descriptionAr : descriptionEn;
}
