// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'orders_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class OrdersLocalizationsEn extends OrdersLocalizations {
  OrdersLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String headlineBagNote(String vendor) {
    return 'About your $vendor bag';
  }

  @override
  String activeOrderTitle(String orderId, String status) {
    return 'Order #$orderId · $status';
  }

  @override
  String activeOrderMeta(String vendors, String items, String payment) {
    return '$vendors · $items · $payment';
  }

  @override
  String get track => 'Track';

  @override
  String get lastOrderTitle => 'Your last order';

  @override
  String lastOrderMeta(
    String vendor,
    String items,
    String total,
    String currency,
  ) {
    return '$vendor · $items · $total $currency';
  }

  @override
  String lastOrderDelivered(String date) {
    return 'Delivered $date';
  }

  @override
  String get currencyEgp => 'EGP';

  @override
  String get loadError => 'Your orders aren\'t showing right now. Try again.';

  @override
  String get offlineError => 'You\'re offline. Check your connection.';

  @override
  String get retry => 'Try again';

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
  String activeOrderBagsArrived(String done, String total) {
    return '$done of $total bags arrived';
  }

  @override
  String pastOrderMeta(
    String date,
    String items,
    String total,
    String currency,
  ) {
    return '$date · $items · $total $currency';
  }

  @override
  String pastOrderMetaWithVendors(
    String date,
    String vendors,
    String items,
    String total,
    String currency,
  ) {
    return '$date · $vendors · $items · $total $currency';
  }

  @override
  String get orderAgain => 'Order again';

  @override
  String get orderAgainUnavailable => 'This order can\'t be reordered.';

  @override
  String get emptyOrdersTitle => 'No orders yet';

  @override
  String get emptyOrdersMessage => 'Your orders will show up here';

  @override
  String get filteredEmptyTitle => 'No matching orders';

  @override
  String get filteredEmptyMessage => 'Try a different filter.';

  @override
  String get filteredEmptyAction => 'Show all orders';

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
  String get orderNoteLabel => 'Your note';

  @override
  String scheduledFor(String time) {
    return 'For $time';
  }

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
  String get stepReadyForPickup => 'Ready for pickup';

  @override
  String get stepCollected => 'Collected';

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
  String get cancelUnavailable =>
      'The shop has your order. To cancel, message us.';

  @override
  String get cancelUnavailableOnItsWay =>
      'The order is on its way. To cancel, message us.';

  @override
  String get cancelFreeUntilAccepted => 'Cancel free until the shop accepts';

  @override
  String get supportCall => 'Call us';

  @override
  String get supportWhatsApp => 'WhatsApp us';

  @override
  String partMeta(String items, String total) {
    return '$items · $total';
  }

  @override
  String vendorCountLabel(int count, String countText) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countText shops',
      one: '$countText shop',
    );
    return '$_temp0';
  }

  @override
  String itemCountLabel(int count, String countText) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countText items',
      one: '$countText item',
    );
    return '$_temp0';
  }

  @override
  String get stepCancelled => 'Cancelled';

  @override
  String get stepRejected => 'Not accepted by the shop';

  @override
  String get cancelConfirmTitle => 'Cancel this order?';

  @override
  String get cancelConfirmBody =>
      'The whole order is cancelled, for every shop.';

  @override
  String get cancelConfirmYes => 'Cancel order';

  @override
  String get cancelConfirmNo => 'Keep order';

  @override
  String get cancelFailed =>
      'We can\'t tell yet whether that went through. Open the order again to see where it stands before you assume it\'s cancelled.';

  @override
  String helpWhatsAppMessage(String orderId) {
    return 'Hi, I need help with order #$orderId';
  }

  @override
  String get trackingEmptyTitle => 'No live order';

  @override
  String get trackingEmptyMessage => 'Your live order shows up here';

  @override
  String get trackingEmptyAction => 'Back';

  @override
  String get stepRefused => 'Refused';

  @override
  String get refusalReasonWrongItem => 'Wrong item';

  @override
  String get refusalReasonMissingItem => 'An item was missing';

  @override
  String get refusalReasonDamaged => 'The food was damaged';

  @override
  String get refusalReasonColdOrNotAsDescribed => 'Cold, or not as described';

  @override
  String get refusalReasonLatePastPromise => 'Late past the promised time';

  @override
  String get refusalReasonChangedMind => 'You changed your mind';

  @override
  String get refusalReasonNoAnswer => 'No answer at the door';

  @override
  String get refusalReasonWrongAddress => 'Wrong address';

  @override
  String get refusalReasonRiderNeverArrived => 'The rider never arrived';

  @override
  String partRefusedReason(String reason) {
    return 'Refused: $reason';
  }

  @override
  String get partRefusedNoCharge => 'You were not charged for this part.';

  @override
  String partRefusedCharged(String amount) {
    return 'You were charged $amount for this part.';
  }

  @override
  String get cashAtTheDoorTitle => 'Cash at the door';

  @override
  String get cashItemsLabel => 'Items';

  @override
  String get cashDeliveryLabel => 'Delivery';

  @override
  String get cashDiscountLabel => 'Discount';

  @override
  String get cashPayingWith => 'Paying with';

  @override
  String get cashExact => 'Exact';

  @override
  String get cashCheckBag =>
      'Check the bag before you pay. If something\'s missing or wrong, refuse it and don\'t pay for it.';

  @override
  String cashHaveAmount(String amount) {
    return 'Have $amount ready.';
  }

  @override
  String get cashAtBranchTitle => 'Cash at the branch';

  @override
  String get cashPayAtBranch => 'Pay when you collect your order';

  @override
  String trackingShopRefusedOne(String shop) {
    return '$shop didn\'t accept. That part is off your order.';
  }

  @override
  String trackingShopRefusedMany(String shops) {
    return '$shops didn\'t accept. Those parts are off your order.';
  }

  @override
  String trackingNotComingOne(String shop) {
    return '$shop isn\'t coming.';
  }

  @override
  String trackingNotComingMany(String shops) {
    return '$shops aren\'t coming.';
  }

  @override
  String trackingYouRefused(String shops) {
    return 'You refused delivery from $shops.';
  }

  @override
  String get listSeparator => ', ';

  @override
  String get listAndLast => ' and ';
}
