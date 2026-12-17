// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'auth_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AuthLocalizationsAr extends AuthLocalizations {
  AuthLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appName => 'ماركتك';

  @override
  String get taglineArabic => 'اطلب · تسوّق · يوصلك في دقائق';

  @override
  String get taglineLatin => 'Order · Shop · Delivered';

  @override
  String get signInFailed => 'مقدرناش نسجّل دخولك. جرّب تاني.';

  @override
  String get signInAppleNotEnabled =>
      'الدخول بـ Apple مش متفعّل لسه. جرّب طريقة تانية للدخول.';

  @override
  String get signInNotConfigured =>
      'الدخول بـ Google مش متظبّط في النسخة دي من التطبيق. حدّث التطبيق وجرّب تاني.';

  @override
  String get signInNetwork => 'مقدرناش نوصل للسيرفر. اتأكد من النت وجرّب تاني.';

  @override
  String get continueWithApple => 'المتابعة عبر Apple';

  @override
  String get continueWithGoogle => 'المتابعة عبر Google';

  @override
  String get orContinueWith => 'أو تابع عبر';

  @override
  String get exploreAsGuest => 'تصفح كزائر';

  @override
  String get fastSecureLogin => 'تسجيل دخول سريع وآمن';

  @override
  String get termsPrefix => 'بالمتابعة، أنت توافق على ';

  @override
  String get termsOfService => 'شروط الخدمة';

  @override
  String get termsAnd => ' و';

  @override
  String get privacyPolicy => ' سياسة الخصوصية.';
}
