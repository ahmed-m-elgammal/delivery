import 'package:material_ui/material_ui.dart';

/// The glyph a shop draws when it has no picture of its own, by vendor type.
///
/// One place, because the home card and the deals rail both draw it and two
/// copies would drift: the type codes are the backend's, and a widget that
/// knew them would be a widget deciding what a shop is (Ali's MVVM rule).
IconData vendorGlyph(String? typeCode) => switch (typeCode) {
  'restaurant' => Icons.restaurant_rounded,
  _ => Icons.storefront_rounded,
};
