import 'item_options.dart';
import 'weight_option.dart';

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
    this.optionGroups = const [],
    this.imageKey,
    this.soldByWeight = false,
    this.pricePerKgPiasters,
    this.weightOptions = const [],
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

  /// The choices this item is sold with, each option's add-on already resolved
  /// for this variant (flow 1.4). Empty for a plain item, which is what keeps
  /// the one-tap add on the menu row.
  final List<ItemOptionGroup> optionGroups;

  /// True when the shop sells this by the kilo: the customer picks an amount
  /// from [weightOptions] and the line is priced by weight (0369), never by
  /// this product's [pricePiasters], which for a weighed item is the kilo price.
  final bool soldByWeight;

  /// The shop's price for one kilo, in integer piasters. Only a weighed item
  /// has one.
  final int? pricePerKgPiasters;

  /// The amounts the shop sells this in, in the shop's order. Empty on a plain
  /// item, and empty on a weighed item the shop has not set amounts for - which
  /// is why a weighed item with no amounts cannot be added.
  final List<WeightOption> weightOptions;

  /// True when the customer has to choose something before this can go in the
  /// cart: the amounts of a weighed item, or the choices of a configured one.
  /// Either way the row opens the item instead of adding itself.
  bool get needsChoice => soldByWeight || optionGroups.isNotEmpty;

  /// True when a weighed item has no amount to pick, so it cannot be sold until
  /// the shop sets one. Said plainly rather than hidden: this is the same
  /// silence the by-weight work exists to end.
  bool get weightAmountsMissing => soldByWeight && weightOptions.isEmpty;

  /// The stored menu photo key (`menus/<vendor>/<uuid>.<ext>`), or null when
  /// the vendor has no photo for this item. The customer app turns it into a
  /// URL; the row and the item page fall back to the shared placeholder.
  final String? imageKey;

  /// True when the item opens the item page instead of adding itself: a
  /// customer cannot choose from a menu row.
  bool get hasOptions => optionGroups.isNotEmpty;

  /// True when a required group cannot be answered at all (every choice in it
  /// is switched off), so the item cannot be sold until the vendor fixes it.
  bool get optionsUnsellable => optionGroups.any(
    (group) => group.isRequired && group.selectable.length < group.minSelect,
  );

  /// Name in the active locale.
  String name(String languageCode) => languageCode == 'ar' ? nameAr : nameEn;

  /// Description in the active locale.
  String description(String languageCode) =>
      languageCode == 'ar' ? descriptionAr : descriptionEn;
}
