import '../domain/vendor_kind.dart';
import '../../l10n/catalog_localizations.dart';

/// The words a kind card shows: its label and, for the two kinds that carry
/// one, a short subtitle.
///
/// This is the one place in the view that knows a kind by its code. The widget
/// draws whatever strings it is handed, and the mapper stays the only thing
/// that decides which kinds exist. A code this build has no copy for reads the
/// name its own `vendor_types` row carries, which is why a new kind needs no
/// code change to be readable.
class HomeKindLabels {
  const HomeKindLabels._();

  /// The card's label: the kind's own localized name for the kinds home names
  /// itself, otherwise the name the backend sent.
  static String label(
    CatalogLocalizations l10n,
    VendorKind kind,
    String language,
  ) => switch (badgeCode(kind)) {
    'restaurant' => l10n.kindRestaurants,
    'market' => l10n.kindMarket,
    'pharmacy' => l10n.kindPharmacy,
    'home_food_made' => l10n.kindHomeFoodMade,
    _ => kind.name(language),
  };

  /// The code whose art and copy this kind wears.
  ///
  /// `home_kitchen` is the code docs/plan-mart-and-home-kitchen-v1.md gives the
  /// home-kitchen kind, and the shipped code is `home_food_made`. A row
  /// inserted under either name gets the same label, the same subtitle and the
  /// same badge, instead of the alias landing on a neutral disc with no words.
  static String badgeCode(VendorKind kind) =>
      kind.code == 'home_kitchen' ? 'home_food_made' : kind.code;

  /// The card's subtitle, or null for a kind that shows only its name.
  static String? subtitle(CatalogLocalizations l10n, VendorKind kind) =>
      switch (badgeCode(kind)) {
        'restaurant' => l10n.kindRestaurantsSubtitle,
        'market' => l10n.kindMarketSubtitle,
        _ => null,
      };
}
