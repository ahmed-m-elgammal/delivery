// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'orders_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class OrdersLocalizationsAr extends OrdersLocalizations {
  OrdersLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String headlineBagNote(String vendor) {
    return 'الشنطة بتاعة $vendor';
  }

  @override
  String activeOrderTitle(String orderId, String status) {
    return 'طلب رقم $orderId · $status';
  }

  @override
  String activeOrderMeta(String vendors, String items, String payment) {
    return '$vendors · $items · $payment';
  }

  @override
  String get track => 'تابع';

  @override
  String get lastOrderTitle => 'طلبك الأخير';

  @override
  String lastOrderMeta(
    String vendor,
    String items,
    String total,
    String currency,
  ) {
    return '$vendor · $items · $total $currency';
  }

  @override
  String lastOrderDelivered(String date) {
    return 'اتسلم $date';
  }

  @override
  String get currencyEgp => 'ج.م';

  @override
  String get loadError => 'طلباتك مش ظاهرة دلوقتي. جرّب تاني.';

  @override
  String get offlineError => 'مفيش نت. اتأكد من الاتصال.';

  @override
  String get retry => 'جرّب تاني';

  @override
  String get ordersTitle => 'الطلبات';

  @override
  String get filterAll => 'الكل';

  @override
  String get filterActive => 'اللي شغالة';

  @override
  String get filterDelivered => 'اتسلم';

  @override
  String get pastOrdersTitle => 'طلبات سابقة';

  @override
  String activeOrderBagsArrived(String done, String total) {
    return 'وصل $done من $total شنطة';
  }

  @override
  String pastOrderMeta(
    String date,
    String items,
    String total,
    String currency,
  ) {
    return '$date · $items · $total $currency';
  }

  @override
  String pastOrderMetaWithVendors(
    String date,
    String vendors,
    String items,
    String total,
    String currency,
  ) {
    return '$date · $vendors · $items · $total $currency';
  }

  @override
  String get orderAgain => 'اطلب تاني';

  @override
  String get orderAgainUnavailable => 'الطلب ده مش هينفع يتطلب تاني.';

  @override
  String get emptyOrdersTitle => 'لسه مفيش طلبات';

  @override
  String get emptyOrdersMessage => 'طلباتك هتظهر هنا';

  @override
  String get filteredEmptyTitle => 'مفيش طلبات مطابقة';

  @override
  String get filteredEmptyMessage => 'جرّب فلتر تاني.';

  @override
  String get filteredEmptyAction => 'شوف كل الطلبات';

  @override
  String get emptyOrdersAction => 'اطلب أول مرة';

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
  String get orderStatusPreparing => 'بيتحضّر';

  @override
  String get orderStatusOnTheWay => 'في الطريق';

  @override
  String get orderStatusDelivered => 'اتسلمت';

  @override
  String get paymentCashOnDelivery => 'الدفع عند الاستلام';

  @override
  String get orderNoteLabel => 'ملاحظتك';

  @override
  String scheduledFor(String time) {
    return 'الساعة $time';
  }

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
  String get stepReadyForPickup => 'جاهز للاستلام';

  @override
  String get stepCollected => 'اتسلّم من المحل';

  @override
  String get stepPickedUp => 'الطيار استلمه';

  @override
  String get stepOnTheWay => 'في الطريق';

  @override
  String get stepDelivered => 'اتسلم';

  @override
  String get nowLabel => 'دلوقتي';

  @override
  String get itemsAndTotal => 'الأصناف والإجمالي';

  @override
  String get cancelOrder => 'إلغاء الطلب';

  @override
  String get cancelUnavailable => 'المحل استلم طلبك. عشان تلغي، كلّمنا.';

  @override
  String get cancelUnavailableOnItsWay => 'طلبك في الطريق. عشان تلغي، كلّمنا.';

  @override
  String get cancelFreeUntilAccepted => 'تقدر تلغي مجانًا لحد ما المحل يقبل';

  @override
  String get supportCall => 'اتصل بينا';

  @override
  String get supportWhatsApp => 'كلمنا واتساب';

  @override
  String partMeta(String items, String total) {
    return '$items · $total';
  }

  @override
  String vendorCountLabel(int count, String countText) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countText محل',
      many: '$countText محلًا',
      few: '$countText محلات',
      two: 'محلين',
      one: 'محل واحد',
    );
    return '$_temp0';
  }

  @override
  String itemCountLabel(int count, String countText) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countText صنف',
      many: '$countText صنف',
      few: '$countText أصناف',
      two: 'صنفين',
      one: 'صنف واحد',
    );
    return '$_temp0';
  }

  @override
  String get stepCancelled => 'اتلغى';

  @override
  String get stepRejected => 'المحل رفضه';

  @override
  String get cancelConfirmTitle => 'تلغي الطلب؟';

  @override
  String get cancelConfirmBody => 'الطلب كله هيتلغي، لكل المحلات.';

  @override
  String get cancelConfirmYes => 'إلغاء الطلب';

  @override
  String get cancelConfirmNo => 'خلّي الطلب';

  @override
  String get cancelFailed =>
      'لسه مش عارفين الطلب اتلغى ولا لأ. افتح الطلب تاني عشان تشوف وصل لفين قبل ما تفترض إنه اتلغي.';

  @override
  String helpWhatsAppMessage(String orderId) {
    return 'أهلاً، محتاج مساعدة في طلب رقم $orderId';
  }

  @override
  String get trackingEmptyTitle => 'مفيش طلب شغال';

  @override
  String get trackingEmptyMessage => 'الطلب الجاري هيظهر هنا';

  @override
  String get trackingEmptyAction => 'رجوع';

  @override
  String get stepRefused => 'اترفض من العميل';

  @override
  String get refusalReasonWrongItem => 'صنف غلط';

  @override
  String get refusalReasonMissingItem => 'كان فيه صنف ناقص';

  @override
  String get refusalReasonDamaged => 'الأكل كان بايظ';

  @override
  String get refusalReasonColdOrNotAsDescribed => 'بارد أو مش زي الوصف';

  @override
  String get refusalReasonLatePastPromise => 'متأخر عن الميعاد';

  @override
  String get refusalReasonChangedMind => 'غيّرت رأيك';

  @override
  String get refusalReasonNoAnswer => 'محدش رد على الباب';

  @override
  String get refusalReasonWrongAddress => 'العنوان كان غلط';

  @override
  String get refusalReasonRiderNeverArrived => 'الطيار مجاش';

  @override
  String partRefusedReason(String reason) {
    return 'مرفوض: $reason';
  }

  @override
  String get partRefusedNoCharge => 'متحسبش عليك حاجة عن الجزء ده.';

  @override
  String partRefusedCharged(String amount) {
    return 'اتحسب عليك $amount عن الجزء ده.';
  }

  @override
  String get cashAtTheDoorTitle => 'الكاش عند الباب';

  @override
  String get cashItemsLabel => 'الأصناف';

  @override
  String get cashDeliveryLabel => 'التوصيل';

  @override
  String get cashDiscountLabel => 'الخصم';

  @override
  String get cashPayingWith => 'هتدفع بـ';

  @override
  String get cashExact => 'مظبوط';

  @override
  String get cashCheckBag =>
      'اتأكد من الشنطة قبل ما تدفع. حاجة ناقصة أو غلط؟ ارفضها ومتدفعش عنها.';

  @override
  String cashHaveAmount(String amount) {
    return 'خلي $amount جاهزة معاك.';
  }

  @override
  String get cashAtBranchTitle => 'كاش في الفرع';

  @override
  String get cashPayAtBranch => 'ادفع لما تستلم من الفرع';

  @override
  String trackingShopRefusedOne(String shop) {
    return '$shop مقبلش. الجزء ده اتشال من إجمالي طلبك.';
  }

  @override
  String trackingShopRefusedMany(String shops) {
    return '$shops مقبلوش. الطلبات دي اتشالت من إجمالي طلبك.';
  }

  @override
  String trackingNotComingOne(String shop) {
    return '$shop مش جاي.';
  }

  @override
  String trackingNotComingMany(String shops) {
    return '$shops مش جايين.';
  }

  @override
  String trackingYouRefused(String shops) {
    return 'رفضت استلام الطلب من $shops.';
  }

  @override
  String get listSeparator => '، ';

  @override
  String get listAndLast => ' و';
}
