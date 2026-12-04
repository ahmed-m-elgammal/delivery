// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'cart_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class CartLocalizationsAr extends CartLocalizations {
  CartLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get checkoutTitle => 'السلة';

  @override
  String get deliverTo => 'التوصيل إلى';

  @override
  String get changeAddress => 'تغيير';

  @override
  String get addMoreItems => 'أضف منتجات تانية';

  @override
  String get itemsLabel => 'المنتجات';

  @override
  String get deliveryLabel => 'التوصيل';

  @override
  String get discountLabel => 'الخصم';

  @override
  String get totalLabel => 'الإجمالي';

  @override
  String get promoCodeHint => 'كود الخصم';

  @override
  String get applyPromo => 'طبّق';

  @override
  String get invalidPromo => 'الكود ده مش شغال. اتأكد منه وجرب تاني.';

  @override
  String get removePromo => 'شيل';

  @override
  String get cashOnDelivery => 'الدفع عند الاستلام';

  @override
  String get payTheRider => 'ادفع للطيار لما يوصل';

  @override
  String get freeCancelNote =>
      'إلغاء مجاني خلال 5 دقايق، أو لحد ما المحل يقبل.';

  @override
  String placeOrder(String total) {
    return 'أكّد الطلب · $total';
  }

  @override
  String get orderPlacedTitle => 'تم إرسال طلبك!';

  @override
  String orderPlacedMessage(String orderNumber) {
    return 'المحل هيأكد طلبك قريب. رقم الطلب: $orderNumber.';
  }

  @override
  String get orderPlacedTrack => 'تتبّع طلبك';

  @override
  String get orderPlaceFailed => 'حصلت مشكلة وإحنا بنبعت طلبك. حاول تاني.';

  @override
  String get orderErrorVendorBusy =>
      'المحل مشغول دلوقتي، فالطلب ما اتبعتش. جرّب تاني بعد شوية.';

  @override
  String get cashOnlyNote => 'كاش بس. مفيش كارت ولا دفع أونلاين.';

  @override
  String get needHelpWhatsApp => 'محتاج مساعدة؟ كلمنا واتساب';

  @override
  String get emptyCartTitle => 'سلتك فاضية';

  @override
  String get emptyCartMessage => 'اتفرج على المحلات اللي حواليك وضيف للسلة.';

  @override
  String get browseVendors => 'اتفرج على المحلات';

  @override
  String get mapPlaceholder => 'الخريطة · علامة العنوان';

  @override
  String get currencyEgp => 'ج.م';

  @override
  String moneyAmount(String amount, String currency) {
    return '$amount $currency';
  }

  @override
  String get specialRequestLabel => 'طلب خاص (اختياري)';

  @override
  String get specialRequestHint => 'من غير شطة، عيش زيادة، كلمّني لما توصل';

  @override
  String get addressTitle => 'عنوان التوصيل';

  @override
  String get addressLineLabel => 'العنوان';

  @override
  String get addressPhoneLabel => 'رقم الموبايل';

  @override
  String get addressLabelOptional => 'اسم العنوان (اختياري)';

  @override
  String get useMyLocation => 'استخدم موقعي الحالي';

  @override
  String get locationFound => 'تم تحديد موقعك';

  @override
  String get locationUnavailable =>
      'مقدرناش نحدد موقعك. اتأكد إن خدمة الموقع مفتوحة واسمح للتطبيق يستخدمها.';

  @override
  String get addressSave => 'احفظ العنوان';

  @override
  String get addressSaving => 'بيتحفظ...';

  @override
  String get addressSaveFailed => 'العنوان ما اتحفظش. جرب تاني.';

  @override
  String get addressErrorInvalidLine => 'اكتب العنوان.';

  @override
  String get addressErrorInvalidPhone => 'اكتب رقم يقدر المندوب يتصل بيه.';

  @override
  String get addressErrorInvalidLocation => 'الموقع ده مش صالح. جرب تاني.';

  @override
  String get addressErrorLabelTooLong => 'الاسم ده طويل.';

  @override
  String get addressNeedOne => 'ضيف عنوان توصيل علشان تقدر تطلب.';

  @override
  String get addressAdded => 'العنوان اتحفظ';

  @override
  String get addressAddTitle => 'أضف عنوان توصيل';

  @override
  String get addressDefaultLabel => 'عنواني';

  @override
  String get profileTitle => 'كمّل بياناتك';

  @override
  String get profileNameLabel => 'اسمك';

  @override
  String get profileSave => 'احفظ وكمّل';

  @override
  String get profileSaveFailed => 'ما اتحفظش. جرّب تاني.';

  @override
  String get addressLocationHint =>
      'الطيار بيوصل على موقعك الحالي، فاكتب العنوان وبعدها اضغط «استخدم موقعي الحالي».';

  @override
  String get profileNeedsName => 'اكتب اسمك عشان تكمّل.';

  @override
  String get profileNeedsPhone => 'اكتب رقم موبايلك عشان تكمّل.';

  @override
  String get profileNeedsAddress => 'اكتب العنوان عشان تكمّل.';

  @override
  String get profileNeedsLocation => 'حدد موقعك الحالي عشان تكمّل.';

  @override
  String promoDiscountLine(String amount) {
    return 'خصم $amount ج.م على طلبك';
  }

  @override
  String get fulfilmentDelivery => 'توصيل';

  @override
  String get fulfilmentPickup => 'استلام';

  @override
  String get pickupPointLabel => 'الاستلام من';

  @override
  String get pickupBlockedOneVendor =>
      'الاستلام من فرع واحد بس، وسلتك فيها أكتر من فرع.';

  @override
  String get pickupBlockedNoBranch => 'الفرع ده لسه مالوش عنوان للاستلام.';

  @override
  String get cashAtBranch => 'كاش في الفرع';

  @override
  String get payAtBranch => 'ادفع لما تستلم من الفرع';

  @override
  String reorderSkipped(int count) {
    return 'بعض الأصناف لم تعد متاحة. تم استبعاد $count من الأصناف.';
  }

  @override
  String get reorderNothing => 'لا توجد أي من هذه الأصناف متاحة الآن.';
}
