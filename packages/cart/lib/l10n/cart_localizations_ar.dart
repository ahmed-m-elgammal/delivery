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
    return 'المحل هيتأكد من طلبك قريب. رقم الطلب: $orderNumber. إحنا بنأكد الإجمالي.';
  }

  @override
  String orderPlacedMessageWithTotal(String orderNumber, String total) {
    return 'المحل هيتأكد من طلبك قريب. رقم الطلب: $orderNumber. هتدفع $total كاش.';
  }

  @override
  String get orderPlacedTotalChanged =>
      'الإجمالي اتغيّر وانت بتطلب، فممكن يكون مختلف عن اللي شفته قبل كده.';

  @override
  String get orderPlacedTrack => 'تتبّع طلبك';

  @override
  String get orderPlaceFailed => 'حصلت مشكلة وإحنا بنبعت طلبك. جرّب تاني.';

  @override
  String get orderErrorVendorBusy =>
      'المحل مشغول دلوقتي، فالطلب ما اتبعتش. جرّب تاني بعد شوية.';

  @override
  String get orderErrorVendorClosed =>
      'المحل قافل دلوقتي، فالطلب ما اتبعتش. جرّب تاني لما يفتح.';

  @override
  String get orderErrorVendorUnavailable =>
      'المحل مش بياخد طلبات دلوقتي، فمافيش حاجة اتبعتت.';

  @override
  String get orderErrorItemUnavailable =>
      'صنف من اللي اخترته مش متاح دلوقتي. حدّثنا السلة: بص على الأصناف واطلب تاني.';

  @override
  String get orderErrorItemNotFound =>
      'صنف من اللي اخترته بقى مش موجود في المنيو. حدّثنا السلة: بص على الأصناف واطلب تاني.';

  @override
  String get orderErrorWeightItem =>
      'الأصناف اللي بتتوزن لسه مش بتنفع تتطلب من التطبيق. شيل الصنف ده وجرّب تاني.';

  @override
  String get orderErrorOutstandingDebt =>
      'عليك مبلغ متأخر، فالطلب ما اتبعتش. سدده مع الدعم وجرّب تاني.';

  @override
  String get orderErrorBlocked =>
      'الحساب ده مش بيقدر يطلب دلوقتي. كلّم الدعم وإحنا نظبطها.';

  @override
  String get orderErrorTooManyVendors =>
      'السلة فيها محلات أكتر من اللي الطلب الواحد بياخدهم. اطلب من محل واحد في المرة.';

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
      'طلب الأكل البيتي بيكون لوحده. شيل المحل التاني من السلة، أو اطلب منه لوحده.';

  @override
  String get orderErrorPickupHomeKitchen =>
      'الأكل البيتي بيتوصّل، مش بيتاخد من عندها. حوّل للتوصيل، أو اطلب من محل فيه استلام.';

  @override
  String get orderErrorSlotTooSoon =>
      'الوقت ده قريب أوي دلوقتي. اختار وقت بعد كده - المحل محتاج وقت يجهّز.';

  @override
  String get orderErrorSlotTooFar =>
      'الوقت ده بعد النهاردة. الطلب المجدول بيكون في نفس اليوم، فاختار وقت أقرب.';

  @override
  String get orderErrorMixedDeliveryModes =>
      'السلة فيها محلات طريقة توصيلهم مختلفة. اطلب من محل واحد في المرة.';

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
      'الكود ده متطبق على الطلب ده بالفعل، فما اتحطش تاني. سلتك زي ما هي بس من غير الخصم.';

  @override
  String get promoErrorInvalid =>
      'مقدرناش نستخدم الكود ده، فالطلب ما اتحطش. سلتك زي ما هي بس من غير الخصم.';

  @override
  String get cartCheckingAvailability => 'بنتأكد من الأسعار والإتاحة...';

  @override
  String get cartLinesUpdated =>
      'السلة اتغيّرت: فيه أسعار أو أصناف مش زي ما كانت. بص على الأصناف قبل ما تطلب.';

  @override
  String get cashOnlyNote => 'كاش بس. مفيش كارت ولا دفع أونلاين.';

  @override
  String get supportCall => 'اتصل بنا';

  @override
  String get supportWhatsApp => 'كلمنا واتساب';

  @override
  String get emptyCartTitle => 'سلتك فاضية';

  @override
  String get emptyCartMessage => 'اتفرج على المحلات اللي حواليك وضيف للسلة.';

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
  String get pinMapEmptyTitle => 'الخريطة مش متاحة.';

  @override
  String get pinMapNoPointTitle => 'لسه مفيش نقطة نفتح عليها الخريطة.';

  @override
  String get pinTypeAddress => 'اكتب العنوان بدل كده';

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
  String get profileErrorStatusFailed => 'معرفناش نقرا بياناتك. جرّب تاني.';

  @override
  String get profileHalfSaved => 'اسمك ورقمك اتحفظوا. فاضل العنوان بس.';

  @override
  String get addressLocationHint =>
      'الطيار بيمشي على نقطة الخريطة. اكتب العنوان وبعدها اضغط «استخدم موقعي الحالي».';

  @override
  String get addressNoPointNote =>
      'العنوان ده من غير نقطة على الخريطة. الطيار مش هيقدر يحدد بابك وهيتصل بيك لما يوصل.';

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
      other: '$max متجر',
      many: '$max متجرًا',
      few: '$max متاجر',
      two: 'متجرين',
      one: 'متجر واحد',
    );
    return 'تم استبعاد $_temp0: السلة تستوعب حتى $_temp1.';
  }

  @override
  String get addressPickerTitle => 'اختر عنوان التوصيل';

  @override
  String get addressPickerEmpty =>
      'مفيش عنوان محفوظ. أضف عنوان عشان تعمل الطلب.';

  @override
  String get addressesLoadFailed => 'ما قدرناش نحمّل عناوينك المحفوظة.';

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
      'العنوان ده من غير نقطة على الخريطة، والتوصيل هنا محسوب بالمسافة. حدد نقطة على الخريطة وجرب تاني.';

  @override
  String get orderErrorOptionsInvalid =>
      'اختيارات الصنف اتغيرت. راجع الصنف وجرّب تاني.';

  @override
  String get orderErrorOptionUnavailable => 'في اختيار من اختيارات الصنف خلص.';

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
  String get pricingWaiting => 'بنحسب طلبك...';

  @override
  String get pricingFailed => 'مقدرناش نحسب طلبك. اتأكد من النت وجرب تاني.';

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
      'ملفك لسه مش كامل، فالطلب ما اتبعتش. ضيف اسمك ورقم موبايلك وجرب تاني.';

  @override
  String get orderErrorInvalidFulfilment =>
      'مش واضح إذا الطلب توصيل ولا استلام. اختار واحد وجرب تاني.';

  @override
  String get orderErrorInvalidLines =>
      'في حاجة في سلتك مقدرناش نقراها. راجع الأصناف وأكّد الطلب تاني.';

  @override
  String get orderErrorNoteTooLong => 'الطلب الخاص طويل أوي. قصّره وجرب تاني.';

  @override
  String get orderErrorInvalidIdempotencyKey =>
      'المحاولة دي ما اتبعتتش. أكّد الطلب تاني.';

  @override
  String get orderErrorPickupOneVendor =>
      'الاستلام من محل واحد بس. سلتك فيها أكتر من محل.';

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
      'مقدرناش نحفظ السلة على الموبايل. ممكن ترجع تاني في المرة الجاية.';

  @override
  String get cartNotSavedRetry => 'جرب تاني';

  @override
  String get pinOutsideMap => 'النقطة دي برّه الخريطة.';

  @override
  String get quoteErrorSignedOut => 'سجّل دخول تاني عشان نقدر نحسب طلبك.';

  @override
  String get quoteRefusedUnknown =>
      'مقدرناش نحسب طلبك دلوقتي. جرّب تاني بعد شوية.';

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
      'صنف في سلتك مش متاح تطلبه دلوقتي. بص على الأصناف وجرّب تاني.';

  @override
  String get quoteErrorInvalidLines =>
      'في صنف في سلتك مقدرناش نقراه. اتأكد من الأصناف وجرّب تاني.';

  @override
  String get quoteErrorNoPoint =>
      'مقدرناش نحسب المسافة للطلب ده: العنوان أو المحل مالوش نقطة على الخريطة. جرّب عنوان تاني، أو جرّب تاني بعد شوية.';

  @override
  String get addressErrorBlocked =>
      'العنوان ده مش قادرين نحفظه دلوقتي. كلّم الدعم وهنظبطه.';

  @override
  String get promoCheckFailed =>
      'مقدرناش نتأكد من الكود ده دلوقتي. جرّب تاني بعد شوية.';

  @override
  String get promoNeedsPrice => 'الكود بيتأكد لما الطلب يبقى ليه سعر.';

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
