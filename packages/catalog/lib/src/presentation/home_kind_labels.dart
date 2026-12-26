import '../domain/vendor_kind.dart';
import '../../l10n/catalog_localizations.dart';

/// The words a kind card shows: its label and, for the two kinds that carry
/// one, a short subtitle.
///
/// This is the one place in the view that knows a kind's words by its code.
/// The app names a kind in three places and each one is a single function: the
/// words here, the placeholder glyph in `vendorKindGlyph`, and the notice a
/// pharmacy's page carries through `Vendor.isPharmacy`. The widget draws
/// whatever strings it is handed, and the mapper stays the only thing that
/// decides which kinds exist. A code this build has no copy for reads the name
/// its own `vendor_types` row carries, which is why a new kind needs no code
/// change to be readable.
class HomeKindLabels {
  const HomeKindLabels._();

  /// The card's label: the kind's own localized name for the kinds home names
  /// itself, otherwise the name the backend sent.
  static String label(
    CatalogLocalizations l10n,
    VendorKind kind,
    String language,
  ) => switch (kind.code) {
    'restaurant' => l10n.kindRestaurants,
    'market' => l10n.kindMarket,
    'pharmacy' => l10n.kindPharmacy,
    'home_food_made' => l10n.kindHomeFoodMade,
    _ => kind.name(language),
  };

  /// The card's subtitle, or null for a kind that shows only its name.
  static String? subtitle(CatalogLocalizations l10n, VendorKind kind) =>
      switch (kind.code) {
        'restaurant' => l10n.kindRestaurantsSubtitle,
        'market' => l10n.kindMarketSubtitle,
        // a pharmacy says what it sells, which is the whole point of the kind:
        // health products, and no medicine (0341)
        'pharmacy' => l10n.kindPharmacySubtitle,
        _ => null,
      };
}
