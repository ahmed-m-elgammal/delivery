// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'auth_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AuthLocalizationsEn extends AuthLocalizations {
  AuthLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'Marketak';

  @override
  String get taglineArabic => 'اطلب · تسوّق · يوصلك في دقائق';

  @override
  String get taglineLatin => 'Order · Shop · Delivered';

  @override
  String get signInFailed => 'Sign-in didn\'t go through. Please try again.';

  @override
  String get signInAppleNotEnabled =>
      'Apple sign-in isn\'t switched on yet. Please use another way in.';

  @override
  String get signInNotConfigured =>
      'Google sign-in isn\'t set up for this version of the app. Please update the app and try again.';

  @override
  String get signInNetwork =>
      'We couldn\'t reach the server. Check your connection and try again.';

  @override
  String get continueWithApple => 'Continue with Apple';

  @override
  String get continueWithGoogle => 'Continue with Google';

  @override
  String get orContinueWith => 'Or continue with';

  @override
  String get exploreAsGuest => 'Explore as guest';

  @override
  String get fastSecureLogin => 'Fast & secure login';

  @override
  String get termsPrefix => 'By continuing, you agree to Marketak\'s ';

  @override
  String get termsOfService => 'Terms of Service';

  @override
  String get termsAnd => ' & ';

  @override
  String get privacyPolicy => 'Privacy Policy.';
}
