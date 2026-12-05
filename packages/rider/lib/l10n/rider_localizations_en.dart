// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'rider_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class RiderLocalizationsEn extends RiderLocalizations {
  RiderLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get riderHomeTitle => 'Orders';

  @override
  String get riderHomeEmptyTitle => 'No deliveries assigned';

  @override
  String get riderHomeEmptyMessage =>
      'When Marketak assigns you an order it shows up here.';

  @override
  String get riderSignOut => 'Sign out';

  @override
  String get riderCheckingAccount => 'Checking your account';

  @override
  String riderOrderNumber(String number) {
    return 'Order $number';
  }

  @override
  String get riderStatusReady => 'Ready for pickup';

  @override
  String get riderStatusPickedUp => 'Picked up';

  @override
  String get riderStatusOnTheWay => 'On the way';

  @override
  String get riderStatusOther => 'In progress';

  @override
  String get riderReadyJustNow => 'Ready just now';

  @override
  String riderReadyMinutes(String minutes) {
    return 'Ready $minutes min ago';
  }

  @override
  String riderReadyHours(String hours, String minutes) {
    return 'Ready $hours h $minutes min ago';
  }

  @override
  String riderAmountEgp(String amount) {
    return '$amount EGP';
  }

  @override
  String get riderLoadError => 'We couldn\'t load your deliveries.';

  @override
  String get riderRetry => 'Try again';

  @override
  String get riderStaleNotice =>
      'Can\'t refresh. The times shown may be out of date.';

  @override
  String get riderNotARiderTitle => 'This account isn\'t a rider';

  @override
  String get riderNotARiderMessage =>
      'Sign out and use a rider account. If you think this is a mistake, contact Marketak support.';

  @override
  String get riderReadyUnknown => 'Ready time unknown';

  @override
  String get riderNotARiderAction => 'Sign out';

  @override
  String get riderSignedOutTitle => 'You\'re signed out';

  @override
  String get riderSignedOutMessage => 'Sign in again to see your deliveries.';

  @override
  String get riderSignedOutAction => 'Sign in';

  @override
  String get riderVendorSection => 'Pick up from';

  @override
  String get riderCustomerSection => 'Deliver to';

  @override
  String get riderItemsSection => 'Items';

  @override
  String get riderCallCustomer => 'Call customer';

  @override
  String get riderCallBranch => 'Call branch';

  @override
  String riderItemLine(String quantity, String name) {
    return '$quantity × $name';
  }

  @override
  String get riderCashToCollect => 'Cash to collect';

  @override
  String riderDeliveryFee(String amount) {
    return 'Delivery fee $amount';
  }

  @override
  String get riderDeliveryFeeNote => 'Charged once for the order.';

  @override
  String get riderDeliveryFeeCollected => 'Already collected on this order.';

  @override
  String get riderActionPickedUp => 'Mark as picked up';

  @override
  String get riderActionOnTheWay => 'Mark as on the way';

  @override
  String get riderActionDelivered => 'Mark as delivered';

  @override
  String get riderDeliveredConfirmTitle => 'Delivered?';

  @override
  String riderDeliveredConfirmBody(String amount) {
    return 'Confirm only after you handed over the order and collected $amount for this bag. This can\'t be undone.';
  }

  @override
  String get riderConfirm => 'Confirm';

  @override
  String get riderCancel => 'Cancel';

  @override
  String get riderStepWrong =>
      'This order was already moved on. Go back to refresh your list.';

  @override
  String get riderStepNotYours => 'This order is no longer assigned to you.';

  @override
  String get riderStepFailed => 'Couldn\'t save that step. Try again.';

  @override
  String riderFoodLine(Object amount) {
    return 'Food $amount';
  }
}
