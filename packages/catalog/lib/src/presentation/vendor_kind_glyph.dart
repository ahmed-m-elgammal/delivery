import 'package:material_ui/material_ui.dart';

/// The glyph a kind draws wherever a vendor has no picture of its own: the
/// logo tile on the home card, the logo tile on the page that card opens, and
/// the cover band above it.
///
/// One function for the three, because they are one claim about the shop: a
/// pharmacy that drew a pharmacy on its card and a storefront on its own page
/// would be telling the customer two different things about the same shop
/// (0341). A kind this build has no glyph for draws the storefront every vendor
/// showed before uploads existed.
///
/// The kind itself is data (`vendor_types`); this is only how it is drawn.
///
/// This reads a vendor's own `type_code`, which is the table's code: all three
/// call sites pass `vendor.typeCode`, and `CatalogMapper.vendor` fills that
/// straight from the row. The browse row's card code is the mapped one -
/// `catalog_mapper.dart` renames `home_kitchen` to `home_food_made` for the
/// card - and that is a different switch on a different value. Home food is the
/// second kind that is not a shop, after pharmacy.
IconData vendorKindGlyph(String? typeCode) => switch (typeCode) {
  'restaurant' => Icons.restaurant_rounded,
  'pharmacy' => Icons.local_pharmacy_rounded,
  'home_kitchen' => Icons.soup_kitchen_rounded,
  _ => Icons.storefront_rounded,
};
