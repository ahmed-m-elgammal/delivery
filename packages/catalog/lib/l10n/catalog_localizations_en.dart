// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'catalog_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class CatalogLocalizationsEn extends CatalogLocalizations {
  CatalogLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get deliverTo => 'Deliver to';

  @override
  String get searchHint => 'Search markets and products';

  @override
  String get categoriesTitle => 'Categories';

  @override
  String get vendorsTitle => 'Near you';

  @override
  String get promoTitle => '20% off your first order';

  @override
  String get promoSubtitle => 'Limited time offer';

  @override
  String etaMin(int min) {
    return '$min min';
  }

  @override
  String get deliveryFeeLabel => 'Delivery';

  @override
  String get freeDelivery => 'Free';

  @override
  String get currencyEgp => 'EGP';

  @override
  String get navHome => 'Home';

  @override
  String get navCart => 'Cart';

  @override
  String get navOrders => 'Orders';

  @override
  String get navProfile => 'Profile';

  @override
  String get comingSoon => 'Coming soon';

  @override
  String get loadError => 'Couldn\'t load. Please try again.';
}
