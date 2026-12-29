// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'location_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class LocationLocalizationsAr extends LocationLocalizations {
  LocationLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get mapAttribution => '© مساهمو ⁨OpenStreetMap⁩';

  @override
  String get mapFailed => 'الخريطة ما اتحمّلتش.';

  @override
  String get mapFailedDetail => 'غالبًا المشكلة في الاتصال.';

  @override
  String get mapRetry => 'جرّب تاني';

  @override
  String get mapLoading => 'بنحمّل الخريطة...';

  @override
  String get mapLoadingHint => 'ممكن ياخد كام ثانية.';

  @override
  String get mapOutsideCoverage => 'المنطقة دي مش على الخريطة.';

  @override
  String get mapOutsideCoverageDetail =>
      'ده حدّ الخريطة نفسها، مش مشكلة في الاتصال.';
}
