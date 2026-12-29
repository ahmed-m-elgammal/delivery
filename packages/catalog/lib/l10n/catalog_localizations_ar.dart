// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'catalog_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class CatalogLocalizationsAr extends CatalogLocalizations {
  CatalogLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get deliverTo => 'التوصيل إلى';

  @override
  String get chooseAddress => 'اختار عنوانك';

  @override
  String get searchHint => 'ابحث عن محلات أو منتجات';

  @override
  String get openNowTitle => 'مفتوح دلوقتي قريب منك';

  @override
  String get closedNowTitle => 'مغلق دلوقتي';

  @override
  String get openWhenLastCheckedTitle => 'كانت مفتوحة آخر مرة';

  @override
  String get closedWhenLastCheckedTitle => 'كانت مقفولة آخر مرة';

  @override
  String get statusOpen => 'مفتوح';

  @override
  String get statusBusy => 'مشغول';

  @override
  String get statusClosed => 'مغلق';

  @override
  String get currencyEgp => 'ج.م';

  @override
  String get navHome => 'الرئيسية';

  @override
  String get navOrders => 'الطلبات';

  @override
  String get navOrdersLive => 'في طلب في الطريق';

  @override
  String get navProfile => 'حسابي';

  @override
  String get comingSoon => 'قريبًا';

  @override
  String get loadError => 'حصلت مشكلة في التحميل. جرّب تاني.';

  @override
  String get offlineError => 'مفيش نت. اتأكد من الاتصال.';

  @override
  String get retry => 'جرّب تاني';

  @override
  String vendorPageMeta(String etaRange, String fee, String currency) {
    return '$etaRange دقيقة · توصيل $fee $currency';
  }

  @override
  String vendorCardEta(Object etaRange) {
    return '$etaRange دقيقة';
  }

  @override
  String vendorCardOpensAt(Object time) {
    return 'يفتح $time';
  }

  @override
  String vendorCardFee(Object fee, Object currency) {
    return 'التوصيل بـ $fee $currency';
  }

  @override
  String vendorCardMeta(Object etaRange, Object fee, Object currency) {
    return '$etaRange دقيقة · $fee $currency';
  }

  @override
  String vendorCardMetaDistance(
    Object etaRange,
    Object fee,
    Object currency,
    Object distance,
  ) {
    return '$etaRange دقيقة · $fee $currency · $distance كم';
  }

  @override
  String vendorCardMetaDistanceM(
    String etaRange,
    String fee,
    String currency,
    String distance,
  ) {
    return '$etaRange دقيقة · $fee $currency · $distance م';
  }

  @override
  String homeStaleBanner(Object age) {
    return 'مفيش نت. المحلات دي من $age - الأسعار ممكن تكون اتغيرت.';
  }

  @override
  String homeStaleAgeMinutes(int count) {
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
  String homeStaleAgeHours(int count) {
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
  String get vendorCardOwnRiders => 'توصيل المحل';

  @override
  String get kindRestaurants => 'مطاعم';

  @override
  String get kindRestaurantsSubtitle => 'كل مطاعم مدينتك';

  @override
  String get kindMarket => 'ماركت';

  @override
  String get kindMarketSubtitle => 'بقالة وأكثر';

  @override
  String get kindPharmacy => 'صيدلية';

  @override
  String get kindPharmacySubtitle => 'منتجات صحية';

  @override
  String get kindHomeFoodMade => 'الأكل البيتي';

  @override
  String vendorFeeValue(Object fee, Object currency) {
    return '$fee $currency';
  }

  @override
  String get vendorFeeCaption => 'رسوم التوصيل';

  @override
  String get vendorTimeCaption => 'مدة التوصيل';

  @override
  String get vendorFleetVendor => 'التوصيل بطياري المحل';

  @override
  String get vendorFleetMarketak => 'التوصيل بطياري ماركتك';

  @override
  String get pharmacyNoticeTitle => 'منتجات صحية فقط';

  @override
  String get pharmacyNoticeBody => 'لا تُباع الأدوية هنا.';

  @override
  String get menuAll => 'الكل';

  @override
  String get soldOut => 'خلص';

  @override
  String cartBarLabel(
    int count,
    String countText,
    String total,
    String currency,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countText منتج',
      many: '$countText منتج',
      few: '$countText منتجات',
      two: 'منتجين',
      one: 'منتج واحد',
    );
    return '$_temp0 · $total $currency';
  }

  @override
  String get viewCart => 'شوف السلة';

  @override
  String get emptySectionTitle => 'القسم ده فاضي لسه';

  @override
  String get emptyMenuTitle => 'المحل ده لسه مفيش فيه حاجة تتطلب';

  @override
  String get emptySectionAction => 'شوف المنيو كله';

  @override
  String get filterAll => 'الكل';

  @override
  String get guestProfileTitle => 'سجّل الدخول عشان تشوف حسابك';

  @override
  String get guestProfileMessage => 'عناوينك وطلباتك والإعدادات بتظهر هنا';

  @override
  String get signIn => 'تسجيل الدخول';

  @override
  String get popularTitle => 'الأكثر طلبًا قريب منك';

  @override
  String get newVendorsTitle => 'محلات جديدة';

  @override
  String promoCodeSaved(Object code) {
    return 'كود $code اتحفظ. هيتطبق في السلة.';
  }

  @override
  String get offerCodeLabel => 'كود الخصم';

  @override
  String get offerUseCode => 'استخدم الكود';

  @override
  String get offerClose => 'إغلاق';

  @override
  String get searchTitle => 'البحث';

  @override
  String get searchDishesHint => 'ابحث عن طبق أو محل';

  @override
  String get searchRecentTitle => 'آخر بحث';

  @override
  String get searchRecentClear => 'امسح';

  @override
  String get searchOpenNow => 'مفتوح الآن';

  @override
  String get searchPromptTitle => 'ابحث عن أي طبق';

  @override
  String get searchPromptMessage => 'اكتب اسم طبق أو محل، أو دوس على قسم فوق.';

  @override
  String get searchPromptWithoutCategories => 'اكتب اسم طبق أو محل.';

  @override
  String get searchTypeAction => 'اكتب هنا';

  @override
  String get searchAgain => 'بحث جديد';

  @override
  String get searchNoResultsTitle => 'مفيش نتائج';

  @override
  String get searchNoResultsMessage => 'جرّب كلمة تانية، أو اقفل «مفتوح الآن».';

  @override
  String get searchErrorTitle => 'البحث لا يعمل الآن';

  @override
  String get searchErrorMessage => 'اتأكد من الاتصال وجرّب تاني.';

  @override
  String get searchRetry => 'جرّب تاني';

  @override
  String get vendorNoAddress => 'العنوان غير متاح';

  @override
  String get vendorAddressUnavailable => 'تعذر تحميل العنوان';

  @override
  String get vendorHoursTitle => 'ساعات العمل';

  @override
  String vendorHoursLine(String days, String windows) {
    return '$days: $windows';
  }

  @override
  String vendorDayRange(String from, String to) {
    return '$from - $to';
  }

  @override
  String vendorWindow(String opens, String closes) {
    return '$opens - $closes';
  }

  @override
  String get vendorWindowSeparator => '، ';

  @override
  String get vendorNextDay => ' (اليوم التالي)';

  @override
  String get vendorAllDay => '٢٤ ساعة';

  @override
  String vendorClosedUntil(String time) {
    return 'مغلق اليوم حتى $time';
  }

  @override
  String vendorClosedReason(String reason) {
    return 'السبب: $reason';
  }

  @override
  String get timeAm => 'ص';

  @override
  String get timePm => 'م';

  @override
  String get vendorDaySun => 'الأحد';

  @override
  String get vendorDayMon => 'الاثنين';

  @override
  String get vendorDayTue => 'الثلاثاء';

  @override
  String get vendorDayWed => 'الأربعاء';

  @override
  String get vendorDayThu => 'الخميس';

  @override
  String get vendorDayFri => 'الجمعة';

  @override
  String get vendorDaySat => 'السبت';

  @override
  String vendorClosedTomorrow(String time) {
    return 'مغلق حتى الغد $time';
  }

  @override
  String vendorClosedOn(String day, String time) {
    return 'مغلق حتى $day $time';
  }

  @override
  String vendorHoursTitleBranch(String branch) {
    return 'ساعات العمل · $branch';
  }

  @override
  String vendorClosedDays(String days) {
    return 'مغلق: $days';
  }

  @override
  String get vendorDaySeparator => '، ';

  @override
  String get itemOptionsTitle => 'الاختيارات';

  @override
  String get itemChooseOne => 'اختار واحد';

  @override
  String itemChooseUpTo(int count) {
    return 'اختار لحد $count';
  }

  @override
  String itemChooseAtLeast(int count) {
    return 'اختار $count';
  }

  @override
  String get itemOptional => 'اختياري';

  @override
  String get itemRequired => 'مطلوب';

  @override
  String get itemAddToCart => 'أضف للسلة';

  @override
  String get itemChooseOptions => 'اختار الاختيارات';

  @override
  String itemPriceFrom(String amount, String currency) {
    return 'من $amount $currency';
  }

  @override
  String get itemQuantity => 'الكمية';

  @override
  String get itemPriceFailed => 'معرفناش نحسب السعر دلوقتي. جرّب تاني.';

  @override
  String get itemUnavailable => 'مش متاح دلوقتي';

  @override
  String get itemPickOneFirst => 'اختار واحد عشان تكمّل';

  @override
  String get itemSoldOutOption => 'خلص';

  @override
  String itemOptionPrice(Object currency, Object price) {
    return '+$price $currency';
  }

  @override
  String get vendorMapTitle => 'المحلات على الخريطة';

  @override
  String get vendorMapOpenNow => 'مفتوح الآن';

  @override
  String get vendorMapClosed => 'مغلق';

  @override
  String vendorMapPrepMinutes(String minutes) {
    return '$minutes دقيقة';
  }

  @override
  String vendorMapDeliveryFee(String fee, String currency) {
    return 'التوصيل بـ $fee $currency';
  }

  @override
  String vendorMapDistance(String distance) {
    return 'يبعد $distance كم';
  }

  @override
  String get vendorMapOffer => 'عرض';

  @override
  String get vendorMapFailed => 'تعذّر تحميل الخريطة';

  @override
  String get vendorMapRetry => 'حاول مرة أخرى';

  @override
  String get vendorMapOnTheList => 'كل المحلات في القائمة';

  @override
  String get vendorMapShow => 'اعرض الخريطة';

  @override
  String get vendorMapHide => 'اعرض القائمة';

  @override
  String get vendorMapOpenShop => 'اعرض المحل';

  @override
  String get vendorMapFitAll => 'اعرض كل المحلات';

  @override
  String get vendorMapMyLocation => 'موقعي';

  @override
  String itemAddNamed(String item) {
    return 'أضف $item إلى السلة';
  }

  @override
  String itemAddAnotherNamed(String item) {
    return 'أضف $item آخر';
  }

  @override
  String itemRemoveOneNamed(String item) {
    return 'احذف واحداً من $item';
  }

  @override
  String get backAction => 'رجوع';

  @override
  String vendorCardClosesAt(String time) {
    return 'يقفل $time';
  }

  @override
  String vendorCardClosingSoon(String minutes) {
    return 'فاضل $minutes دقيقة';
  }

  @override
  String vendorPrepPastClose(int prep, int left) {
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
  String get itemPerKilo => 'للكيلو';

  @override
  String get itemWeightTitle => 'الكمية؟';

  @override
  String weightGrams(String value) {
    return '$value جم';
  }

  @override
  String weightKilograms(String value) {
    return '$value كجم';
  }

  @override
  String get itemWeightNoAmounts =>
      'المحل لسه محددش الكميات اللي بيبيع بيها الصنف ده.';

  @override
  String get itemWeightAmountRequired => 'اختار الكمية الأول.';

  @override
  String get itemWeightAmountInvalid =>
      'المحل مش بيبيع الكمية دي. اختار واحدة من الكميات المعروضة.';

  @override
  String get itemWeightPriceMissing => 'المحل لسه محطش سعر للصنف ده.';

  @override
  String get itemChooseAmount => 'اختار الكمية';
}
