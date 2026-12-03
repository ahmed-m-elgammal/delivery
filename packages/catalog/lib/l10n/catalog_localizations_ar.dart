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
  String get searchHint => 'ابحث في الأسواق والمنتجات';

  @override
  String get categoriesTitle => 'الأقسام';

  @override
  String get vendorsTitle => 'قريب منك';

  @override
  String get promoTitle => 'خصم ٢٠٪ على أول طلب';

  @override
  String get promoSubtitle => 'عرض لفترة محدودة';

  @override
  String etaMin(int min) {
    return '$min دقيقة';
  }

  @override
  String get deliveryFeeLabel => 'التوصيل';

  @override
  String get freeDelivery => 'مجاني';

  @override
  String get currencyEgp => 'ج.م';

  @override
  String get navHome => 'الرئيسية';

  @override
  String get navCart => 'السلة';

  @override
  String get navOrders => 'الطلبات';

  @override
  String get navProfile => 'حسابي';

  @override
  String get comingSoon => 'قريباً';

  @override
  String get loadError => 'حصلت مشكلة في التحميل. حاول تاني.';
}
