import 'vendor.dart';

/// Home's browse row: the four vendor types the backend seeds in
/// `vendor_types`, one tile each, each with its own photo (Ali, 24 December
/// 2026). The menu-name entries below are kept as values only; nothing in
/// Home selects them any more.
enum HomeCategory {
  restaurants(typeCodes: ['restaurant']),
  market(typeCodes: ['market']),
  supermarket(typeCodes: ['supermarket']),
  store(typeCodes: ['store']),

  // Retained as values with no Home entry point: the row is the four vendor
  // types above, and the tile row is the only place a category is chosen.
  pizza,
  crepes,
  fattah,
  starters;

  const HomeCategory({this.typeCodes = const []});

  /// Backend `vendor_types.code` values, one per browse type.
  final List<String> typeCodes;

  /// True when the vendor belongs to this category, even if currently closed.
  bool covers(Vendor vendor) =>
      typeCodes.isNotEmpty && typeCodes.contains(vendor.typeCode);

  /// The row itself: the four vendor types, in the order they appear.
  static const List<HomeCategory> browseRow = [
    restaurants,
    market,
    supermarket,
    store,
  ];

  /// An entry only shows if at least one vendor is open or busy, preserving
  /// Home's existing rule that a category must have somewhere real to browse.
  static List<HomeCategory> tilesFor(List<Vendor> vendors) {
    final open = vendors.where((vendor) => !vendor.isClosed);
    return [
      for (final category in browseRow)
        if (open.any(category.covers)) category,
    ];
  }
}
