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
  String activeOrderMeta(String vendorCount, String itemCount, String payment) {
    return '$vendorCount vendors · $itemCount items · $payment';
  }

  @override
  String get track => 'Track';

  @override
  String get lastOrderTitle => 'Your last order';

  @override
  String lastOrderMeta(
    String vendor,
    String itemCount,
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
    String itemCount,
    String total,
    String currency,
  ) {
    return '$date · $itemCount items · $total $currency';
  }

  @override
  String get orderAgain => 'Order again';

  @override
  String get call => 'Call';

  @override
  String get whatsapp => 'WhatsApp';

  @override
  String vendorPageMeta(String etaRange, String fee, String currency) {
    return '$etaRange min · Delivery $fee $currency';
  }

  @override
  String vendorCardEta(Object etaRange) {
    return '$etaRange min';
  }

  @override
  String vendorCardFee(Object fee, Object currency) {
    return 'Delivery $fee $currency';
  }

  @override
  String vendorFeeValue(Object fee, Object currency) {
    return '$fee $currency';
  }

  @override
  String get vendorFeeCaption => 'Delivery fee';

  @override
  String get vendorTimeCaption => 'Delivery time';

  @override
  String get vendorFleetVendor => 'Delivered by the vendor\'s riders';

  @override
  String get vendorFleetMarketak => 'Delivered by Marketak riders';

  @override
  String vendorAddressLine(String address, String phone) {
    return '$address · $phone';
  }

  @override
  String get menuAll => 'All';

  @override
  String get soldOut => 'Sold out';

  @override
  String cartBarLabel(String count, String total, String currency) {
    return '$count items · $total $currency';
  }

  @override
  String get viewCart => 'View cart';

  @override
  String get emptyOrdersTitle => 'No orders yet';

  @override
  String get emptyOrdersMessage => 'Your orders will show up here';

  @override
  String get emptyOrdersAction => 'Make your first order';

  @override
  String get emptySectionTitle => 'Nothing in this section yet';

  @override
  String get emptySectionAction => 'Browse the whole menu';

  @override
  String moneyAmount(String amount, String currency) {
    return '$amount $currency';
  }
}
