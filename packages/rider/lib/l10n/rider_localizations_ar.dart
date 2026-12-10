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
  String get riderDoneTitle => 'الفلوس';

  @override
  String get riderHomeEmptyTitle => 'مفيش طلبات عليك';

  @override
  String get riderHomeEmptyMessage => 'لما ماركتك تسندلك طلب، هيظهر هنا.';

  @override
  String get riderSignOut => 'اخرج من الحساب';

  @override
  String get riderCheckingAccount => 'بنتأكد من حسابك…';

  @override
  String riderOrderNumber(String number) {
    return 'الطلب $number';
  }

  @override
  String get riderStatusAccepted => 'اتقبل، تقدر تستلمه';

  @override
  String get riderStatusReady => 'جاهز تستلمه';

  @override
  String get riderStatusPickedUp => 'اتسلّم';

  @override
  String get riderStatusOnTheWay => 'في الطريق';

  @override
  String get riderStatusOther => 'شغّال';

  @override
  String get riderStatusDelivered => 'اتسلّم';

  @override
  String get riderStatusCancelled => 'اتلغى';

  @override
  String get riderStatusRejected => 'مرفوض';

  @override
  String get riderReadyJustNow => 'جاهز دلوقتي';

  @override
  String riderReadyAgo(String duration) {
    return 'جاهز بقاله $duration';
  }

  @override
  String riderDurationMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count دقيقة',
      many: '$count دقيقة',
      few: '$count دقايق',
      two: 'دقيقتين',
      one: 'دقيقة',
    );
    return '$_temp0';
  }

  @override
  String riderDurationHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ساعة',
      many: '$count ساعة',
      few: '$count ساعات',
      two: 'ساعتين',
      one: 'ساعة',
    );
    return '$_temp0';
  }

  @override
  String riderDurationAnd(String first, String second) {
    return '$first و$second';
  }

  @override
  String riderAmountEgp(String amount) {
    return '$amount جنيه';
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
  String get riderNotARiderAction => 'اخرج من الحساب';

  @override
  String get riderSignedOutTitle => 'إنت مسجّل خروج';

  @override
  String get riderSignedOutMessage => 'سجّل الدخول تاني عشان تشوف طلباتك.';

  @override
  String get riderSignedOutAction => 'ادخل بحسابك';

  @override
  String get riderVendorSection => 'استلم من';

  @override
  String get riderCustomerSection => 'سلّم لـ';

  @override
  String riderAddressFloor(String value) {
    return 'الدور $value';
  }

  @override
  String riderAddressApartment(String value) {
    return 'شقة $value';
  }

  @override
  String get riderItemsSection => 'الأصناف';

  @override
  String get riderCallCustomer => 'كلّم العميل';

  @override
  String get riderCallBranch => 'كلّم الفرع';

  @override
  String get riderDirections => 'الاتجاهات';

  @override
  String get riderFindAddress => 'دوّر على العنوان';

  @override
  String riderItemLine(String quantity, String name) {
    return '$quantity × $name';
  }

  @override
  String get riderCashToCollect => 'هتلم من العميل';

  @override
  String riderDeliveryFee(String amount) {
    return 'رسوم التوصيل للشركة $amount';
  }

  @override
  String get riderFoodCash => 'كاش الأكل';

  @override
  String riderFeeWithFirst(String amount) {
    return 'رسوم التوصيل للشركة $amount بتتلم مع أول جزء يتسلّم.';
  }

  @override
  String riderDeliveredConfirmBodyFeeOpen(String food, String fee) {
    return 'متأكد إنك سلّمت الطلب وخدت $food تمن الأكل؟ خد كمان رسوم التوصيل $fee، إلا لو اتلمت على الطلب ده. مش هينفع ترجع في الخطوة دي.';
  }

  @override
  String get riderDeliveryFeeNote => 'مش من فلوسك، وبتتلم مرة واحدة للطلب.';

  @override
  String get riderDeliveryFeeCollected =>
      'رسوم التوصيل اتلمت خلاص على الطلب ده.';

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

  @override
  String get riderProfileTitle => 'حسابي';

  @override
  String get riderAccountEntry => 'حسابي';

  @override
  String get riderLanguageSection => 'اللغة';

  @override
  String get riderLanguageArabic => 'العربية';

  @override
  String get riderLanguageEnglish => 'English';

  @override
  String get riderSectionSupport => 'الدعم';

  @override
  String get riderSectionAccount => 'الحساب';

  @override
  String get riderCallSupport => 'كلّم الدعم';

  @override
  String get riderWhatsapp => 'واتساب';

  @override
  String get riderLogOut => 'اخرج من الحساب';

  @override
  String get riderLogOutTitle => 'تخرج من الحساب؟';

  @override
  String get riderLogOutBody => 'مش هتستلم طلبات';

  @override
  String get riderLogOutStay => 'ابقى';

  @override
  String get riderLogOutConfirm => 'اخرج';

  @override
  String get riderLogOutBlocked => 'عندك طلب شغّال. خلّصه الأول';

  @override
  String get riderOk => 'ماشي';

  @override
  String get riderOnline => 'شغّال';

  @override
  String get riderGoOffline => 'اقفل الشغل';

  @override
  String get riderOffline => 'مش شغّال';

  @override
  String get riderOfflineTitle => 'تبقى مش شغّال؟';

  @override
  String get riderOfflineBody => 'مش هتستلم طلبات جديدة';

  @override
  String get riderStayOnline => 'لأ، خليك شغّال';

  @override
  String get riderTakeBreak => 'آه، ارتاح';

  @override
  String get riderRefusedActivePart =>
      'مش هينفع تخرج أوفلاين وعندك طلب مش خلصان.';

  @override
  String get riderRefusedNoRiderRowSupport =>
      'حسابك لسه مش متفعّل كطيار. كلّم الدعم';

  @override
  String get riderRefusedNoRiderRow => 'حسابك لسه مش متفعّل كطيار.';

  @override
  String get riderWriteFailed => 'ما اتغيّرش. جرّب تاني';

  @override
  String get riderDeleteRow => 'طلب حذف الحساب';

  @override
  String get riderDeleteRowSent => 'طلب الحذف اتبعت';

  @override
  String get riderDeleteTitle => 'طلب حذف الحساب';

  @override
  String get riderDeleteBlockTeam =>
      'طلبك بيروح للفريق، وحسابك بيفضل شغّال لحد ما يأكدوا';

  @override
  String get riderDeleteBlockOrder => 'لو عندك طلب شغّال، خلّصه الأول';

  @override
  String get riderDeleteBlockCash =>
      'لو معاك فلوس من التوصيل، سلّمها قبل ما نقفل حسابك';

  @override
  String get riderDeleteSend => 'ابعت الطلب';

  @override
  String get riderDeleteNo => 'لأ، سيبني';

  @override
  String get riderRefusedDeleteActivePart =>
      'مش هينفع تطلب حذف الحساب وعندك طلب مش خلصان.';

  @override
  String get riderRefusedCashUnsettled => 'معاك فلوس من التوصيل. سلّمها الأول';

  @override
  String riderDeleteSentPhone(String phone) {
    return 'الطلب اتبعت. هنكلّمك على $phone';
  }

  @override
  String get riderDeleteSentNoPhone => 'الطلب اتبعت. هنتواصل معاك';

  @override
  String riderVersion(String version) {
    return 'الإصدار $version';
  }

  @override
  String get riderAccountLoadError => 'مقدرناش نحمّل حسابك. جرّب تاني';

  @override
  String get riderTryAgain => 'جرّب تاني';

  @override
  String get riderUnfinishedHidden =>
      'في طلب عليك مش ظاهر في القايمة. كلّم الدعم';

  @override
  String get riderUnfinishedHiddenNoSupport =>
      'في طلب عليك مش ظاهر في القايمة.';

  @override
  String get riderPresenceUnknown => 'معرفناش نعرف حالتك. دوس عشان تجرّب تاني';

  @override
  String get riderModeLabel => 'وضع المندوب';

  @override
  String get riderModeHint => 'افتح تطبيق المندوب';

  @override
  String get riderShopAsCustomer => 'اطلب كعميل';

  @override
  String get riderDoneTabNow => 'الطلبات';

  @override
  String get riderDoneTabDone => 'فلوسي';

  @override
  String get riderDoneTabHistory => 'السجل';

  @override
  String get riderHistoryTitle => 'السجل';

  @override
  String get riderHistoryEmpty => 'لسه مخلّصتش حاجة';

  @override
  String get riderDoneCurrency => 'جنيه';

  @override
  String get riderDoneSignOwe => 'عليك للشركة';

  @override
  String get riderDoneSignOwed => 'الشركة عليها ليك';

  @override
  String get riderDoneSignZero => 'حسابك متساوي';

  @override
  String get riderDoneNetSupport => 'اتصل بالدعم';

  @override
  String get riderDoneColCollected => 'حصّلت';

  @override
  String get riderDoneColEarned => 'كسبت';

  @override
  String get riderDoneColOwes => 'عليك';

  @override
  String get riderDoneRowCollected => 'اتحصّل';

  @override
  String get riderDoneRowSettlement => 'سلّمت';

  @override
  String get riderDoneRowPayout => 'استلمت من الشركة';

  @override
  String get riderDoneRowEarning => 'اتحسب ليك';

  @override
  String get riderDoneRowOther => 'حركة تانية';

  @override
  String get riderDoneOlder => 'شوف أقدم';

  @override
  String get riderDoneEmpty => 'لسه مفيش حركات';

  @override
  String get riderDoneError => 'مقدرناش نحمّل. جرّب تاني';

  @override
  String get riderDoneRetry => 'جرّب تاني';

  @override
  String get riderDoneMoreFailed => 'معرفناش نحمّل الحركات الأقدم.';

  @override
  String riderDoneWhen(String day, String time) {
    return '$day الساعة $time';
  }

  @override
  String get riderPoolTitle => 'الطلبات المتاحة';

  @override
  String riderPoolOpen(int count) {
    return '$count متاح';
  }

  @override
  String get riderPoolEmpty =>
      'مفيش طلبات متاحة دلوقتي. الطلبات الجديدة هتظهر هنا.';

  @override
  String get riderPoolClaim => 'خد الطلب ده';

  @override
  String get riderPoolNoPrep => 'مفيش حاجة تتحضّر، استلم على طول';

  @override
  String get riderPoolClaiming => 'بيتاخد الطلب...';

  @override
  String get riderPoolAtCap =>
      'خلّص التوصيل الحالي الأول. تقدر تاخد طلب تاني بعده.';

  @override
  String get riderPoolTaken => 'مندوب تاني خد الطلب ده.';

  @override
  String get riderPoolOffline => 'خلّيك متاح عشان تشوف الطلبات المتاحة.';

  @override
  String get riderPoolVendorRider =>
      'طلبات المطعم بتاعتك بتيجي عن طريق المطعم، مش من القائمة دي.';

  @override
  String get riderPoolFailed => 'مقدرناش ناخد الطلب. جرّب تاني.';

  @override
  String riderPoolDistance(int metres) {
    return 'على بعد $metres متر';
  }

  @override
  String riderPoolDistanceKm(String km) {
    return 'على بعد $km كم';
  }

  @override
  String riderPoolItems(int count) {
    return '$count صنف';
  }

  @override
  String riderJobPickups(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count استلام',
      many: '$count استلامًا',
      few: '$count استلامات',
      two: 'استلامين',
      one: 'استلام واحد',
    );
    return '$_temp0';
  }

  @override
  String riderJobPickupsAgo(String pickups, String ago) {
    return '$pickups · $ago';
  }

  @override
  String get riderPoolCash => 'هتستلم';

  @override
  String riderPoolFeeIncluded(String amount) {
    return 'منها $amount توصيل';
  }

  @override
  String get riderNotificationsSection => 'الإشعارات';

  @override
  String get riderNotificationsLabel => 'إشعارات الطلبات';

  @override
  String get riderNotificationsHint => 'هنقولك لما يحصل جديد في طلب معاك';

  @override
  String get riderNotificationsBlockedHint =>
      'الإشعارات مقفولة من إعدادات الموبايل';

  @override
  String get riderDropAction => 'مش هقدر آخده';

  @override
  String get riderDropTitle => 'ترجّع الطلب؟';

  @override
  String get riderDropBody =>
      'هيرجع للطلبات المتاحة عشان طيار تاني ياخده. بعد ما تستلم الأكل مش هينفع ترجّعه، كلّم الدعم.';

  @override
  String get riderDropStay => 'لأ، هكمّل';

  @override
  String get riderDropConfirm => 'آه، رجّعه';

  @override
  String get riderDropCallSupport => 'كلّم الدعم عشان ترجّع الطلب.';

  @override
  String get riderStepToRestaurant => 'للمطعم';

  @override
  String get riderStepPickedUp => 'استلمت';

  @override
  String get riderStepDelivered => 'سلّمت';

  @override
  String get riderSwipePickedUp => 'اسحب عشان تأكد الاستلام';

  @override
  String get riderSwipeOnTheWay => 'اسحب: أنا في الطريق';

  @override
  String get riderSwipeDelivered => 'اسحب عشان تأكد التسليم';

  @override
  String get riderReportAction => 'في مشكلة؟';

  @override
  String get riderReportTitle => 'في إيه؟';

  @override
  String get riderReportBody => 'اختار اللي حصل، وهنبعت للدعم مع الطلب.';

  @override
  String get riderHelpAction => 'كلّم الدعم';

  @override
  String get riderBackAction => 'رجوع';
}
