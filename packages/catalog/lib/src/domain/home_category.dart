import 'vendor.dart';

/// The browse tiles on the home screen: the four vendor types merged into
/// two (Ali 84150019, point 2: "If Store, Supermarket and Market overlap in
/// v1, merge them").
///
/// A tile is a group of backend `vendor_types.code` values, not one row of
/// that table. The old tiles switched on the plural fixture ids, so no real
/// (singular) type code ever matched and every tile drew the same fallback
/// icon.
enum HomeCategory {
  /// Ready food: the `restaurant` type.
  restaurants(['restaurant']),

  /// Groceries and household: market, supermarket and store in one tile.
  market(['market', 'supermarket', 'store']);

  const HomeCategory(this.typeCodes);

  /// The `vendor_types.code` values this tile lists.
  final List<String> typeCodes;

  /// True when [vendor] is one of this tile's types.
  bool covers(Vendor vendor) => typeCodes.contains(vendor.typeCode);

  /// The tiles to draw for [vendors], in the agreed order. A tile appears
  /// only while it has a vendor a customer can order from right now (open
  /// or busy); a tile whose vendors are all closed is a dead end and stays
  /// off the screen (Ali 84150019, point 4).
  static List<HomeCategory> tilesFor(List<Vendor> vendors) => [
    for (final category in values)
      if (vendors.any((vendor) => !vendor.isClosed && category.covers(vendor)))
        category,
  ];
}
