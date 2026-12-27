// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'Marketak';

  @override
  String get checkoutAddressLine => 'El Salam St, building 12, floor 3';

  @override
  String serviceAreaLine(String city, String governorate) {
    return '$city, $governorate';
  }

  @override
  String get checkoutNoAddress => 'No delivery address yet';

  @override
  String get legalRetry => 'Try again';

  @override
  String get splashHeadlineLead => 'Your ';

  @override
  String get splashHeadlineAccent => 'market,';

  @override
  String get splashHeadlineTail => 'at your door.';

  @override
  String get splashSubtitle => 'Food, groceries and more, in minutes';
}
