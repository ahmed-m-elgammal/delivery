// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appName => 'ماركتك';

  @override
  String get checkoutAddressLine => 'شارع السلام، عمارة 12، الدور 3';

  @override
  String serviceAreaLine(String city, String governorate) {
    return '$city، $governorate';
  }

  @override
  String get checkoutNoAddress => 'لا يوجد عنوان توصيل بعد';

  @override
  String get legalRetry => 'حاول مرة أخرى';

  @override
  String get splashHeadlineLead => '';

  @override
  String get splashHeadlineAccent => 'ماركتك';

  @override
  String get splashHeadlineTail => 'عند بابك';

  @override
  String get splashSubtitle => 'أكل، بقالة وأكثر، في دقائق';
}
