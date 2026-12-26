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
IconData vendorKindGlyph(String? typeCode) => switch (typeCode) {
  'restaurant' => Icons.restaurant_rounded,
  'pharmacy' => Icons.local_pharmacy_rounded,
  _ => Icons.storefront_rounded,
};
