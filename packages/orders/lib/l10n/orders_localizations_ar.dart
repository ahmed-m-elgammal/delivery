// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'orders_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class OrdersLocalizationsAr extends OrdersLocalizations {
  OrdersLocalizationsAr([String locale = 'ar']) : super(locale);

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
  String get currencyEgp => 'ج.م';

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
  String get emptyOrdersTitle => 'لسه مفيش طلبات';

  @override
  String get emptyOrdersMessage => 'طلباتك هتظهر هنا';

  @override
  String get emptyOrdersAction => 'اطلب أول أوردر';

  @override
  String moneyAmount(String amount, String currency) {
    return '$amount $currency';
  }

  @override
  String get guestOrdersTitle => 'سجّل الدخول عشان تشوف طلباتك';

  @override
  String get guestOrdersMessage => 'طلباتك الحالية والسابقة بتظهر هنا';

  @override
  String get signIn => 'تسجيل الدخول';

  @override
  String get orderStatusPreparing => 'قيد التحضير';

  @override
  String get orderStatusOnTheWay => 'في الطريق';

  @override
  String get orderStatusDelivered => 'اتسلمت';

  @override
  String get paymentCashOnDelivery => 'الدفع عند الاستلام';

  @override
  String trackingTitle(String orderId) {
    return 'طلب رقم $orderId';
  }

  @override
  String get helpLabel => 'مساعدة';

  @override
  String get estimatedTimeLabel => 'الوقت المتوقع';

  @override
  String get stepPlaced => 'اتبعت';

  @override
  String get stepAccepted => 'اتقبل';

  @override
  String get stepPreparing => 'بيتحضّر';

  @override
  String get stepReady => 'جاهز';

  @override
  String get stepPickedUp => 'الطيار استلمه';

  @override
  String get stepOnTheWay => 'في الطريق';

  @override
  String get stepDelivered => 'اتسلم';

  @override
  String get nowLabel => 'دلوقتي';

  @override
  String get itemsAndTotal => 'المنتجات والإجمالي';

  @override
  String get cancelOrder => 'إلغاء الطلب';

  @override
  String get cancelUnavailable => 'مش متاح بعد ما المحل يقبل';

  @override
  String get needHelpWhatsApp => 'محتاج مساعدة؟ كلمنا واتساب';

  @override
  String partMeta(String itemCount, String total) {
    return '$itemCount منتجات · $total';
  }
}
