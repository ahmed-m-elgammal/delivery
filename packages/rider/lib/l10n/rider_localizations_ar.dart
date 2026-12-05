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
  String get riderActionDelivered => 'تم التسليم';

  @override
  String get riderDeliveredConfirmTitle => 'تم التسليم؟';

  @override
  String riderDeliveredConfirmBody(String amount) {
    return 'أكّد فقط بعد تسليم الطلب وتحصيل $amount عن هذه الحقيبة. لا يمكن التراجع عن هذه الخطوة.';
  }

  @override
  String get riderConfirm => 'تأكيد';

  @override
  String get riderCancel => 'إلغاء';

  @override
  String get riderStepWrong =>
      'تم تحديث هذا الطلب بالفعل. ارجع لتحديث القائمة.';

  @override
  String get riderStepNotYours => 'لم يعد هذا الطلب مسندًا إليك.';

  @override
  String get riderStepFailed => 'تعذّر حفظ هذه الخطوة. حاول مرة أخرى.';

  @override
  String riderFoodLine(Object amount) {
    return 'الأكل $amount';
  }
}
