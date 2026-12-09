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
  String get mapFailed => 'تعذّر تحميل الخريطة.';

  @override
  String get mapFailedDetail => 'غالبًا السبب في الاتصال.';

  @override
  String get mapRetry => 'إعادة المحاولة';

  @override
  String get mapLoading => 'جارٍ تحميل الخريطة...';

  @override
  String get mapLoadingHint => 'قد يستغرق هذا بضع ثوانٍ.';
}
