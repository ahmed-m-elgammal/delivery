// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'rider_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class RiderLocalizationsEn extends RiderLocalizations {
  RiderLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get riderHomeTitle => 'My deliveries';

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
  String get riderCashForBag => 'Cash for this bag';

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
}
