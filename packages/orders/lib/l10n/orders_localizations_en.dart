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

  @override
  String trackingTitle(String orderId) {
    return 'Order #$orderId';
  }

  @override
  String get helpLabel => 'Help';

  @override
  String get estimatedTimeLabel => 'Estimated time';

  @override
  String get stepPlaced => 'Placed';

  @override
  String get stepAccepted => 'Accepted';

  @override
  String get stepPreparing => 'Preparing';

  @override
  String get stepReady => 'Ready';

  @override
  String get stepPickedUp => 'Picked up';

  @override
  String get stepOnTheWay => 'On the way';

  @override
  String get stepDelivered => 'Delivered';

  @override
  String get nowLabel => 'now';

  @override
  String get itemsAndTotal => 'Items and total';

  @override
  String get cancelOrder => 'Cancel order';

  @override
  String get cancelUnavailable => 'Not available after the vendor accepts';

  @override
  String get needHelpWhatsApp => 'Need help? WhatsApp us';

  @override
  String partMeta(String itemCount, String total) {
    return '$itemCount items · $total';
  }
}
