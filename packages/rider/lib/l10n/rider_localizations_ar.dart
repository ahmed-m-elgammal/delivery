// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'rider_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class RiderLocalizationsAr extends RiderLocalizations {
  RiderLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get riderHomeTitle => 'توصيلاتي';

  @override
  String get riderHomeEmptyTitle => 'لا توجد توصيلات مسندة إليك';

  @override
  String get riderHomeEmptyMessage => 'عندما تسند إليك ماركتك طلبًا سيظهر هنا.';

  @override
  String get riderSignOut => 'تسجيل الخروج';

  @override
  String get riderCheckingAccount => 'جارٍ التحقق من حسابك';
}
