// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'settings_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class SettingsLocalizationsAr extends SettingsLocalizations {
  SettingsLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get settingsTitle => 'الإعدادات';

  @override
  String get languageSection => 'اللغة';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageArabic => 'العربية';

  @override
  String get notificationsSection => 'الإشعارات';

  @override
  String get notificationsLabel => 'إشعارات الموبايل';

  @override
  String get notificationsHint => 'تنبيهات من ماركتك على الموبايل ده.';

  @override
  String get notificationsBlockedHint =>
      'الإشعارات مقفولة لتطبيق ماركتك من إعدادات الموبايل. افتحها من هناك وهتوصلك.';

  @override
  String get accountSection => 'الحساب';

  @override
  String get guestAccount => 'زائر';

  @override
  String get signOutLabel => 'اخرج من الحساب';

  @override
  String get signOutConfirmTitle => 'تخرج من الحساب؟';

  @override
  String get signOutConfirmBody => 'تقدر تسجّل الدخول تاني في أي وقت.';

  @override
  String get deleteAccountLabel => 'حذف الحساب';

  @override
  String get deleteConfirmTitle => 'تحذف حسابك؟';

  @override
  String get deleteConfirmBody =>
      'هنمسح بياناتك الشخصية، ومش هينفع نرجّعها تاني.';

  @override
  String get confirmCancel => 'إلغاء';

  @override
  String get actionFailed => 'ما تمتش العملية. جرّب تاني.';

  @override
  String get loadError => 'معرفناش نحمّل إعداداتك.';

  @override
  String get signInLabel => 'ادخل بحسابك';

  @override
  String get profileTitle => 'حسابي';

  @override
  String get orderHistoryLabel => 'سجل الطلبات';

  @override
  String get savedAddressesLabel => 'عناويني';

  @override
  String get editProfileLabel => 'عدّل الاسم ورقم الموبايل';

  @override
  String get editProfileTitle => 'عدّل بياناتك';

  @override
  String get profileNameField => 'اسمك';

  @override
  String get profilePhoneField => 'رقم الموبايل';

  @override
  String get profileSaveAction => 'احفظ';

  @override
  String get profileNameRequired => 'اكتب اسمك.';

  @override
  String get profilePhoneRequired => 'اكتب رقم موبايلك.';

  @override
  String get profileNameInvalid => 'الاسم أطول من المسموح.';

  @override
  String get profilePhoneInvalid => 'اكتب رقم موبايل صح نقدر نوصل بيه.';

  @override
  String get profileSaveFailed => 'ما اتحفظش. جرّب تاني.';

  @override
  String get profileLoadFailed => 'ماقدرناش نحمّل بياناتك.';

  @override
  String get legalSection => 'الشروط والسياسات';

  @override
  String get termsLabel => 'شروط الخدمة';

  @override
  String get privacyLabel => 'سياسة الخصوصية';

  @override
  String get lastOrderToday => 'آخر طلب: النهارده';

  @override
  String get lastOrderYesterday => 'آخر طلب: امبارح';

  @override
  String get lastOrderTwoDaysAgo => 'آخر طلب: من يومين';

  @override
  String lastOrderDaysAgo(String days) {
    return 'آخر طلب: من $days أيام';
  }

  @override
  String lastOrderManyDaysAgo(String days) {
    return 'آخر طلب: من $days يوم';
  }

  @override
  String get lastOrderNone => 'مفيش طلبات لسه';

  @override
  String versionLabel(String version) {
    return 'الإصدار $version';
  }
}
