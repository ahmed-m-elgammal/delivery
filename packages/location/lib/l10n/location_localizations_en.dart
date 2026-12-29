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
  String get mapFailedDetail => 'That\'s usually a connection problem.';

  @override
  String get mapRetry => 'Try again';

  @override
  String get mapLoading => 'Loading the map...';

  @override
  String get mapLoadingHint => 'This usually takes a few seconds.';

  @override
  String get mapOutsideCoverage => 'This area isn\'t on the map.';

  @override
  String get mapOutsideCoverageDetail =>
      'That\'s the map\'s own limit, not your connection.';
}
