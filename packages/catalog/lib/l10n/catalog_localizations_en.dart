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
  String get searchHint => 'Search vendors or products';

  @override
  String activeOrderTitle(String orderId, String status) {
    return 'Order #$orderId · $status';
  }

  @override
  String activeOrderMeta(int vendorCount, int itemCount, String payment) {
    return '$vendorCount vendors · $itemCount items · $payment';
  }

  @override
  String get track => 'Track';

  @override
  String get lastOrderTitle => 'Your last order';

  @override
  String lastOrderMeta(
    String vendor,
    int itemCount,
    String total,
    String currency,
  ) {
    return '$vendor · $itemCount items · $total $currency';
  }

  @override
  String lastOrderDelivered(String date) {
    return 'Delivered $date';
  }

  @override
  String get openNowTitle => 'Open now near you';

  @override
  String get seeAll => 'See all';

  @override
  String vendorMeta(String type, String etaRange, String fee) {
    return '$type · $etaRange min · $fee';
  }

  @override
  String get statusOpen => 'Open';

  @override
  String get statusBusy => 'Busy';

  @override
  String get statusClosed => 'Closed';

  @override
  String get currencyEgp => 'EGP';

  @override
  String get navHome => 'Home';

  @override
  String get navOrders => 'Orders';

  @override
  String get navProfile => 'Profile';

  @override
  String get comingSoon => 'Coming soon';

  @override
  String get loadError => 'Couldn\'t load. Please try again.';

  @override
  String get ordersTitle => 'Orders';

  @override
  String get filterAll => 'All';

  @override
  String get filterActive => 'Active';

  @override
  String get filterDelivered => 'Delivered';

  @override
  String get pastOrdersTitle => 'PAST ORDERS';

  @override
  String pastOrderMeta(
    String date,
    int itemCount,
    String total,
    String currency,
  ) {
    return '$date · $itemCount items · $total $currency';
  }

  @override
  String get orderAgain => 'Order again';
}
