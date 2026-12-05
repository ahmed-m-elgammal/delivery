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

  @override
  String riderOrderNumber(String number) {
    return 'الطلب $number';
  }

  @override
  String get riderStatusReady => 'جاهز للاستلام';

  @override
  String get riderStatusPickedUp => 'تم الاستلام';

  @override
  String get riderStatusOnTheWay => 'في الطريق';

  @override
  String get riderStatusOther => 'قيد التنفيذ';

  @override
  String get riderReadyJustNow => 'جاهز الآن';

  @override
  String riderReadyMinutes(String minutes) {
    return 'جاهز منذ $minutes د';
  }

  @override
  String riderReadyHours(String hours, String minutes) {
    return 'جاهز منذ $hours س $minutes د';
  }

  @override
  String get riderCashForBag => 'المبلغ النقدي لهذه الحقيبة';

  @override
  String riderAmountEgp(String amount) {
    return '$amount ج.م';
  }

  @override
  String get riderLoadError => 'تعذّر تحميل توصيلاتك.';

  @override
  String get riderRetry => 'حاول مرة أخرى';

  @override
  String get riderStaleNotice =>
      'تعذّر التحديث. قد تكون الأوقات المعروضة قديمة.';

  @override
  String get riderNotARiderTitle => 'هذا الحساب ليس حساب مندوب';

  @override
  String get riderNotARiderMessage =>
      'سجّل الخروج واستخدم حساب مندوب. إذا كنت ترى أن هذا خطأ فتواصل مع دعم ماركتك.';

  @override
  String get riderReadyUnknown => 'وقت الجاهزية غير معروف';

  @override
  String get riderNotARiderAction => 'تسجيل الخروج';

  @override
  String get riderSignedOutTitle => 'لقد سجّلت الخروج';

  @override
  String get riderSignedOutMessage => 'سجّل الدخول مرة أخرى لعرض توصيلاتك.';

  @override
  String get riderSignedOutAction => 'تسجيل الدخول';
}
