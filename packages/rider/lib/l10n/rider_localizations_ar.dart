// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'rider_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class RiderLocalizationsAr extends RiderLocalizations {
  RiderLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get riderHomeTitle => 'الطلبات';

  @override
  String get riderHomeEmptyTitle => 'مفيش طلبات عليك';

  @override
  String get riderHomeEmptyMessage => 'لما ماركتك تسندلك طلب، هيظهر هنا.';

  @override
  String get riderSignOut => 'تسجيل الخروج';

  @override
  String get riderCheckingAccount => 'بنتأكد من حسابك…';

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
  String riderAmountEgp(String amount) {
    return '$amount ج.م';
  }

  @override
  String get riderLoadError => 'معرفناش نحمّل طلباتك.';

  @override
  String get riderRetry => 'جرّب تاني';

  @override
  String get riderStaleNotice =>
      'معرفناش نحدّث. الأوقات اللي تحت ممكن تكون قديمة.';

  @override
  String get riderNotARiderTitle => 'الحساب ده مش حساب مندوب';

  @override
  String get riderNotARiderMessage =>
      'سجّل الخروج وادخل بحساب مندوب. لو ده غلط، كلّم دعم ماركتك.';

  @override
  String get riderReadyUnknown => 'مش عارفين وقت الجاهزية';

  @override
  String get riderNotARiderAction => 'تسجيل الخروج';

  @override
  String get riderSignedOutTitle => 'إنت مسجّل خروج';

  @override
  String get riderSignedOutMessage => 'سجّل الدخول تاني عشان تشوف طلباتك.';

  @override
  String get riderSignedOutAction => 'تسجيل الدخول';

  @override
  String get riderVendorSection => 'استلم من';

  @override
  String get riderCustomerSection => 'سلّم لـ';

  @override
  String get riderItemsSection => 'الأصناف';

  @override
  String get riderCallCustomer => 'اتصل بالعميل';

  @override
  String get riderCallBranch => 'اتصل بالفرع';

  @override
  String riderItemLine(String quantity, String name) {
    return '$quantity × $name';
  }

  @override
  String get riderCashToCollect => 'الكاش اللي هتحصله';

  @override
  String riderDeliveryFee(String amount) {
    return 'رسوم التوصيل $amount';
  }

  @override
  String get riderDeliveryFeeNote => 'تتحصّل مرة واحدة للطلب.';

  @override
  String get riderDeliveryFeeCollected => 'اتحصّلت خلاص على الطلب ده.';

  @override
  String get riderActionPickedUp => 'استلمت من الفرع';

  @override
  String get riderActionOnTheWay => 'أنا في الطريق';

  @override
  String get riderActionDelivered => 'سلّمت الطلب';

  @override
  String get riderDeliveredConfirmTitle => 'سلّمت الطلب؟';

  @override
  String riderDeliveredConfirmBody(String amount) {
    return 'متأكد إنك سلّمت الطلب وخدت $amount؟ مش هينفع ترجع في الخطوة دي.';
  }

  @override
  String get riderConfirm => 'تأكيد';

  @override
  String get riderCancel => 'إلغاء';

  @override
  String get riderStepWrong => 'الطلب ده اتغيّر خلاص. ارجع حدّث القائمة.';

  @override
  String get riderStepNotYours => 'الطلب ده مش عليك خلاص.';

  @override
  String get riderStepFailed => 'معرفناش نحفظ الخطوة دي. جرّب تاني.';

  @override
  String riderFoodLine(Object amount) {
    return 'الأكل $amount';
  }
}
