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
  String get searchHint => 'ابحث عن أسوق أو منتجات';

  @override
  String activeOrderTitle(String orderId, String status) {
    return 'طلب #$orderId · $status';
  }

  @override
  String activeOrderMeta(String vendorCount, String itemCount, String payment) {
    return '$vendorCount متاجر · $itemCount منتجات · $payment';
  }

  @override
  String get track => 'تتبع';

  @override
  String get lastOrderTitle => 'طلبك الأخير';

  @override
  String lastOrderMeta(
    String vendor,
    String itemCount,
    String total,
    String currency,
  ) {
    return '$vendor · $itemCount منتجات · $total $currency';
  }

  @override
  String lastOrderDelivered(String date) {
    return 'اتسلم $date';
  }

  @override
  String get openNowTitle => 'مفتوح دلوقتي قريب منك';

  @override
  String get seeAll => 'شوف الكل';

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
  String get loadError => 'حصلت مشكلة في التحميل. حاول تاني.';

  @override
  String get ordersTitle => 'الطلبات';

  @override
  String get filterAll => 'الكل';

  @override
  String get filterActive => 'نشطة';

  @override
  String get filterDelivered => 'اتسلمت';

  @override
  String get pastOrdersTitle => 'طلبات سابقة';

  @override
  String pastOrderMeta(
    String date,
    String itemCount,
    String total,
    String currency,
  ) {
    return '$date · $itemCount منتجات · $total $currency';
  }

  @override
  String get orderAgain => 'اطلب تاني';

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
  String vendorCardFee(Object fee, Object currency) {
    return 'التوصيل بـ $fee $currency';
  }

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
  String cartBarLabel(String count, String total, String currency) {
    return '$count منتجات · $total $currency';
  }

  @override
  String get viewCart => 'شوف السلة';

  @override
  String get emptyOrdersTitle => 'لسه مفيش طلبات';

  @override
  String get emptyOrdersMessage => 'طلباتك هتظهر هنا';

  @override
  String get emptyOrdersAction => 'اطلب أول أوردر';

  @override
  String get emptySectionTitle => 'القسم ده فاضي لسه';

  @override
  String get emptySectionAction => 'شوف المنيو كله';

  @override
  String moneyAmount(String amount, String currency) {
    return '$amount $currency';
  }
}
