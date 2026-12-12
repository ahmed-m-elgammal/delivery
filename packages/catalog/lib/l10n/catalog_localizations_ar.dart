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
  String get searchHint => 'ابحث عن أسوق أو منتجات';

  @override
  String get openNowTitle => 'مفتوح دلوقتي قريب منك';

  @override
  String get statusOpen => 'مفتوح';

  @override
  String get statusBusy => 'مشغول';

  @override
  String get statusClosed => 'مقفل';

  @override
  String get currencyEgp => 'ج.م';

  @override
  String get navHome => 'الرئيسية';

  @override
  String get navOrders => 'الطلبات';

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
  String get call => 'اتصل';

  @override
  String get whatsapp => 'واتساب';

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
  String get vendorCardOwnRiders => 'توصيل المتجر';

  @override
  String get categoryRestaurants => 'مطاعم';

  @override
  String get categoryRestaurantsSubtitle => 'وجبات جاهزة';

  @override
  String get categoryMarket => 'ماركت';

  @override
  String get categoryMarketSubtitle => 'بقالة واحتياجات';

  @override
  String vendorFeeValue(Object fee, Object currency) {
    return '$fee $currency';
  }

  @override
  String get vendorFeeCaption => 'رسوم التوصيل';

  @override
  String get vendorTimeCaption => 'مدة التوصيل';

  @override
  String get vendorFleetVendor => 'التوصيل بعربيات المطعم';

  @override
  String get vendorFleetMarketak => 'التوصيل بعربيات ماركتك';

  @override
  String vendorAddressLine(String address, String phone) {
    return '$address · $phone';
  }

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
  String get emptySectionAction => 'شوف المنيو كله';

  @override
  String get filterAll => 'الكل';

  @override
  String get guestProfileTitle => 'سجّل الدخول عشان تشوف حسابك';

  @override
  String get guestProfileMessage => 'عناوينك وطرق الدفع والإعدادات بتظهر هنا';

  @override
  String get signIn => 'تسجيل الدخول';

  @override
  String get popularTitle => 'الأكثر طلبًا قريب منك';

  @override
  String get newVendorsTitle => 'متاجر جديدة';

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
  String get searchDishesHint => 'ابحث عن طبق أو مطعم';

  @override
  String get searchOpenNow => 'مفتوح الآن';

  @override
  String get searchPromptTitle => 'ابحث عن أي طبق';

  @override
  String get searchPromptMessage =>
      'اكتب اسم طبق أو مطعم بالعربية أو الإنجليزية.';

  @override
  String get searchNoResultsTitle => 'لا توجد نتائج';

  @override
  String get searchNoResultsMessage => 'جرّب كلمة أخرى، أو أوقف «مفتوح الآن».';

  @override
  String get searchErrorTitle => 'البحث لا يعمل الآن';

  @override
  String get searchErrorMessage => 'اتأكد من الاتصال وجرّب تاني.';

  @override
  String get searchRetry => 'جرّب تاني';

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
  String itemPriceFrom(Object price) {
    return 'من $price';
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
  String get itemOneAnswer => 'واحد بس';

  @override
  String itemOptionPrice(Object currency, Object price) {
    return '+$price $currency';
  }
}
