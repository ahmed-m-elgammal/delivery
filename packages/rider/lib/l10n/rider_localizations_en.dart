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
}
