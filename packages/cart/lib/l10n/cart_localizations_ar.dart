// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'cart_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class CartLocalizationsAr extends CartLocalizations {
  CartLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get checkoutTitle => 'إتمام الطلب';

  @override
  String get stepCart => 'السلة';

  @override
  String get stepAddress => 'العنوان';

  @override
  String get stepPayment => 'الدفع';

  @override
  String get stepContinue => 'كمّل';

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
  String get invalidPromo => 'الكود ده مش شغال. اتأكد منه وجرّب تاني.';

  @override
  String get removePromo => 'شيل';

  @override
  String get cashOnDelivery => 'الدفع عند الاستلام';

  @override
  String get payTheRider => 'ادفع للطيار لما يوصل';

  @override
  String placeOrder(String total) {
    return 'أكّد الطلب · $total';
  }

  @override
  String get orderPlacedTitle => 'تم إرسال طلبك!';

  @override
  String orderPlacedMessage(String orderNumber) {
    return 'المحل هيتأكد من طلبك بعد شوية. رقم طلبك $orderNumber. لسه بنحسب الإجمالي.';
  }

  @override
  String orderPlacedMessageWithTotal(String orderNumber, String total) {
    return 'المحل هيتأكد من طلبك بعد شوية. رقم طلبك $orderNumber. هتدفع $total كاش.';
  }

  @override
  String get orderPlacedTotalChanged =>
      'ده مختلف شوية عن الإجمالي اللي شفته. ده اللي هتدفعه.';

  @override
  String get orderPlacedTrack => 'تتبّع طلبك';

  @override
  String get orderPlaceFailed => 'طلبك ما اتبعتش. جرّب تاني.';

  @override
  String get orderErrorVendorBusy =>
      'المحل مشغول دلوقتي، فطلبك ما اتبعتش. جرّب تاني بعد كام دقيقة.';

  @override
  String get orderErrorVendorClosed =>
      'المحل قافل دلوقتي، فطلبك ما اتبعتش. جرّب تاني لما يفتح.';

  @override
  String get orderErrorVendorUnavailable =>
      'المحل مش بياخد طلبات دلوقتي. سلتك لسه زي ما هي.';

  @override
  String get orderErrorItemUnavailable =>
      'صنف من اللي اخترته مش متاح دلوقتي. شلناه من سلتك، فبص على الأصناف واطلب تاني.';

  @override
  String get orderErrorItemNotFound =>
      'صنف من اللي اخترته بقى مش في المنيو. شلناه من سلتك، فبص على الأصناف واطلب تاني.';

  @override
  String get orderErrorWeightItem =>
      'الصنف ده بيتوزن، فمش بينفع يبقى في الطلب. شيله عشان تقدر تطلب.';

  @override
  String get orderErrorOutstandingDebt =>
      'عليك مبلغ لسه متدفعش، فالطلب مش هينفع يتبعت دلوقتي. كلّمنا وهنظبطه.';

  @override
  String get orderErrorBlocked =>
      'الحساب ده مش بيقدر يطلب دلوقتي. كلّم الدعم وإحنا نظبطها.';

  @override
  String get orderErrorTooManyVendors =>
      'السلة بتاخد كام محل بس. شيل محل واطلب الباقي، وبعدها اطلب منه لوحده.';

  @override
  String orderErrorTotalMoved(String total) {
    return 'الإجمالي بقى $total، فمفيش طلب اتسجل. شوفه واقبل تاني.';
  }

  @override
  String get orderErrorSlotFull => 'الوقت ده اتاخد. اختار وقت تاني.';

  @override
  String get orderErrorDayFull => 'اليوم ده كامل. جرّب يوم تاني.';

  @override
  String get scheduleTitle => 'متى؟';

  @override
  String get scheduleNow => 'في أقرب وقت';

  @override
  String get scheduleChecking => 'بنجيب الأوقات المتاحة عند المحل...';

  @override
  String get scheduleUnavailable =>
      'المحل مش بياخد طلبات مجدولة دلوقتي. تقدر تطلب للوقت الحالي، أو تجرب تاني بعد شوية.';

  @override
  String get scheduleTimeGone =>
      'الوقت ده بقى مش متاح، فاخترنا أقرب وقت. تقدر تغيّره من تحت.';

  @override
  String get scheduleTapGone =>
      'الوقت ده عدّى. دي الأوقات اللي المحل لسه بياخدها دلوقتي.';

  @override
  String get scheduleRestoredGone =>
      'الوقت اللي اخترته للطلب ده عدّى، فبقى في أقرب وقت. تقدر تختار وقت تاني.';

  @override
  String get scheduleEarlier => 'أبكر';

  @override
  String get scheduleLater => 'أحدث';

  @override
  String scheduleBy(String time) {
    return 'الساعة $time';
  }

  @override
  String scheduleInMinutes(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: 'بعد $minutes دقيقة',
      many: 'بعد $minutes دقيقة',
      few: 'بعد $minutes دقايق',
      two: 'بعد دقيقتين',
      one: 'بعد دقيقة',
    );
    return '$_temp0';
  }

  @override
  String get scheduleInHalfHour => 'بعد نص ساعة';

  @override
  String scheduleInHours(int hours) {
    String _temp0 = intl.Intl.pluralLogic(
      hours,
      locale: localeName,
      other: 'بعد $hours ساعة',
      many: 'بعد $hours ساعة',
      few: 'بعد $hours ساعات',
      two: 'بعد ساعتين',
      one: 'بعد ساعة',
    );
    return '$_temp0';
  }

  @override
  String scheduleInDays(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'بعد $days يوم',
      many: 'بعد $days يوم',
      few: 'بعد $days أيام',
      two: 'بعد يومين',
      one: 'بعد يوم',
    );
    return '$_temp0';
  }

  @override
  String deliverToScheduledAt(String time) {
    return 'مجدول $time النهاردة';
  }

  @override
  String get orderErrorOneHomeKitchen =>
      'الأكل البيتي بيجي لوحده. شيل المحل التاني، أو اطلب منه لوحده.';

  @override
  String get orderErrorPickupHomeKitchen =>
      'الأكل البيتي بيتوصّل، مش بيتاخد من عندها. حوّل للتوصيل، أو اطلب من محل فيه استلام.';

  @override
  String get orderErrorSlotTooSoon =>
      'الوقت ده قريب أوي دلوقتي. اختار وقت بعد كده - المحل محتاج وقت يجهّز.';

  @override
  String get orderErrorSlotTooFar =>
      'الوقت ده بعد النهاردة، والطلب المجدول بيكون في نفس اليوم. اختار وقت أقرب.';

  @override
  String get orderErrorMixedDeliveryModes =>
      'المحلات دي مش بتنفع في نفس الطلب. اطلب من كل واحد لوحده.';

  @override
  String get orderErrorNotSignedIn => 'سجّل دخول تاني عشان تقدر تطلب.';

  @override
  String get promoErrorAlreadyUsed =>
      'الكود ده اتستخدم قبل كده، فالطلب ما اتحطش. سلتك زي ما هي بس من غير الخصم.';

  @override
  String get promoErrorNotFound =>
      'الكود ده مش موجود خلاص، فالطلب ما اتحطش. سلتك زي ما هي بس من غير الخصم.';

  @override
  String get promoErrorExhausted =>
      'الكود ده خلص، فالطلب ما اتحطش. سلتك زي ما هي بس من غير الخصم.';

  @override
  String get promoErrorNotInPeriod =>
      'الكود ده مش شغال دلوقتي، فالطلب ما اتحطش. سلتك زي ما هي بس من غير الخصم.';

  @override
  String get promoErrorAlreadyApplied =>
      'الكود ده متطبق على الطلب ده بالفعل. سلتك زي ما هي، من غير الخصم.';

  @override
  String get promoErrorInvalid =>
      'مقدرناش نستخدم الكود ده، فالطلب ما اتحطش. سلتك زي ما هي بس من غير الخصم.';

  @override
  String get cartCheckingAvailability => 'بنتأكد من الأسعار والإتاحة...';

  @override
  String get cartLinesUpdated =>
      'فيه أسعار أو أصناف اتغيرت بعد ما ضفتها. بص عليها قبل ما تطلب.';

  @override
  String get cashOnlyNote => 'كاش بس. مفيش كارت ولا دفع أونلاين.';

  @override
  String get supportCall => 'اتصل بنا';

  @override
  String get supportWhatsApp => 'كلمنا واتساب';

  @override
  String get emptyCartTitle => 'سلتك فاضية';

  @override
  String get emptyCartMessage =>
      'اتفرج على المحلات اللي حواليك وضيف اللي يعجبك.';

  @override
  String get browseVendors => 'اتفرج على المحلات';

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
  String get addressDetailsTitle => 'تفاصيل الباب (اختياري)';

  @override
  String get addressFloorLabel => 'الدور';

  @override
  String get addressApartmentLabel => 'الشقة';

  @override
  String get addressLandmarkLabel => 'علامة مميزة (جنب إيه؟)';

  @override
  String get addressNoteLabel => 'ملاحظات للطيار (اختياري)';

  @override
  String get useMyLocation => 'استخدم موقعي الحالي';

  @override
  String get chooseOnMap => 'اختار من الخريطة';

  @override
  String get pinPickerTitle => 'اختار عنوانك';

  @override
  String get pinConfirm => 'استخدم النقطة دي';

  @override
  String get pinMapEmptyTitle => 'مكان التوصيل';

  @override
  String get pinMapNoPointTitle => 'الطيار يروح فين؟';

  @override
  String get pinTypeAddress => 'اكتب العنوان بدل كده';

  @override
  String get locationFound => 'تم تحديد موقعك';

  @override
  String get locationUnavailable =>
      'مش لاقيين مكانك. افتح خدمة الموقع للتطبيق وجرّب تاني.';

  @override
  String get addressSave => 'احفظ العنوان';

  @override
  String get addressSaving => 'بيتحفظ...';

  @override
  String get addressSaveFailed => 'العنوان ما اتحفظش. جرب تاني.';

  @override
  String get addressErrorInvalidLine => 'اكتب العنوان.';

  @override
  String get addressErrorInvalidPhone => 'اكتب رقم يقدر الطيار يتصل بيه.';

  @override
  String get addressErrorInvalidLocation => 'الموقع ده مش صالح. جرب تاني.';

  @override
  String get addressErrorLabelTooLong => 'الاسم ده طويل.';

  @override
  String get addressErrorDetailsTooLong =>
      'الدور أو الشقة أو الملاحظة طويلة. قصّرها شوية.';

  @override
  String get addressErrorTooMany =>
      'وصلت لأقصى عدد عناوين. امسح عنوان عشان تضيف غيره.';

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
  String get profileErrorInvalidName => 'اسمك طويل أوي. قصّره.';

  @override
  String get profileErrorSignInAgain => 'سجّل دخول تاني عشان نحفظ بياناتك.';

  @override
  String get profileErrorStatusFailed => 'بياناتك مش بتظهر دلوقتي. جرّب تاني.';

  @override
  String get profileHalfSaved => 'اسمك ورقمك اتحفظوا. فاضل العنوان بس.';

  @override
  String get addressLocationHint =>
      'الطيار بيمشي على الدبوس اللي على الخريطة. اكتب العنوان وبعدها اضغط «استخدم موقعي الحالي».';

  @override
  String get addressNoPointNote =>
      'الطيار مش هيوصله اتجاهات لبابك، فهيتصل بيك لما يوصل.';

  @override
  String get addressCityOnlyHint =>
      'لقينا المدينة بس في المكان ده. اكتب اسم الشارع.';

  @override
  String get profileNeedsName => 'اكتب اسمك عشان تكمّل.';

  @override
  String get profileNeedsPhone => 'اكتب رقم موبايلك عشان تكمّل.';

  @override
  String get profileNeedsAddress => 'اكتب العنوان عشان تكمّل.';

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
      'الاستلام من محل واحد بس. شيل المحلات التانية من السلة.';

  @override
  String get pickupBlockedNoBranch => 'المحل ده لسه مفيش فرع تستلم منه.';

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

  @override
  String reorderSkippedVendors(int count, int max) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count صنف',
      many: '$count صنفًا',
      few: '$count أصناف',
      two: 'صنفين',
      one: 'صنف واحد',
    );
    String _temp1 = intl.Intl.pluralLogic(
      max,
      locale: localeName,
      other: '$max محل',
      many: '$max محلًا',
      few: '$max محلات',
      two: 'محلين',
      one: 'محل واحد',
    );
    return 'تم استبعاد $_temp0: السلة تستوعب حتى $_temp1.';
  }

  @override
  String get addressPickerTitle => 'اختر عنوان التوصيل';

  @override
  String get addressPickerEmpty =>
      'مفيش عنوان محفوظ. أضف عنوان عشان تعمل الطلب.';

  @override
  String get addressesLoadFailed => 'عناوينك المحفوظة مش ظاهرة دلوقتي.';

  @override
  String get addressesRetry => 'جرّب تاني';

  @override
  String get addNewAddress => 'أضف عنوان جديد';

  @override
  String get addressIsDefault => 'الافتراضي';

  @override
  String get orderErrorAddressNotFound =>
      'العنوان اللي اخترته مش محفوظ خلاص. اختر عنوان تاني.';

  @override
  String get orderErrorAddressNoPoint =>
      'العنوان ده مش هينفع يتوصّل كده. حدد مكانه على الخريطة، أو اختار عنوان تاني.';

  @override
  String get orderErrorOptionsInvalid =>
      'اختيارات الصنف اتغيرت. راجع الصنف وجرّب تاني.';

  @override
  String get orderErrorOptionUnavailable =>
      'اختيار من اختيارات الصنف خلص. اختار غيره.';

  @override
  String orderSummaryWithCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'ملخص الطلب ($count صنف)',
      many: 'ملخص الطلب ($count صنفًا)',
      few: 'ملخص الطلب ($count أصناف)',
      two: 'ملخص الطلب (صنفين)',
      one: 'ملخص الطلب (صنف واحد)',
    );
    return '$_temp0';
  }

  @override
  String get orderSummaryDetails => 'تفاصيل طلبك';

  @override
  String get orderSummaryShowItems => 'اعرض الأصناف';

  @override
  String get pricingWaiting => 'بنحسب إجمالي طلبك...';

  @override
  String get pricingFailed =>
      'معرفناش نجيب الإجمالي دلوقتي. اتأكد من النت وجرّب تاني.';

  @override
  String get pricingRetry => 'جرب تاني';

  @override
  String get promoCodeTitle => 'كود الخصم';

  @override
  String get promoCodeSubtitle => 'عندك كود؟ اكتبه هنا';

  @override
  String get promoCodeCancel => 'إلغاء';

  @override
  String get specialRequestTitle => 'طلب خاص';

  @override
  String get specialRequestSubtitle => 'اكتب ملاحظة للمحل أو للطيار';

  @override
  String get specialRequestSave => 'احفظ الملاحظة';

  @override
  String get paymentMethodTitle => 'طريقة الدفع';

  @override
  String get freeCancelUntilAccepted => 'تقدر تلغي مجانًا لحد ما المحل يقبل';

  @override
  String get placeOrderPlain => 'أكّد الطلب';

  @override
  String get orderErrorProfileIncomplete =>
      'لسه محتاجين اسمك ورقم موبايلك قبل ما الطلب يتبعت.';

  @override
  String get orderErrorInvalidFulfilment =>
      'اختار توصيل ولا استلام للطلب ده، وبعدها جرّب تاني.';

  @override
  String get orderErrorInvalidLines =>
      'مش عارفين نقرا سلتك، فمفيش طلب اتسجل. راجع الأصناف وأكّد الطلب تاني.';

  @override
  String get orderErrorNoteTooLong => 'الطلب الخاص طويل أوي. قصّره وجرب تاني.';

  @override
  String get orderErrorInvalidIdempotencyKey =>
      'الضغطة دي ما اتبعتتش، ومفيش طلب اتسجل. اضغط «أكّد الطلب» تاني.';

  @override
  String get orderErrorPickupOneVendor =>
      'الاستلام من محل واحد بس. شيل المحلات التانية عشان تستلم الطلب ده.';

  @override
  String cartLineAddAnother(String item) {
    return 'أضف $item آخر';
  }

  @override
  String cartLineRemoveOne(String item) {
    return 'احذف واحداً من $item';
  }

  @override
  String get clearCart => 'إفراغ السلة';

  @override
  String get emptyCartConfirmTitle => 'إفراغ السلة؟';

  @override
  String get emptyCartConfirmAction => 'إفراغ';

  @override
  String get cancelAction => 'إلغاء';

  @override
  String emptyCartConfirmBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'سيتم حذف $count صنف من السلة.',
      many: 'سيتم حذف $count صنفًا من السلة.',
      few: 'سيتم حذف $count أصناف من السلة.',
      two: 'سيتم حذف صنفين من السلة.',
      one: 'سيتم حذف صنف واحد من السلة.',
    );
    return '$_temp0';
  }

  @override
  String get cartNotSavedOnDevice =>
      'سلتك ما اتحفظتش على الموبايل. ممكن ترجع تاني لما تفتح التطبيق.';

  @override
  String get cartNotSavedRetry => 'جرب تاني';

  @override
  String get pinOutsideMap => 'النقطة دي برّه الخريطة. قرّب الدبوس من شارعك.';

  @override
  String get quoteErrorSignedOut => 'سجّل دخول تاني عشان تشوف الإجمالي.';

  @override
  String get quoteRefusedUnknown =>
      'معرفناش نجيب الإجمالي دلوقتي. جرّب تاني بعد شوية.';

  @override
  String get addressErrorProfileIncomplete =>
      'بياناتك لسه مش محفوظة، فالعنوان ده مش هيتحفط. اكتب اسمك ورقمك الأول.';

  @override
  String get promoCodeNotFound => 'الكود ده مش موجود. اتأكد منه وجرّب تاني.';

  @override
  String get promoCodeNotInPeriod => 'الكود ده مش شغال دلوقتي.';

  @override
  String get promoCodeAlreadyUsed => 'انت استخدمت الكود ده قبل كده.';

  @override
  String get promoCodeExhausted => 'الكود ده خلص.';

  @override
  String get promoCodeSignedOut => 'سجّل دخول تاني عشان تستخدم كود.';

  @override
  String get quoteErrorItemUnavailable =>
      'صنف في سلتك مش متاح دلوقتي. بص على الأصناف وجرّب تاني.';

  @override
  String get quoteErrorInvalidLines =>
      'مش عارفين نقرا سلتك. راجع الأصناف وجرّب تاني.';

  @override
  String get quoteErrorNoPoint =>
      'مش قادرين نوصّل الطلب ده: العنوان أو المحل مالوش مكان على الخريطة. جرّب عنوان تاني، أو كلّمنا وهنظبطها.';

  @override
  String get addressErrorBlocked =>
      'العنوان ده مش قادرين نحفظه دلوقتي. كلّم الدعم وهنظبطه.';

  @override
  String get promoCheckFailed =>
      'مقدرناش نتأكد من الكود ده دلوقتي. جرّب تاني بعد شوية.';

  @override
  String get promoNeedsPrice => 'تقدر تضيف كود لما الإجمالي يبقى جاهز.';

  @override
  String get profileErrorNoAccount =>
      'بيانات حسابك مش موجودة. اخرج وسجّل دخول تاني.';

  @override
  String get quoteErrorAddressGone =>
      'العنوان اللي الطلب كان رايحه مش محفوظ خلاص. اختار عنوان تاني، أو ضيف واحد.';

  @override
  String checkoutPrepPastClose(int prep, int left) {
    String _temp0 = intl.Intl.pluralLogic(
      prep,
      locale: localeName,
      other: '$prep دقيقة',
      many: '$prep دقيقة',
      few: '$prep دقايق',
      two: 'دقيقتين',
      one: 'دقيقة واحدة',
    );
    String _temp1 = intl.Intl.pluralLogic(
      left,
      locale: localeName,
      other: '$left دقيقة',
      many: '$left دقيقة',
      few: '$left دقايق',
      two: 'دقيقتين',
      one: 'دقيقة واحدة',
    );
    return 'المحل محتاج $_temp0 ويقفل بعد $_temp1';
  }

  @override
  String get orderErrorWeightAmountRequired =>
      'اختار الكمية اللي عايزها من الصنف ده وجرّب تاني.';

  @override
  String get orderErrorWeightAmountInvalid =>
      'الكمية اللي في السطر ده مش من الكميات اللي المحل بيبيعها. اختار كمية تانية.';

  @override
  String get orderErrorWeightPriceMissing =>
      'المحل لسه محددش سعر الكيلو للصنف ده، فمش ينفع يتباع دلوقتي.';

  @override
  String cartLineWeightGrams(String value) {
    return '$value جم';
  }

  @override
  String cartLineWeightKilograms(String value) {
    return '$value كجم';
  }

  @override
  String get cartWeightAmountGone => 'الكمية اللي اخترتها مبقتش معروضة.';
}
