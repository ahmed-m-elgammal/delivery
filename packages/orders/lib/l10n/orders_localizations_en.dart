// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'orders_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class OrdersLocalizationsEn extends OrdersLocalizations {
  OrdersLocalizationsEn([String locale = 'en']) : super(locale);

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
  String get currencyEgp => 'EGP';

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
  String get emptyOrdersTitle => 'No orders yet';

  @override
  String get emptyOrdersMessage => 'Your orders will show up here';

  @override
  String get emptyOrdersAction => 'Make your first order';

  @override
  String moneyAmount(String amount, String currency) {
    return '$amount $currency';
  }

  @override
  String get guestOrdersTitle => 'Sign in to see your orders';

  @override
  String get guestOrdersMessage => 'Your active and past orders live here';

  @override
  String get signIn => 'Sign in';

  @override
  String get orderStatusPreparing => 'Preparing';

  @override
  String get orderStatusOnTheWay => 'On the way';

  @override
  String get orderStatusDelivered => 'Delivered';

  @override
  String get paymentCashOnDelivery => 'cash on delivery';
}
