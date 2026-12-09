// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'location_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class LocationLocalizationsEn extends LocationLocalizations {
  LocationLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get mapAttribution => '© OpenStreetMap contributors';

  @override
  String get mapFailed => 'The map didn\'t load.';

  @override
  String get mapRetry => 'Try again';
}
