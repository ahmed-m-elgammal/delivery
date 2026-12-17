import 'search_text.dart';
import 'vendor.dart';

/// Home browse combines the existing vendor groups with a few catalogue
/// categories that have approved artwork. Each uses the vendor's own type
/// code or the active menu category names carried by its catalogue card.
enum HomeCategory {
  restaurants(typeCodes: ['restaurant']),
  market(typeCodes: ['market', 'supermarket', 'store']),
  pizza(menuNames: ['pizza', 'بيتزا']),
  crepes(menuNames: ['crepes', 'crepes and rolls', 'كريب', 'كريب ورول']),
  fattah(
    menuNames: ['fattah', 'family fattah', 'فتة', 'الفتات', 'الفتات العائلى'],
  ),
  starters(menuNames: ['starters', 'مقبلات', 'المقبلات']);

  const HomeCategory({this.typeCodes = const [], this.menuNames = const []});

  /// Backend `vendor_types.code` values for the two broad groups.
  final List<String> typeCodes;

  /// Exact names for the same menu category in either supported language.
  /// Keep known catalogue variants together without matching unrelated items,
  /// e.g. "Pizza sandwiches" cannot make a vendor a Pizza result by itself.
  final List<String> menuNames;

  /// True when the vendor belongs to this category, even if currently closed.
  bool covers(Vendor vendor) {
    if (typeCodes.isNotEmpty) return typeCodes.contains(vendor.typeCode);
    final labels = {...vendor.categoriesEn, ...vendor.categoriesAr};
    final keys = labels.map((label) => searchNorm(label.trim())).toSet();
    return menuNames.any((name) => keys.contains(searchNorm(name)));
  }

  /// An entry only shows if at least one vendor is open or busy, preserving
  /// Home's existing rule that a category must have somewhere real to browse.
  static List<HomeCategory> tilesFor(List<Vendor> vendors) {
    final open = vendors.where((vendor) => !vendor.isClosed);
    return [
      for (final category in values)
        if (open.any(category.covers)) category,
    ];
  }
}
