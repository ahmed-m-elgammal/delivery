import 'package:catalog/catalog.dart';
import 'package:catalog/src/data/catalog_mapper.dart';
import 'package:catalog/src/presentation/vendor_kind_glyph.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// A home kitchen as the app receives it: one row, mapped the way every row is.
///
/// The glyph is handed a vendor's own `typeCode`, so the test takes it from a
/// vendor rather than from a string chosen here. A literal would only restate
/// whichever code someone believed in when they wrote it, which is how this
/// switch was first written against `home_food_made` - the browse row's card
/// code, not the vendor's.
Vendor homeKitchen() => CatalogMapper.vendor({
  'vendor_id': 'v-home-kitchen',
  'type_code': 'home_kitchen',
  'name': {'en': 'Her Kitchen', 'ar': 'مطبخها'},
  'is_open': true,
});

void main() {
  test('a home kitchen draws its own glyph, not the shop fallback', () {
    final vendor = homeKitchen();
    expect(vendor.typeCode, 'home_kitchen');
    expect(vendorKindGlyph(vendor.typeCode), Icons.soup_kitchen_rounded);
    expect(vendorKindGlyph(vendor.typeCode), isNot(vendorKindGlyph(null)));
    expect(
      vendorKindGlyph(vendor.typeCode),
      isNot(vendorKindGlyph('restaurant')),
    );
  });

  // The other code, and the reason the first test exists: the browse row's card
  // is named `home_food_made` (catalog_mapper.dart renames the row's code for
  // it), and that card's badge and label are keyed on it. The glyph is not. A
  // case written against the card's code compiles, never matches a vendor, and
  // leaves the storefront exactly where it was.
  test('the browse row\'s card code is not what the glyph reads', () {
    expect(vendorKindGlyph('home_food_made'), vendorKindGlyph(null));
    expect(vendorKindGlyph('home_food_made'), isNot(Icons.soup_kitchen_rounded));
  });
}
